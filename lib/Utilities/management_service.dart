import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mobizapp/Models/management_dashboard.dart';

import 'package:mobizapp/Utilities/rest_ds.dart';

/// Thrown for 403 / success:false / bad responses. [message] is safe to show.
class ManagementException implements Exception {
  final String message;
  final int? statusCode;
  const ManagementException(this.message, [this.statusCode]);

  bool get isForbidden => statusCode == 403;

  @override
  String toString() => message;
}

/// Uses the plain `http` package on purpose: main.dart wraps the app in
/// http.runWithClient(..., () => AuthClient()), so the Bearer token is added
/// (and 401 handled) automatically, same as the old manager_dashboard call.
class ManagementService {
  ManagementService._();

  static Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> query,
  ) async {
    final uri = Uri.parse('${RestDatasource().BASE_URL}/api/$path')
        .replace(queryParameters: query.isEmpty ? null : query);

    final http.Response res;
    try {
      res = await http.get(uri, headers: const {'Accept': 'application/json'});
    } catch (_) {
      throw const ManagementException('No internet connection');
    }

    Map<String, dynamic> body = {};
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map) body = Map<String, dynamic>.from(decoded);
    } catch (_) {}

    final msgs = body['messages'];
    final msg = (msgs is List && msgs.isNotEmpty) ? msgs.first.toString() : null;

    if (res.statusCode == 403) {
      throw ManagementException(
          msg ?? "You don't have access to this. Ask your admin.", 403);
    }
    if (res.statusCode != 200 || body['success'] == false) {
      throw ManagementException(msg ?? 'Failed to load data', res.statusCode);
    }
    final data = body['data'];
    if (data is! Map) {
      throw const ManagementException('Unexpected response from server');
    }
    return Map<String, dynamic>.from(data);
  }

  /// period: today | week | month | last_month | quarter | year | custom
  /// from / to: 'yyyy-MM-dd', only with custom.
  /// parts: optional subset, e.g. ['kpis', 'attention'].
  static Future<ManagementDashboard> dashboard({
    String period = 'month',
    String? from,
    String? to,
    List<String>? parts,
  }) async {
    final q = <String, String>{'period': period};
    if (period == 'custom' && from != null && to != null) {
      q['from'] = from;
      q['to'] = to;
    }
    if (parts != null && parts.isNotEmpty) q['parts'] = parts.join(',');
    return ManagementDashboard.fromJson(await _get('management/dashboard', q));
  }

  /// direction: in | out | all   due: all | overdue | today | week | later
  static Future<PdcPage> pdc({
    String direction = 'in',
    String due = 'all',
    String q = '',
    int page = 1,
    int per = 30,
  }) async {
    final query = <String, String>{
      'direction': direction,
      'due': due,
      'page': '$page',
      'per': '$per',
      if (q.trim().isNotEmpty) 'q': q.trim(),
    };
    return PdcPage.fromJson(await _get('management/pdc', query));
  }
}