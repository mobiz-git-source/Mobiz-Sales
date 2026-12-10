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

  /// Receipts of the period (the Collected tile).
  /// kind: all | cash | cheque | bank. userId 0 = everybody.
  static Future<CollectionsPage> collections({
    String period = 'today',
    String? from,
    String? to,
    String kind = 'all',
    int userId = 0,
    String q = '',
    int page = 1,
    int per = 30,
  }) async {
    final query = <String, String>{
      'period': period,
      if (period == 'custom' && from != null && to != null) 'from': from,
      if (period == 'custom' && from != null && to != null) 'to': to,
      'kind': kind,
      if (userId > 0) 'user_id': '$userId',
      if (q.trim().isNotEmpty) 'q': q.trim(),
      'page': '$page',
      'per': '$per',
    };
    return CollectionsPage.fromJson(await _get('management/collections', query));
  }

  /// Customers who owe (the Receivable tile).
  /// filter: all | overdue | over_limit | credit. sort: balance | overdue | days | name.
  static Future<ReceivablesPage> receivables({
    String filter = 'all',
    String sort = 'balance',
    String q = '',
    int page = 1,
    int per = 30,
  }) async {
    final query = <String, String>{
      'filter': filter,
      'sort': sort,
      if (q.trim().isNotEmpty) 'q': q.trim(),
      'page': '$page',
      'per': '$per',
    };
    return ReceivablesPage.fromJson(await _get('management/receivables', query));
  }

  /// One customer's open items.
  static Future<CustomerDues> customerDues(int customerId) async =>
      CustomerDues.fromJson(await _get('management/receivables/$customerId', const {}));

  /// (2026-12-10) the rows behind a "Waiting on you" item without a screen of its own.
  static Future<AttentionList> attentionList(String kind) async =>
      AttentionList.fromJson(await _get('management/attention/$kind', const {}));

  /// (2026-12-10) pending bill type / credit limit changes.
  static Future<CreditRequests> creditRequests() async =>
      CreditRequests.fromJson(await _get('management/credit-requests', const {}));

  /// (2026-12-10) approve or reject one (a reason is needed to reject).
  /// Returns the server's message; throws [ManagementException] with the reason when refused.
  static Future<String> decideCredit(int id, bool approve, {String? remarks}) async {
    final uri = Uri.parse(
        '${RestDatasource().BASE_URL}/api/management/credit-requests/$id/${approve ? 'approve' : 'reject'}');
    final http.Response res;
    try {
      res = await http.post(uri,
          headers: const {'Accept': 'application/json', 'Content-Type': 'application/json'},
          body: jsonEncode({'remarks': remarks ?? ''}));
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
    if (res.statusCode != 200 || body['success'] == false) {
      throw ManagementException(msg ?? 'Could not save the decision', res.statusCode);
    }
    final data = body['data'];
    return (data is Map ? data['message']?.toString() : null) ?? (approve ? 'Approved' : 'Rejected');
  }
}
