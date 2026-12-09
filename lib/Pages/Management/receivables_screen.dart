import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobizapp/Models/appstate.dart';
import 'package:mobizapp/Models/management_dashboard.dart';
import 'package:mobizapp/Pages/Management/mgmt_widgets.dart';
import 'package:mobizapp/Utilities/management_service.dart';
import 'package:mobizapp/confg/mgmt_theme.dart';
import 'package:url_launcher/url_launcher.dart';

/// (2026-12-09) Receivables: customers who owe, behind the dashboard's
/// "Receivable" tile (replaces the old All Dues page there). Filters (all /
/// overdue / over limit / credits), sort, search; tap a customer for the open
/// invoices, last receipt, call and WhatsApp reminder.
class ReceivablesScreen extends StatefulWidget {
  final String filter; // all | overdue | over_limit | credit
  const ReceivablesScreen({super.key, this.filter = 'all'});

  @override
  State<ReceivablesScreen> createState() => _ReceivablesScreenState();
}

class _ReceivablesScreenState extends State<ReceivablesScreen> {
  late String _filter = widget.filter;
  String _sort = 'balance';
  String _q = '';

  ReceivablesPage? _data;
  List<ReceivableRow> _rows = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _reqId = 0;

  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;

  int get _dec => _data?.currencyDecimals ?? 2;

  static const _sorts = {
    'balance': 'Highest balance',
    'overdue': 'Most overdue amount',
    'days': 'Longest overdue',
    'name': 'Name',
  };

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients &&
          _scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        _loadMore();
      }
    });
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    final id = ++_reqId;
    setState(() {
      if (!refresh) _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final p = await ManagementService.receivables(filter: _filter, sort: _sort, q: _q);
      if (!mounted || id != _reqId) return;
      setState(() {
        _data = p;
        _rows = List.of(p.rows);
        _page = 1;
        _hasMore = p.rows.isNotEmpty && _rows.length < p.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _reqId) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final id = _reqId;
    setState(() => _loadingMore = true);
    try {
      final p = await ManagementService.receivables(
          filter: _filter, sort: _sort, q: _q, page: _page + 1);
      if (!mounted || id != _reqId) return;
      setState(() {
        _rows.addAll(p.rows);
        _page += 1;
        _hasMore = p.rows.isNotEmpty && _rows.length < p.total;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || id != _reqId) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _setFilter(String f) {
    if (f == _filter) return;
    HapticFeedback.selectionClick();
    setState(() => _filter = f);
    _load();
  }

  void _onSearch(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final v = _search.text.trim();
      if (v == _q) return;
      _q = v;
      _load();
    });
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final pad = MD.sidePad(context);
    return ValueListenableBuilder<bool>(
      valueListenable: MPrivacy.hidden,
      builder: (_, __, ___) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: MC.mist,
          body: RefreshIndicator(
            onRefresh: () => _load(refresh: true),
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header(pad)),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 0),
                  sliver: SliverToBoxAdapter(child: _filters()),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(pad, 12, pad, 0),
                  sliver: SliverToBoxAdapter(child: _body()),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 48 + MediaQuery.of(context).padding.bottom,
                    child: _loadingMore
                        ? const Center(
                            child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2)))
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(double pad) {
    final s = _data?.summary;
    final (whole, frac) = MF.split(s?.owed ?? 0, decimals: _dec);
    final overduePct = (s == null || s.owed <= 0) ? 0.0 : (s.overdue / s.owed).clamp(0.0, 1.0).toDouble();

    Widget stat(String value, String label, {Color color = Colors.white}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: MT.body.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              const SizedBox(height: 2),
              Text(label, style: MT.onDark.copyWith(fontSize: 12)),
            ],
          ),
        );

    return MgmtTopBar(
      title: 'Receivables',
      subtitle: s == null ? null : '${s.customers} ${s.customers == 1 ? 'customer owes' : 'customers owe'}',
      sidePad: pad,
      actions: [
        MgmtBarButton(
          icon: MPrivacy.hidden.value ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          tooltip: MPrivacy.hidden.value ? 'Show amounts' : 'Hide amounts',
          onTap: MPrivacy.toggle,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total owed', style: MT.onDark),
          const SizedBox(height: 2),
          Opacity(
            opacity: s == null ? 0.35 : 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(AppState().currencyCode, style: MT.bigCurrency),
                  const SizedBox(width: 6),
                  Text(whole, style: MT.big),
                  Text(frac, style: MT.bigDecimals),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          MiniBar(fraction: overduePct, color: const Color(0xFFFF7A7E), height: 6, track: Colors.white24),
          const SizedBox(height: 14),
          Row(
            children: [
              stat(MF.whole(s?.overdue ?? 0), 'Overdue', color: const Color(0xFFFF9EA1)),
              stat('${s?.overdueCustomers ?? 0}', 'Customers overdue'),
              stat('${s?.overLimit ?? 0}', 'Over credit limit'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final s = _data?.summary;
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              MgmtChip(
                  label: 'All',
                  count: s == null ? null : '${s.customers}',
                  selected: _filter == 'all',
                  onTap: () => _setFilter('all')),
              const SizedBox(width: 8),
              MgmtChip(
                  label: 'Overdue',
                  count: s == null ? null : '${s.overdueCustomers}',
                  countColor: MC.rose,
                  selected: _filter == 'overdue',
                  onTap: () => _setFilter('overdue')),
              const SizedBox(width: 8),
              MgmtChip(
                  label: 'Over limit',
                  count: s == null ? null : '${s.overLimit}',
                  countColor: MC.orange,
                  selected: _filter == 'over_limit',
                  onTap: () => _setFilter('over_limit')),
              const SizedBox(width: 8),
              MgmtChip(
                  label: 'Credits',
                  selected: _filter == 'credit',
                  onTap: () => _setFilter('credit')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MgmtSearchBox(
                controller: _search,
                hint: 'Customer name or code',
                onChanged: _onSearch,
                onClear: () {
                  _search.clear();
                  _onSearch('');
                },
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              tooltip: 'Sort',
              initialValue: _sort,
              onSelected: (v) {
                if (v == _sort) return;
                setState(() => _sort = v);
                _load();
              },
              itemBuilder: (_) => [
                for (final e in _sorts.entries)
                  PopupMenuItem(
                    value: e.key,
                    child: Row(
                      children: [
                        Icon(Icons.check_rounded,
                            size: 18, color: e.key == _sort ? MC.indigo : Colors.transparent),
                        const SizedBox(width: 8),
                        Text(e.value),
                      ],
                    ),
                  ),
              ],
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: MC.surface, borderRadius: BorderRadius.circular(MR.chip)),
                child: const Icon(Icons.sort_rounded, color: MC.text, size: 20),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _body() {
    if (_loading) return const MgmtListSkeleton();
    if (_error != null) {
      return MgmtMessage(
          icon: Icons.cloud_off_rounded, text: _error!, error: true, action: 'Try again', onAction: _load);
    }
    if (_rows.isEmpty) {
      return MgmtMessage(
          icon: Icons.verified_outlined,
          text: _q.isNotEmpty
              ? 'No customer matches "$_q".'
              : (_filter == 'overdue' ? 'Nobody is overdue.' : 'Nothing to show here.'));
    }
    final wide = MD.isWide(context);
    final tiles = [for (var i = 0; i < _rows.length; i++) _tile(_rows[i], i)];
    if (wide) {
      // two columns on tablets
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final t in tiles)
            SizedBox(width: (MediaQuery.of(context).size.width - 2 * MD.sidePad(context) - 12) / 2, child: t),
        ],
      );
    }
    return Column(
      children: [
        for (final t in tiles) Padding(padding: const EdgeInsets.only(bottom: 10), child: t),
      ],
    );
  }

  Widget _tile(ReceivableRow r, int i) {
    final usage = r.creditLimit > 0 ? (r.balance / r.creditLimit) : null;
    return Material(
      color: MC.card,
      shape: MD.cardShape(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showCustomerDues(context, r.id, name: r.name),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          child: Column(
            children: [
              Row(
                children: [
                  MgmtAvatar(name: r.name, index: i, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.body.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                            [
                              if (r.code.isNotEmpty) r.code,
                              '${r.openCount} open',
                              if (r.creditDays > 0) '${r.creditDays} days credit',
                            ].join('  ·  '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MT.label.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(MF.money(r.balance, decimals: _dec),
                          style: MT.body.copyWith(
                              fontWeight: FontWeight.w700, color: r.balance < 0 ? MC.teal : MC.text)),
                      if (r.overdue > 0)
                        Text('${MF.whole(r.overdue)} overdue',
                            style: MT.label.copyWith(color: MC.rose, fontSize: 12)),
                    ],
                  ),
                ],
              ),
              if (r.days > 0 || r.overLimit || usage != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (r.days > 0) ...[
                      MgmtTag('${r.days} ${r.days == 1 ? 'day' : 'days'} late',
                          r.days > 90 ? MC.rose : (r.days > 30 ? MC.orange : MC.saffron)),
                      const SizedBox(width: 6),
                    ],
                    if (r.overLimit) ...[
                      const MgmtTag('Over limit', MC.orange),
                      const SizedBox(width: 6),
                    ],
                    if (usage != null)
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                                child: MiniBar(
                                    fraction: usage,
                                    color: usage > 1 ? MC.rose : (usage > 0.8 ? MC.saffron : MC.teal))),
                            const SizedBox(width: 8),
                            Text(
                                MPrivacy.hidden.value
                                    ? 'Limit'
                                    : 'of ${MF.whole(r.creditLimit)}',
                                style: MT.label.copyWith(fontSize: 11.5)),
                          ],
                        ),
                      )
                    else
                      const Spacer(),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── one customer (bottom sheet) ─────────────────────────

/// Opens the customer's open items as a sheet. Used from Receivables and the
/// dashboard (most overdue / top customers).
Future<void> showCustomerDues(BuildContext context, int customerId, {String? name}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: MD.maxContent),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(MR.sheetTop))),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => _CustomerDuesView(id: customerId, name: name, scroll: scroll),
    ),
  );
}

class _CustomerDuesView extends StatefulWidget {
  final int id;
  final String? name;
  final ScrollController scroll;
  const _CustomerDuesView({required this.id, required this.name, required this.scroll});

  @override
  State<_CustomerDuesView> createState() => _CustomerDuesViewState();
}

class _CustomerDuesViewState extends State<_CustomerDuesView> {
  CustomerDues? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await ManagementService.customerDues(widget.id);
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  /// Digits for tel: / wa.me. For WhatsApp the server sends the number with
  /// the right country code (customer's or company's country); without it the
  /// number is used as typed (only + and 00 removed).
  String _digits(String raw, {bool forWhatsapp = false}) {
    var d = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (!forWhatsapp) return d;
    d = d.replaceAll('+', '');
    if (d.startsWith('00')) d = d.substring(2);
    return d;
  }

  Future<void> _open(Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No app on this phone can open that.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No app on this phone can open that.')));
      }
    }
  }

  void _whatsapp(CustomerDues d) {
    final number = d.waNumber ?? d.whatsapp ?? d.phone;
    if (number == null) return;
    final dec = d.currencyDecimals;
    // the message never hides amounts: it goes to the customer
    String m(num v) => NumberFormatCache.money(v, dec);
    final over = d.items.where((i) => i.daysOverdue > 0 && i.balance > 0).toList();
    final b = StringBuffer('Dear ${d.name},\n\n');
    if (over.isNotEmpty) {
      b.writeln('A gentle reminder that the following ${over.length == 1 ? 'invoice is' : 'invoices are'} overdue:');
      for (final i in over.take(10)) {
        b.writeln('• ${i.invoiceNo} (${MF.date(i.date)}): ${AppState().currencyCode} ${m(i.balance)}');
      }
      if (over.length > 10) b.writeln('• and ${over.length - 10} more');
      b.writeln('\nOverdue total: ${AppState().currencyCode} ${m(d.overdue)}');
    }
    b.writeln('Total outstanding: ${AppState().currencyCode} ${m(d.balance)}');
    b.write('\nThank you.');
    _open(Uri.parse('https://wa.me/${_digits(number, forWhatsapp: true)}?text=${Uri.encodeComponent(b.toString())}'));
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return ListView(
        controller: widget.scroll,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          if (widget.name != null) Text(widget.name!, style: MT.title),
          if (_error != null)
            MgmtMessage(icon: Icons.cloud_off_rounded, text: _error!, error: true, action: 'Try again', onAction: _load)
          else
            const MgmtListSkeleton(rows: 5),
        ],
      );
    }
    final dec = d.currencyDecimals;
    final usage = d.creditLimit > 0 ? d.balance / d.creditLimit : null;

    Widget fig(String label, String value, {Color color = MC.text}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: MT.label.copyWith(fontSize: 12)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: MT.body.copyWith(fontWeight: FontWeight.w700, fontSize: 16, color: color)),
              ),
            ],
          ),
        );

    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(d.name, style: MT.title.copyWith(fontSize: 19)),
        if (d.code.isNotEmpty || d.creditDays > 0)
          Text(
              [if (d.code.isNotEmpty) d.code, if (d.creditDays > 0) '${d.creditDays} days credit'].join('  ·  '),
              style: MT.label),
        const SizedBox(height: 16),
        Row(
          children: [
            fig('Balance', MF.money(d.balance, decimals: dec)),
            fig('Overdue', MF.money(d.overdue, decimals: dec), color: d.overdue > 0 ? MC.rose : MC.text),
            if (d.creditLimit > 0) fig('Credit limit', MF.whole(d.creditLimit)),
          ],
        ),
        if (usage != null) ...[
          const SizedBox(height: 12),
          MiniBar(fraction: usage, color: usage > 1 ? MC.rose : (usage > 0.8 ? MC.saffron : MC.teal), height: 6),
          const SizedBox(height: 4),
          Text('${(usage * 100).round()}% of the credit limit used', style: MT.label.copyWith(fontSize: 12)),
        ],
        if (d.lastReceiptDate != null) ...[
          const SizedBox(height: 12),
          Text(
              'Last receipt ${d.lastReceiptNo ?? ''}, ${MF.date(d.lastReceiptDate!)}: '
              '${MF.money(d.lastReceiptAmount ?? 0, decimals: dec)}',
              style: MT.label.copyWith(fontSize: 12.5)),
        ],
        if (d.phone != null || d.whatsapp != null) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              if (d.phone != null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _open(Uri.parse('tel:${_digits(d.phone!)}')),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: const Text('Call'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: MC.ink,
                        side: const BorderSide(color: MC.hairline),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                ),
              if (d.phone != null) const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _whatsapp(d),
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: Text(d.overdue > 0 ? 'Send reminder' : 'WhatsApp'),
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1FA855),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        Text('Open items (${d.items.length})', style: MT.title.copyWith(fontSize: 15)),
        const SizedBox(height: 8),
        if (d.items.isEmpty)
          const MgmtMessage(icon: Icons.verified_outlined, text: 'Nothing open.')
        else
          Container(
            decoration: MD.card(radius: 16),
            child: Column(
              children: [
                for (var i = 0; i < d.items.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: MC.hairline),
                  _item(d.items[i], dec),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _item(OpenItem it, int dec) {
    final isLate = it.daysOverdue > 0 && it.balance > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.invoiceNo.isEmpty ? it.type : it.invoiceNo,
                    style: MT.body.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                    '${it.type == 'Balance' ? 'Opening balance' : it.type}  ·  ${MF.date(it.date)}'
                    '${it.balance > 0 ? '  ·  due ${MF.date(it.dueDate)}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.label.copyWith(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(MF.money(it.balance, decimals: dec),
                  style: MT.body.copyWith(fontWeight: FontWeight.w700, color: it.balance < 0 ? MC.teal : MC.text)),
              const SizedBox(height: 3),
              if (isLate)
                MgmtTag('${it.daysOverdue}d late', it.daysOverdue > 90 ? MC.rose : MC.orange)
              else if (it.paid != 0)
                Text('paid ${MF.whole(it.paid)}', style: MT.label.copyWith(fontSize: 11.5)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Number text for messages sent to customers (never masked).
class NumberFormatCache {
  NumberFormatCache._();
  static String money(num v, int decimals) {
    final s = v.toStringAsFixed(decimals);
    final parts = s.split('.');
    final neg = parts[0].startsWith('-');
    final digits = neg ? parts[0].substring(1) : parts[0];
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
      b.write(digits[i]);
    }
    return '${neg ? '-' : ''}$b${parts.length > 1 ? '.${parts[1]}' : ''}';
  }
}
