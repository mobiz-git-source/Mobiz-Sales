import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// (2026-12-09) "Remember me" on the login page: the email (never the
/// password) is kept in a small file in the app's own folder, because log in /
/// log out clear all SharedPreferences. The password is offered by the phone's
/// password manager (autofill) instead, which keeps it encrypted.
class LoginMemory {
  LoginMemory._();

  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/login_memory.json');
  }

  /// (remember, email)
  static Future<(bool, String)> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return (false, '');
      final m = jsonDecode(await f.readAsString());
      if (m is Map && m['remember'] == true) {
        return (true, '${m['email'] ?? ''}');
      }
    } catch (_) {}
    return (false, '');
  }

  static Future<void> save({required bool remember, required String email}) async {
    try {
      final f = await _file();
      if (!remember) {
        if (await f.exists()) await f.delete();
        return;
      }
      await f.writeAsString(jsonEncode({'remember': true, 'email': email.trim()}));
    } catch (_) {}
  }
}
