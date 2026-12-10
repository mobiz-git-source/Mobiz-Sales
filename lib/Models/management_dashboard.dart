// Models for GET management/dashboard and GET management/pdc.
// Parsing is defensive: numbers may arrive as int, double or String,
// and any part may be null (company doesn't use it) -> hide that block.

double _d(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '')) ?? 0;
  return 0;
}

double? _dn(dynamic v) => v == null ? null : _d(v);
int _i(dynamic v) => _d(v).round();
String _s(dynamic v, [String fallback = '']) => v?.toString() ?? fallback;

Map<String, dynamic>? _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : null;

List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) => v is List
    ? v.whereType<Map>().map((e) => f(Map<String, dynamic>.from(e))).toList()
    : <T>[];

/// (value - prev) / |prev| * 100. Returns null when prev is 0 -> hide the change.
double? pctChange(double value, double? prev) {
  if (prev == null || prev == 0) return null;
  return (value - prev) / prev.abs() * 100;
}

// ───────────────────────── shared ─────────────────────────

class AppAction {
  final String screen; // invoice_approvals | pdc | dues | credit_requests | list
  final String? due; // overdue | today | all (pdc only)
  final String? kind; // (2026-12-10) list: draft_invoices | draft_purchases | docs_expired | docs_soon
  const AppAction(this.screen, this.due, [this.kind]);

  static AppAction? from(dynamic v) {
    final m = _map(v);
    if (m == null) return null;
    return AppAction(_s(m['screen']), m['due']?.toString(), m['kind']?.toString());
  }
}

// ───────────────────────── (2026-12-10) lists behind "Waiting on you" ─────────────────────────

class AttentionRow {
  final String title, sub, tone;
  final String? date, badge;
  final double? amount;
  const AttentionRow(this.title, this.sub, this.amount, this.date, this.badge, this.tone);
  factory AttentionRow.fromJson(Map<String, dynamic> j) => AttentionRow(
      _s(j['title']), _s(j['sub']), _dn(j['amount']), j['date']?.toString(), j['badge']?.toString(), _s(j['tone'], 'info'));
}

class AttentionList {
  final String title, note;
  final int decimals;
  final List<AttentionRow> rows;
  const AttentionList(this.title, this.note, this.decimals, this.rows);
  factory AttentionList.fromJson(Map<String, dynamic> j) => AttentionList(
      _s(j['title']), _s(j['note']), _i(j['decimals'] ?? 2), _list(j['rows'], AttentionRow.fromJson));
}

// ───────────────────────── (2026-12-10) customer credit change approvals ─────────────────────────

class CreditRequest {
  final int id, customerId, oldDays, newDays;
  final String customer, oldTerms, newTerms;
  final String? code, requestedBy, requestedAt;
  final double balance, oldLimit, newLimit;
  const CreditRequest({
    required this.id,
    required this.customerId,
    required this.customer,
    required this.code,
    required this.balance,
    required this.oldTerms,
    required this.newTerms,
    required this.oldLimit,
    required this.newLimit,
    required this.oldDays,
    required this.newDays,
    required this.requestedBy,
    required this.requestedAt,
  });
  factory CreditRequest.fromJson(Map<String, dynamic> j) => CreditRequest(
        id: _i(j['id']),
        customerId: _i(j['customer_id']),
        customer: _s(j['customer']),
        code: j['code']?.toString(),
        balance: _d(j['balance']),
        oldTerms: _s(j['old_terms']),
        newTerms: _s(j['new_terms']),
        oldLimit: _d(j['old_limit']),
        newLimit: _d(j['new_limit']),
        oldDays: _i(j['old_days']),
        newDays: _i(j['new_days']),
        requestedBy: j['requested_by']?.toString(),
        requestedAt: j['requested_at']?.toString(),
      );
}

class CreditRequests {
  final bool canApprove;
  final int decimals;
  final List<CreditRequest> items;
  const CreditRequests(this.canApprove, this.decimals, this.items);
  factory CreditRequests.fromJson(Map<String, dynamic> j) => CreditRequests(
      j['can_approve'] == true, _i(j['decimals'] ?? 2), _list(j['items'], CreditRequest.fromJson));
}

class PeriodInfo {
  final String key, label, vs, from, to, prevFrom, prevTo;
  final int days;
  const PeriodInfo({
    required this.key,
    required this.label,
    required this.vs,
    required this.from,
    required this.to,
    required this.prevFrom,
    required this.prevTo,
    required this.days,
  });

  factory PeriodInfo.fromJson(Map<String, dynamic> j) => PeriodInfo(
        key: _s(j['key']),
        label: _s(j['label']),
        vs: _s(j['vs']),
        from: _s(j['from']),
        to: _s(j['to']),
        prevFrom: _s(j['prev_from']),
        prevTo: _s(j['prev_to']),
        days: _i(j['days']),
      );
}

class NameValue {
  final String name;
  final double value;
  const NameValue(this.name, this.value);
  factory NameValue.fromJson(Map<String, dynamic> j) =>
      NameValue(_s(j['name']), _d(j['value']));
}

// ───────────────────────── kpis ─────────────────────────

class KpiTile {
  final String key, label, sub;
  final String? note;
  final double value;
  final double? prev;
  final List<double> spark;
  final double? barPct; // receivables: overdue share
  final double? barValue; // receivables: overdue amount
  final AppAction? action;

  const KpiTile({
    required this.key,
    required this.label,
    required this.value,
    required this.prev,
    required this.sub,
    required this.note,
    required this.spark,
    required this.barPct,
    required this.barValue,
    required this.action,
  });

  double? get change => pctChange(value, prev);

  factory KpiTile.fromJson(Map<String, dynamic> j) {
    final bar = _map(j['bar']);
    return KpiTile(
      key: _s(j['key']),
      label: _s(j['label']),
      value: _d(j['value']),
      prev: _dn(j['prev']),
      sub: _s(j['sub']),
      note: j['note']?.toString(),
      spark: j['spark'] is List ? (j['spark'] as List).map(_d).toList() : [],
      barPct: bar == null ? null : _dn(bar['pct']),
      barValue: bar == null ? null : _dn(bar['value']),
      action: AppAction.from(j['action']),
    );
  }
}

class KpisPart {
  final List<KpiTile> tiles;
  const KpisPart(this.tiles);

  KpiTile? tile(String key) {
    for (final t in tiles) {
      if (t.key == key) return t;
    }
    return null;
  }

  factory KpisPart.fromJson(Map<String, dynamic> j) =>
      KpisPart(_list(j['tiles'], KpiTile.fromJson));
}

// ───────────────────────── collections ─────────────────────────

class KindValue {
  final String key;
  final double value;
  const KindValue(this.key, this.value);
  factory KindValue.fromJson(Map<String, dynamic> j) => KindValue(
      _s(j['key'] ?? j['kind'] ?? j['label']).toLowerCase(), _d(j['value']));
}

class CollectionsPart {
  final double total;
  final double? prev;
  final int count;
  final List<KindValue> byKind; // cash / cheque / bank
  final List<NameValue> byUser;
  const CollectionsPart({
    required this.total,
    required this.prev,
    required this.count,
    required this.byKind,
    required this.byUser,
  });

  double? get change => pctChange(total, prev);

  factory CollectionsPart.fromJson(Map<String, dynamic> j) => CollectionsPart(
        total: _d(j['total']),
        prev: _dn(j['prev']),
        count: _i(j['count']),
        byKind: _list(j['by_kind'], KindValue.fromJson),
        byUser: _list(j['by_user'], NameValue.fromJson),
      );
}

// ───────────────────────── attention ─────────────────────────

class AttentionItem {
  final String tone; // critical | serious | warning | info
  final String title, detail;
  final int count;
  final double? amount;
  final AppAction? action; // null -> not tappable
  const AttentionItem({
    required this.tone,
    required this.title,
    required this.detail,
    required this.count,
    required this.amount,
    required this.action,
  });

  factory AttentionItem.fromJson(Map<String, dynamic> j) => AttentionItem(
        tone: _s(j['tone'], 'info'),
        title: _s(j['title']),
        detail: _s(j['detail']),
        count: _i(j['count']),
        amount: _dn(j['amount']),
        action: AppAction.from(j['action']),
      );
}

class AttentionPart {
  final List<AttentionItem> items;
  const AttentionPart(this.items);
  factory AttentionPart.fromJson(Map<String, dynamic> j) =>
      AttentionPart(_list(j['items'], AttentionItem.fromJson));
}

// ───────────────────────── trend ─────────────────────────

class TrendPart {
  final List<double> current, previous;
  const TrendPart(this.current, this.previous);
  factory TrendPart.fromJson(Map<String, dynamic> j) => TrendPart(
        j['current'] is List ? (j['current'] as List).map(_d).toList() : [],
        j['previous'] is List ? (j['previous'] as List).map(_d).toList() : [],
      );
}

// ───────────────────────── salesmen ─────────────────────────

class SalesmanRow {
  final int rank, count;
  final String name;
  final double value, share, pctOfTop;
  final double? prev;
  const SalesmanRow({
    required this.rank,
    required this.name,
    required this.value,
    required this.count,
    required this.share,
    required this.pctOfTop,
    required this.prev,
  });

  double? get change => pctChange(value, prev);

  factory SalesmanRow.fromJson(Map<String, dynamic> j) => SalesmanRow(
        rank: _i(j['rank']),
        name: _s(j['name']),
        value: _d(j['value']),
        count: _i(j['count']),
        share: _d(j['share']),
        pctOfTop: _d(j['pct_of_top']),
        prev: _dn(j['prev']),
      );
}

class SalesmenPart {
  final List<SalesmanRow> sales;
  final List<SalesmanRow>? orders; // null -> hide the Orders view
  const SalesmenPart(this.sales, this.orders);

  factory SalesmenPart.fromJson(Map<String, dynamic> j) => SalesmenPart(
        _list(j['sales'], SalesmanRow.fromJson),
        j['orders'] == null ? null : _list(j['orders'], SalesmanRow.fromJson),
      );
}

// ───────────────────────── aging ─────────────────────────

class AgingBucket {
  final String key, label;
  final double value;
  final int customers;
  const AgingBucket(this.key, this.label, this.value, this.customers);
  factory AgingBucket.fromJson(Map<String, dynamic> j) => AgingBucket(
      _s(j['key']), _s(j['label']), _d(j['value']), _i(j['customers']));
}

class OverdueCustomer {
  final String name;
  final int days;
  final double value;
  final int id; // customer id (0 if the server didn't send it)
  const OverdueCustomer(this.name, this.days, this.value, [this.id = 0]);
  factory OverdueCustomer.fromJson(Map<String, dynamic> j) =>
      OverdueCustomer(_s(j['name']), _i(j['days']), _d(j['value']), _i(j['id']));
}

class AgingPart {
  final List<AgingBucket> buckets;
  final double credits, total, overdue; // credits is negative
  final List<OverdueCustomer> topOverdue;
  const AgingPart({
    required this.buckets,
    required this.credits,
    required this.total,
    required this.overdue,
    required this.topOverdue,
  });

  factory AgingPart.fromJson(Map<String, dynamic> j) => AgingPart(
        buckets: _list(j['buckets'], AgingBucket.fromJson),
        credits: _d(j['credits']),
        total: _d(j['total']),
        overdue: _d(j['overdue']),
        topOverdue: _list(j['top_overdue'], OverdueCustomer.fromJson),
      );
}

// ───────────────────────── customers ─────────────────────────

class CustomerRow {
  final String name;
  final double value, share, balance;
  final double? prev;
  final int id; // customer id (0 if the server didn't send it)
  const CustomerRow(this.name, this.value, this.share, this.balance, this.prev,
      [this.id = 0]);

  double? get change => pctChange(value, prev);

  factory CustomerRow.fromJson(Map<String, dynamic> j) => CustomerRow(
        _s(j['name']),
        _d(j['value']),
        _d(j['share']),
        _d(j['balance']),
        _dn(j['prev']),
        _i(j['id']),
      );
}

class CustomersPart {
  final List<CustomerRow> rows;
  const CustomersPart(this.rows);
  factory CustomersPart.fromJson(Map<String, dynamic> j) =>
      CustomersPart(_list(j['rows'], CustomerRow.fromJson));
}

// ───────────────────────── cheques (dashboard part) ─────────────────────────

class ChequesPart {
  final double dueIn, overIn; // due-in + overdue-in = "due / overdue" amount
  final Map<String, dynamic> raw; // keep everything else the server sends
  const ChequesPart(this.dueIn, this.overIn, this.raw);

  double get dueOrOverdue => dueIn + overIn;

  factory ChequesPart.fromJson(Map<String, dynamic> j) =>
      ChequesPart(_d(j['due_in']), _d(j['over_in']), j);
}

// ───────────────────────── dashboard ─────────────────────────

class ManagementDashboard {
  final PeriodInfo period;
  final int currencyDecimals;
  final String generatedAt;
  final bool stale; // true -> refresh again in ~20 s

  // Each part is null when the company doesn't use it -> hide the block.
  final KpisPart? kpis;
  final CollectionsPart? collections;
  final AttentionPart? attention;
  final TrendPart? trend;
  final SalesmenPart? salesmen;
  final AgingPart? aging;
  final CustomersPart? customers;
  final ChequesPart? cheques;

  const ManagementDashboard({
    required this.period,
    required this.currencyDecimals,
    required this.generatedAt,
    required this.stale,
    this.kpis,
    this.collections,
    this.attention,
    this.trend,
    this.salesmen,
    this.aging,
    this.customers,
    this.cheques,
  });

  factory ManagementDashboard.fromJson(Map<String, dynamic> j) {
    final p = _map(j['parts']) ?? {};
    T? part<T>(String k, T Function(Map<String, dynamic>) f) {
      final m = _map(p[k]);
      return m == null ? null : f(m);
    }

    return ManagementDashboard(
      period: PeriodInfo.fromJson(_map(j['period']) ?? {}),
      currencyDecimals: j['currency_decimals'] == null
          ? 2
          : _i(j['currency_decimals']),
      generatedAt: _s(j['generated_at']),
      stale: j['stale'] == true,
      kpis: part('kpis', KpisPart.fromJson),
      collections: part('collections', CollectionsPart.fromJson),
      attention: part('attention', AttentionPart.fromJson),
      trend: part('trend', TrendPart.fromJson),
      salesmen: part('salesmen', SalesmenPart.fromJson),
      aging: part('aging', AgingPart.fromJson),
      customers: part('customers', CustomersPart.fromJson),
      cheques: part('cheques', ChequesPart.fromJson),
    );
  }
}

// ───────────────────────── PDC screen ─────────────────────────

class PdcTab {
  final String key, label;
  final int count;
  final double amount;
  const PdcTab(this.key, this.label, this.count, this.amount);
  factory PdcTab.fromJson(Map<String, dynamic> j) => PdcTab(
      _s(j['key']), _s(j['label']), _i(j['count']), _d(j['amount']));
}

class PdcBounced {
  final int count;
  final double amount;
  const PdcBounced(this.count, this.amount);
}

class PdcRow {
  final int id;
  final String type, direction, chequeNo, date, party, reference, bank;
  final DateTime? chequeDate;
  final double amount;
  final int days; // cheque date - today (negative = late)

  const PdcRow({
    required this.id,
    required this.type,
    required this.direction,
    required this.chequeNo,
    required this.chequeDate,
    required this.date,
    required this.party,
    required this.amount,
    required this.reference,
    required this.bank,
    required this.days,
  });

  factory PdcRow.fromJson(Map<String, dynamic> j) => PdcRow(
        id: _i(j['id']),
        type: _s(j['type']),
        direction: _s(j['direction']),
        chequeNo: _s(j['cheque_no']),
        chequeDate: DateTime.tryParse(_s(j['cheque_date'])),
        date: _s(j['date']),
        party: _s(j['party']),
        amount: _d(j['amount']),
        reference: _s(j['reference']),
        bank: _s(j['bank']),
        days: _i(j['days']),
      );
}

class PdcPage {
  final List<PdcTab> tabs;
  final PdcBounced bounced;
  final List<PdcRow> rows;
  final int total, page, per, currencyDecimals;

  const PdcPage({
    required this.tabs,
    required this.bounced,
    required this.rows,
    required this.total,
    required this.page,
    required this.per,
    required this.currencyDecimals,
  });

  PdcTab? tab(String key) {
    for (final t in tabs) {
      if (t.key == key) return t;
    }
    return null;
  }

  factory PdcPage.fromJson(Map<String, dynamic> j) {
    final b = _map(j['bounced']);
    return PdcPage(
      tabs: _list(j['tabs'], PdcTab.fromJson),
      bounced: PdcBounced(b == null ? 0 : _i(b['count']), b == null ? 0 : _d(b['amount'])),
      rows: _list(j['rows'], PdcRow.fromJson),
      total: _i(j['total']),
      page: j['page'] == null ? 1 : _i(j['page']),
      per: j['per'] == null ? 30 : _i(j['per']),
      currencyDecimals:
          j['currency_decimals'] == null ? 2 : _i(j['currency_decimals']),
    );
  }
}
// ───────────────────────── Collections screen (GET management/collections) ─────────────────────────

class KindTotal {
  final String key, label;
  final double value;
  final int count;
  const KindTotal(this.key, this.label, this.value, this.count);
  factory KindTotal.fromJson(Map<String, dynamic> j) =>
      KindTotal(_s(j['key']), _s(j['label']), _d(j['value']), _i(j['count']));
}

class UserTotal {
  final int id;
  final String name;
  final double value;
  final int count;
  const UserTotal(this.id, this.name, this.value, this.count);
  factory UserTotal.fromJson(Map<String, dynamic> j) =>
      UserTotal(_i(j['id']), _s(j['name']), _d(j['value']), _i(j['count']));
}

class ReceiptRow {
  final String id, source, receiptNo, date, customer, type, kind, user;
  final String? time, chequeNo, chequeDate, bank;
  final double amount;

  const ReceiptRow({
    required this.id,
    required this.source,
    required this.receiptNo,
    required this.date,
    required this.time,
    required this.customer,
    required this.type,
    required this.kind,
    required this.amount,
    required this.user,
    required this.chequeNo,
    required this.chequeDate,
    required this.bank,
  });

  factory ReceiptRow.fromJson(Map<String, dynamic> j) => ReceiptRow(
        id: _s(j['id']),
        source: _s(j['source']),
        receiptNo: _s(j['receipt_no']),
        date: _s(j['date']),
        time: j['time']?.toString(),
        customer: _s(j['customer'], '-'),
        type: _s(j['type']),
        kind: _s(j['kind'], 'cash'),
        amount: _d(j['amount']),
        user: _s(j['user']),
        chequeNo: j['cheque_no']?.toString(),
        chequeDate: j['cheque_date']?.toString(),
        bank: j['bank']?.toString(),
      );
}

class CollectionsPage {
  final PeriodInfo? period;
  final int currencyDecimals, count, page, per, filteredCount;
  final double total, prev, filteredTotal;
  final List<KindTotal> byKind;
  final List<UserTotal> byUser;
  final List<ReceiptRow> rows;

  const CollectionsPage({
    required this.period,
    required this.currencyDecimals,
    required this.total,
    required this.prev,
    required this.count,
    required this.byKind,
    required this.byUser,
    required this.filteredTotal,
    required this.filteredCount,
    required this.rows,
    required this.page,
    required this.per,
  });

  double? get change => pctChange(total, prev);

  factory CollectionsPage.fromJson(Map<String, dynamic> j) {
    final p = _map(j['period']);
    final f = _map(j['filtered']) ?? const {};
    return CollectionsPage(
      period: p == null ? null : PeriodInfo.fromJson(p),
      currencyDecimals:
          j['currency_decimals'] == null ? 2 : _i(j['currency_decimals']),
      total: _d(j['total']),
      prev: _d(j['prev']),
      count: _i(j['count']),
      byKind: _list(j['by_kind'], KindTotal.fromJson),
      byUser: _list(j['by_user'], UserTotal.fromJson),
      filteredTotal: _d(f['total']),
      filteredCount: _i(f['count']),
      rows: _list(j['rows'], ReceiptRow.fromJson),
      page: j['page'] == null ? 1 : _i(j['page']),
      per: j['per'] == null ? 30 : _i(j['per']),
    );
  }
}

// ───────────────────────── Receivables screen (GET management/receivables) ─────────────────────────

class ReceivablesSummary {
  final double owed, credits, overdue;
  final int customers, overdueCustomers, overLimit;
  const ReceivablesSummary(this.owed, this.credits, this.overdue,
      this.customers, this.overdueCustomers, this.overLimit);
  factory ReceivablesSummary.fromJson(Map<String, dynamic> j) =>
      ReceivablesSummary(_d(j['owed']), _d(j['credits']), _d(j['overdue']),
          _i(j['customers']), _i(j['overdue_customers']), _i(j['over_limit']));
}

class ReceivableRow {
  final int id, days, openCount, creditDays;
  final String name, code;
  final String? phone, whatsapp;
  final double balance, overdue, creditLimit;

  const ReceivableRow({
    required this.id,
    required this.name,
    required this.code,
    required this.balance,
    required this.overdue,
    required this.days,
    required this.openCount,
    required this.creditLimit,
    required this.creditDays,
    required this.phone,
    required this.whatsapp,
  });

  bool get overLimit => creditLimit > 0 && balance > creditLimit;

  factory ReceivableRow.fromJson(Map<String, dynamic> j) => ReceivableRow(
        id: _i(j['id']),
        name: _s(j['name']),
        code: _s(j['code']),
        balance: _d(j['balance']),
        overdue: _d(j['overdue']),
        days: _i(j['days']),
        openCount: _i(j['open_count']),
        creditLimit: _d(j['credit_limit']),
        creditDays: _i(j['credit_days']),
        phone: _blank(j['phone']),
        whatsapp: _blank(j['whatsapp']),
      );
}

String? _blank(dynamic v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

class ReceivablesPage {
  final int currencyDecimals, total, page, per;
  final ReceivablesSummary summary;
  final List<ReceivableRow> rows;

  const ReceivablesPage({
    required this.currencyDecimals,
    required this.summary,
    required this.rows,
    required this.total,
    required this.page,
    required this.per,
  });

  factory ReceivablesPage.fromJson(Map<String, dynamic> j) => ReceivablesPage(
        currencyDecimals:
            j['currency_decimals'] == null ? 2 : _i(j['currency_decimals']),
        summary: ReceivablesSummary.fromJson(_map(j['summary']) ?? const {}),
        rows: _list(j['rows'], ReceivableRow.fromJson),
        total: _i(j['total']),
        page: j['page'] == null ? 1 : _i(j['page']),
        per: j['per'] == null ? 30 : _i(j['per']),
      );
}

// ───────────────────────── one customer (GET management/receivables/{id}) ─────────────────────────

class OpenItem {
  final int id, daysOverdue;
  final String invoiceNo, type, date, dueDate;
  final double amount, paid, balance;
  const OpenItem({
    required this.id,
    required this.invoiceNo,
    required this.type,
    required this.date,
    required this.dueDate,
    required this.amount,
    required this.paid,
    required this.balance,
    required this.daysOverdue,
  });
  factory OpenItem.fromJson(Map<String, dynamic> j) => OpenItem(
        id: _i(j['id']),
        invoiceNo: _s(j['invoice_no']),
        type: _s(j['type'], 'Invoice'),
        date: _s(j['date']),
        dueDate: _s(j['due_date']),
        amount: _d(j['amount']),
        paid: _d(j['paid']),
        balance: _d(j['balance']),
        daysOverdue: _i(j['days_overdue']),
      );
}

class CustomerDues {
  final int currencyDecimals, id, creditDays;
  final String name, code;
  final String? phone, whatsapp, email, address;
  final String? waNumber; // ready for wa.me (country code added by the server)
  final double creditLimit, balance, overdue;
  final String? lastReceiptNo, lastReceiptDate;
  final double? lastReceiptAmount;
  final List<OpenItem> items;

  const CustomerDues({
    required this.currencyDecimals,
    required this.id,
    required this.name,
    required this.code,
    required this.creditLimit,
    required this.creditDays,
    required this.phone,
    required this.whatsapp,
    required this.email,
    required this.address,
    this.waNumber,
    required this.balance,
    required this.overdue,
    required this.lastReceiptNo,
    required this.lastReceiptDate,
    required this.lastReceiptAmount,
    required this.items,
  });

  factory CustomerDues.fromJson(Map<String, dynamic> j) {
    final c = _map(j['customer']) ?? const {};
    final l = _map(j['last_receipt']);
    return CustomerDues(
      currencyDecimals:
          j['currency_decimals'] == null ? 2 : _i(j['currency_decimals']),
      id: _i(c['id']),
      name: _s(c['name']),
      code: _s(c['code']),
      creditLimit: _d(c['credit_limit']),
      creditDays: _i(c['credit_days']),
      phone: _blank(c['phone']),
      whatsapp: _blank(c['whatsapp']),
      email: _blank(c['email']),
      address: _blank(c['address']),
      waNumber: _blank(c['wa_number']),
      balance: _d(j['balance']),
      overdue: _d(j['overdue']),
      lastReceiptNo: l == null ? null : _s(l['receipt_no']),
      lastReceiptDate: l == null ? null : _s(l['date']),
      lastReceiptAmount: l == null ? null : _d(l['amount']),
      items: _list(j['items'], OpenItem.fromJson),
    );
  }
}
