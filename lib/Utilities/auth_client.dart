import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_log.dart';
import 'net_status.dart';

class TokenStore {
  static String? token;
  static DateTime? tokenTime;
  static DateTime? loginTime;
  static String appVersion = '';

  static Future<void> save(String t, {bool isLogin = false}) async {
    token = t;
    tokenTime = DateTime.now();
    if (isLogin) loginTime = tokenTime;
    final p = await SharedPreferences.getInstance();
    await p.setString('api_token', t);
    await p.setString('api_token_time', tokenTime!.toIso8601String());
    if (isLogin) {
      await p.setString('api_login_time', loginTime!.toIso8601String());
    }
  }

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('api_token');
    tokenTime = DateTime.tryParse(p.getString('api_token_time') ?? '');
    loginTime = DateTime.tryParse(p.getString('api_login_time') ?? '');
    appVersion = (await PackageInfo.fromPlatform()).version;
  }

  static Future<void> clear() async {
    token = null;
    tokenTime = null;
    loginTime = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('api_token');
    await p.remove('api_token_time');
    await p.remove('api_login_time');
  }
}

class AuthClient extends http.BaseClient {
  final http.Client _inner = http.Client();

  static const _skip = [
    '/api/app-log',
    '/api/login',
    '/api/register',
    '/api/refresh',
    '/api/logout',
    'customer/login',
    'customer/register',
  ];

  static void Function()? onSessionExpired;
  static Future<bool>? _refreshFuture;

  bool _needsToken(Uri u) => !_skip.any((s) => u.path.contains(s));

  /// Every call of the app passes here: problems go to the connection log
  /// (ApiLog) so an empty screen can be traced. A GET that gets no answer in
  /// 60 seconds fails (it used to wait for ever, with the screen loading).
  ///
  /// (2026-12-12) A loading call (GET) that cannot reach the server is tried
  /// again on its own (after 2, 5, 10, 15, 15 s, or as soon as the server answers)
  /// while the "No network" bar shows (NetStatus / NetBanner). Saves (POST and
  /// the rest) are never sent twice: the bar says "Not saved" instead.
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final isGet = request.method == 'GET' && request is http.Request;
    if (!isGet) return _sendLogged(request, last: true);
    const waits = [2, 5, 10, 15, 15];
    var timeouts = 0;
    for (var attempt = 0;; attempt++) {
      final last = attempt >= waits.length || timeouts >= 1;
      final copy = attempt == 0 ? request : _copy(request as http.Request);
      try {
        final res = await _sendLogged(copy, last: last);
        if (!last && NetStatus.isServerDown(res.statusCode)) {
          NetStatus.failed(request.url);
          await res.stream.drain<void>().catchError((_) {});
          await NetStatus.wait(Duration(seconds: waits[attempt]));
          continue;
        }
        return res;
      } catch (e) {
        if (last || ApiLog.kindOf(e) == 'other') rethrow;
        if (e is TimeoutException) timeouts++;
        await NetStatus.wait(Duration(seconds: waits[attempt]));
      }
    }
  }

  /// a call that saves something the user entered (not the app's own log)
  static bool _isSave(http.BaseRequest r) =>
      r.method != 'GET' && !r.url.path.contains('/api/app-log');

  static http.Request _copy(http.Request r) => http.Request(r.method, r.url)
    ..headers.addAll(r.headers)
    ..followRedirects = r.followRedirects
    ..maxRedirects = r.maxRedirects
    ..persistentConnection = r.persistentConnection
    ..bodyBytes = r.bodyBytes;

  Future<http.StreamedResponse> _sendLogged(http.BaseRequest request,
      {required bool last}) async {
    final sw = Stopwatch()..start();
    if (last) ApiLog.checkParams(request.method, request.url);
    try {
      var future = _send(request);
      if (request.method == 'GET') {
        future = future.timeout(const Duration(seconds: 60));
      }
      final res = await future;
      final ms = sw.elapsedMilliseconds;
      if (NetStatus.isServerDown(res.statusCode)) {
        NetStatus.failed(request.url, save: _isSave(request));
      } else {
        NetStatus.ok();
      }
      if (res.statusCode >= 400 && (last || !NetStatus.isServerDown(res.statusCode))) {
        ApiLog.add(
          kind: (res.statusCode == 401 || res.statusCode == 403)
              ? 'auth'
              : 'http_error',
          method: request.method,
          url: request.url,
          status: res.statusCode,
          ms: ms,
          message: 'HTTP ${res.statusCode}'
              '${TokenStore.token == null ? ' (no login token on the phone)' : ''}',
        );
      } else if (ms > 15000) {
        ApiLog.add(
            kind: 'slow',
            method: request.method,
            url: request.url,
            status: res.statusCode,
            ms: ms,
            message: 'answer took ${(ms / 1000).toStringAsFixed(1)} s');
      }
      return res;
    } catch (e) {
      final kind = ApiLog.kindOf(e);
      if (kind == 'network' || kind == 'timeout') {
        NetStatus.failed(request.url, save: _isSave(request));
      }
      // a loading call that will be tried again is logged only when it gives up
      if (last || kind == 'other') {
        ApiLog.add(
          kind: kind,
          method: request.method,
          url: request.url,
          ms: sw.elapsedMilliseconds,
          message: '${e.runtimeType}: $e',
        );
      }
      rethrow;
    }
  }

  Future<http.StreamedResponse> _send(http.BaseRequest request) async {
    request.headers['app-version'] = TokenStore.appVersion;

    if (!_needsToken(request.url) || TokenStore.token == null) {
      return _inner.send(request);
    }

    final age =
        DateTime.now().difference(TokenStore.tokenTime ?? DateTime.now());
    if (age.inMinutes >= 50) await _refresh(request.url);
    if (TokenStore.token == null) return _inner.send(request);

    request.headers['Authorization'] = 'Bearer ${TokenStore.token}';
    final res = await _inner.send(request);
    if (res.statusCode == 401 && request is http.Request) {
      if (await _refresh(request.url)) {
        final retry = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..headers['Authorization'] = 'Bearer ${TokenStore.token}'
          ..bodyBytes = request.bodyBytes;
        return _inner.send(retry);
      }
    }
    return res;
  }

  Future<bool> _refresh(Uri any) {
    _refreshFuture ??= _doRefresh(any).whenComplete(() => _refreshFuture = null);
    return _refreshFuture!;
  }
  static Future<void> ensureFresh(Uri any) async {
    if (TokenStore.token == null) return;
    final age =
        DateTime.now().difference(TokenStore.tokenTime ?? DateTime.now());
    if (age.inMinutes >= 50) await AuthClient()._refresh(any);
  }
  Future<bool> _doRefresh(Uri any) async {
    try {
      final login = TokenStore.loginTime;
      if (login == null || DateTime.now().difference(login).inDays >= 14) {
        ApiLog.add(
            kind: 'refresh_failed',
            url: any,
            message: login == null
                ? 'no login time on the phone: sent back to login'
                : 'login older than 14 days: sent back to login');
        await TokenStore.clear();
        onSessionExpired?.call();
        return false;
      }
      final uri = any.replace(path: '/api/refresh', query: '');
      final r = await _inner.post(uri, headers: {
        'Authorization': 'Bearer ${TokenStore.token}',
        'app-version': TokenStore.appVersion,
        'Accept': 'application/json',
      });
      if (r.statusCode == 200) {
        final decoded = jsonDecode(r.body);
        final t = decoded['token'] ??
            decoded['authorisation']?['token'] ??
            decoded['data']?['token'];
        if (t != null) {
          await TokenStore.save(t.toString());
          return true;
        }
      }
      ApiLog.add(
          kind: 'refresh_failed',
          url: uri,
          status: r.statusCode,
          message: 'refresh refused (HTTP ${r.statusCode}): sent back to login');
      await TokenStore.clear();
      onSessionExpired?.call();
      return false;
    } catch (e) {
      ApiLog.add(
          kind: 'refresh_failed',
          url: any,
          message: 'refresh could not be sent (${e.runtimeType}): the call went on with the old login');
      return false;
    }
  }
}