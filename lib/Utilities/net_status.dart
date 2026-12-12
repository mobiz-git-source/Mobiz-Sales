import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// (2026-12-12) Whether the app can reach the server, for the bar shown on top of
/// every screen (see NetBanner). AuthClient reports each call here: a call that
/// cannot reach the server turns the bar red ("No network"); the next call that
/// gets an answer turns it green ("Back online") for 2 seconds.
///
/// While the bar is red the app keeps checking the server on its own (every 5,
/// then 10, then 15 seconds; "Try now" checks at once), and loading screens that
/// are waiting (GET calls) try again as soon as it answers. Saves (POST) are
/// never sent again on their own: the bar says "Not saved" instead.
enum NetState { online, down, back }

class NetStatus {
  NetStatus._();

  static final state = ValueNotifier<NetState>(NetState.online);

  /// seconds until the next check while [state] is down
  static final retryIn = ValueNotifier<int>(0);

  /// true for a few seconds after a save could not reach the server
  static final notSaved = ValueNotifier<bool>(false);

  static Uri? _probeUri;
  static Timer? _tick;
  static Timer? _backTimer;
  static Timer? _notSavedTimer;
  static int _round = 0;
  static bool _probing = false;
  static Completer<void> _wake = Completer<void>();

  /// A call could not reach the server.
  static void failed(Uri url, {bool save = false}) {
    _probeUri ??= Uri(scheme: url.scheme, host: url.host, port: url.port, path: '/');
    if (save) {
      notSaved.value = true;
      _notSavedTimer?.cancel();
      _notSavedTimer = Timer(const Duration(seconds: 6), () => notSaved.value = false);
    }
    if (state.value != NetState.down) {
      _backTimer?.cancel();
      state.value = NetState.down;
      _round = 0;
      _schedule();
    }
  }

  /// A call got an answer from the server.
  static void ok() {
    if (state.value != NetState.down) return;
    _tick?.cancel();
    retryIn.value = 0;
    notSaved.value = false;
    state.value = NetState.back;
    _wakeWaiting();
    _backTimer?.cancel();
    _backTimer = Timer(const Duration(seconds: 2), () {
      if (state.value == NetState.back) state.value = NetState.online;
    });
  }

  /// "Try now" on the bar.
  static void tryNow() {
    if (state.value != NetState.down) return;
    _tick?.cancel();
    retryIn.value = 0;
    _probe();
  }

  /// Waits [d] before a loading call tries again, or less if the server answers
  /// (or "Try now" is pressed) in the meantime.
  static Future<void> wait(Duration d) {
    return Future.any([Future.delayed(d), _wake.future]);
  }

  static void _wakeWaiting() {
    if (!_wake.isCompleted) _wake.complete();
    _wake = Completer<void>();
  }

  static void _schedule() {
    _tick?.cancel();
    const steps = [5, 10, 15];
    var left = steps[_round < steps.length ? _round : steps.length - 1];
    _round++;
    retryIn.value = left;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      left--;
      retryIn.value = left < 0 ? 0 : left;
      if (left <= 0) {
        t.cancel();
        _probe();
      }
    });
  }

  /// Any answer from the server (whatever its status) means the network is back.
  static Future<void> _probe() async {
    final uri = _probeUri;
    if (uri == null || _probing) return;
    _probing = true;
    final client = IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 8));
    try {
      final r = await client
          .send(http.Request('HEAD', uri))
          .timeout(const Duration(seconds: 10));
      if (isServerDown(r.statusCode)) {
        throw const SocketException('server not answering');
      }
      _wakeWaiting();
      ok();
    } catch (_) {
      if (state.value == NetState.down) _schedule();
    } finally {
      _probing = false;
      client.close();
    }
  }

  /// Answers that come from Cloudflare or the web server in front when the app
  /// itself could not be reached.
  static bool isServerDown(int status) =>
      status == 502 || status == 503 || status == 504 || (status >= 520 && status <= 526);
}
