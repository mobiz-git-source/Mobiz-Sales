import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../Models/appstate.dart';
import 'auth_client.dart';

/// Connection log: the calls that failed on this phone, sent to the server
/// (POST /api/app-log) so an empty screen ("No products found", "No Data")
/// can be traced on the ERP page App connection log.
///
/// Logged: no network / server not reached, timeouts, error replies (4xx/5xx),
/// very slow replies, login refresh failures, and calls sent with an empty
/// store_id / route_id / van_id / user_id. Normal calls are not logged.
/// The same problem on the same call is logged at most once a minute. Kept on
/// the phone until it could be sent (at most 200).
class ApiLog {
  ApiLog._();

  static const _prefKey = 'api_log_pending';
  static const _maxKept = 200;
  static final List<Map<String, dynamic>> _pending = [];
  static final Map<String, DateTime> _recent = {};
  static Timer? _timer;
  static bool _sending = false;
  static bool _loaded = false;
  static String baseUrl = 'https://api.mobiz.ae';

  static const _ids = ['store_id', 'route_id', 'van_id', 'user_id'];

  /// Call once at start (main): reloads what could not be sent last time.
  static Future<void> init(String base) async {
    baseUrl = base;
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_prefKey);
      if (s != null && s.isNotEmpty) {
        final list = jsonDecode(s);
        if (list is List) {
          _pending.insertAll(
              0, list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
        }
      }
    } catch (_) {}
    _loaded = true;
    if (_pending.isNotEmpty) _schedule(const Duration(seconds: 15));
  }

  static bool _isLogCall(Uri? url) => url?.path.contains('/api/app-log') ?? false;

  /// A call sent with store_id / route_id / van_id / user_id empty or "null".
  static void checkParams(String method, Uri url) {
    if (_isLogCall(url)) return;
    final q = url.queryParameters;
    final empty = _ids
        .where((k) =>
            q.containsKey(k) &&
            (q[k] == null || q[k]!.trim().isEmpty || q[k] == 'null'))
        .toList();
    if (empty.isEmpty) return;
    final st = AppState();
    add(
      kind: 'missing_param',
      method: method,
      url: url,
      message: '${empty.join(', ')} empty in the call. On the phone: '
          'store=${st.storeId}, route=${st.routeId}, van=${st.vanId}, '
          'user=${st.userId}, login=${st.loginState}',
    );
  }

  static String kindOf(Object e) {
    if (e is TimeoutException) return 'timeout';
    if (e is SocketException || e is HandshakeException || e is HttpException) {
      return 'network';
    }
    if (e is http.ClientException) return 'network';
    return 'other';
  }

  static void add({
    required String kind,
    String? method,
    Uri? url,
    int? status,
    int? ms,
    String? message,
  }) {
    if (_isLogCall(url)) return;
    final path = url?.path ?? '';
    final key = '$kind|$path|${status ?? ''}';
    final now = DateTime.now();
    final last = _recent[key];
    if (last != null && now.difference(last).inSeconds < 60) return;
    _recent[key] = now;

    Map<String, String>? query;
    if (url != null) {
      query = Map<String, String>.from(url.queryParameters)
        ..removeWhere((k, _) =>
            RegExp('token|pass|otp|secret', caseSensitive: false).hasMatch(k));
    }
    _pending.add({
      'kind': kind,
      'method': method,
      'path': path,
      'query': query == null || query.isEmpty ? null : Uri(queryParameters: query).query,
      'status': status,
      'ms': ms,
      'message': (message ?? '').length > 450 ? message!.substring(0, 450) : message,
      'happened_at': now.toIso8601String(),
      'tz': now.timeZoneOffset.inMinutes,
    });
    if (_pending.length > _maxKept) {
      _pending.removeRange(0, _pending.length - _maxKept);
    }
    _save();
    _schedule(const Duration(seconds: 20));
  }

  static void _schedule(Duration d) {
    if (_timer?.isActive ?? false) return;
    _timer = Timer(d, flush);
  }

  static Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefKey, jsonEncode(_pending));
    } catch (_) {}
  }

  /// Sends what is waiting; kept for later when the phone is offline.
  static Future<void> flush() async {
    if (_sending || !_loaded || _pending.isEmpty) return;
    _sending = true;
    final batch = List<Map<String, dynamic>>.from(_pending.take(50));
    try {
      final st = AppState();
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/app-log'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (TokenStore.token != null) 'Authorization': 'Bearer ${TokenStore.token}',
            },
            body: jsonEncode({
              'events': batch.map((e) {
                final m = Map<String, dynamic>.from(e)..remove('tz');
                return m;
              }).toList(),
              'user_id': st.userId,
              'store_id': st.storeId,
              'app_version': TokenStore.appVersion,
              'device': '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        _pending.removeRange(0, batch.length.clamp(0, _pending.length).toInt());
        await _save();
      }
    } catch (_) {
      // offline: try again later
    } finally {
      _sending = false;
      if (_pending.isNotEmpty) _schedule(const Duration(minutes: 2));
    }
  }
}
