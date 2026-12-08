import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../Components/commonwidgets.dart';
import '../Models/appstate.dart';
import 'rest_ds.dart';

class AppAccess {
  final bool custom;
  final List<String> roleScreens;
  final Map<String, List<Map<String, dynamic>>> screens;
  final Set<String> allowed;

  AppAccess({
    required this.custom,
    required this.roleScreens,
    required this.screens,
    required this.allowed,
  });

  static AppAccess? current; // null => old server, role logic use cheyyuka
  static const _prefKey = 'app_access_json';

  static AppAccess? fromJson(dynamic j) {
    if (j is! Map) return null;
    final scr = <String, List<Map<String, dynamic>>>{};
    final raw = j['screens'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final list = v is Map ? v.values : (v is List ? v : const []);
        scr[k.toString()] = list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      });
    }
    return AppAccess(
      custom: j['custom'] == true,
      roleScreens:
          (j['role_screens'] as List? ?? []).map((e) => e.toString()).toList(),
      screens: scr,
      allowed: (j['allowed'] as List? ?? []).map((e) => e.toString()).toSet(),
    );
  }

  static bool can(String url) => current == null || current!.allowed.contains(url);
  static bool hasScreen(String s) => current?.roleScreens.contains(s) ?? false;

  static Future<void> setFromLogin(dynamic json) async {
    current = fromJson(json);
    final p = await SharedPreferences.getInstance();
    if (json == null) {
      await p.remove(_prefKey);
    } else {
      await p.setString(_prefKey, jsonEncode(json));
    }
  }

  static Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_prefKey);
    if (s != null) current = fromJson(jsonDecode(s));
  }

  /// App start / resume-il call cheyyuka
  static Future<bool> refresh() async {
    try {
      final r = await http.get(
        Uri.parse('${RestDatasource().BASE_URL}/api/app-access'),
        headers: {
          'Authorization': 'Bearer ${AppState().token}',
          'Accept': 'application/json',
        },
      );
      if (r.statusCode != 200) return false;
      final j = jsonDecode(r.body);
      if (j is Map && j['success'] == true) {
        await setFromLogin(j);
        return true;
      }
    } catch (_) {}
    return false;
  }

  static bool guard(BuildContext context, String url) {
    if (can(url)) return true;
    CommonWidgets.showDialogueBox(
        context: context,
        title: 'Access',
        msg: "You don't have access to this. Ask your admin.");
    return false;
  }
}