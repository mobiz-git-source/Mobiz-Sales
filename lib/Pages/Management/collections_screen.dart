import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobizapp/Models/appstate.dart';
import 'package:mobizapp/Models/management_dashboard.dart';
import 'package:mobizapp/Pages/Management/mgmt_widgets.dart';
import 'package:mobizapp/Utilities/management_service.dart';
import 'package:mobizapp/confg/mgmt_theme.dart';

/// (2026-12-09) Collections: the receipts behind the dashboard's "Collected"
/// tile. Same period as the dashboard (changeable here), totals by kind and
/// salesman, search, newest first, grouped by day. Read-only.
///
///   Navigator.push(context, MaterialPageRoute(builder: (_) =>
///       CollectionsScreen(period: 'today')));
class CollectionsScreen extends StatefulWidget {
  final String period; // today | week | month | year | custom
  final String? from, to; // yyyy-MM-dd, custom only

  const CollectionsScreen({super.key, this.period = 'today', this.from, this.to});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  static const _kindColor = {
    'cash': MC.teal,
    'cheque': MC.indigo,
    'bank': Color(0xFF7C73FF),
  };
  static const _kindIcon = {
    'cash': Icons.payments_outlined,
    'cheque': Icons.receipt_long_outlined,
    'bank': Icons.account_balance_outlined,
  };

  late String _period = widget.period;
  late String? _from = widget.from, _to = widget.to;
  String _kind = 'all';
  int _userId = 0;
  String _q = '';

  CollectionsPage? _data;
  List<ReceiptRow> _rows = [];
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

  // ───────────────────────── data ─────────────────────────

  Future<void> _load({bool refresh = false}) async {
    final id = ++_reqId;
    setState(() {
      if (!refresh) _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final p = await ManagementService.collections(
          period: _period, from: _from, to: _to, kind: _kind, userId: _userId, q: _q);
      if (!mounted || id != _reqId) return;
      setState(() {
        _data = p;
        _rows = List.of(p.rows);
        _page = 1;
        _hasMore = p.rows.isNotEmpty && _rows.length < p.filteredCount;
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
      final p = await ManagementService.collections(
          period: _period,
          from: _from,
          to: _to,
          kind: _kind,
          userId: _userId,
          q: _q,
          page: _page + 1);
      if (!mounted || id != _reqId) return;
      setState(() {
        _rows.addAll(p.rows);
        _page += 1;
        _hasMore = p.rows.isNotEmpty && _rows.length < p.filteredCount;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || id != _reqId) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _setPeriod(String key) async {
    if (key == 'custom') {
      final now = DateTime.now();
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
        initialDateRange: (_from != null && _to != null)
            ? DateTimeRange(start: DateTime.parse(_from!), end: DateTime.parse(_to!))
            : null,
      );
      if (r == null || !mounted) return;
      final f = DateFormat('yyyy-MM-dd');
      setState(() {
        _period = 'custom';
        _from = f.format(r.start);
        _to = f.format(r.end);
      });
    } else {
      if (key == _period) return;
      setState(() => _period = key);
    }
    HapticFeedback.selectionClick();
    _load();
  }

  void _setKind(String k) {
    if (k == _kind) return;
    HapticFeedback.selectionClick();
    setState(() => _kind = k);
    _load();
  }

  void _setUser(int id) {
    if (id == _userId) return;
    HapticFeedback.selectionClick();
    setState(() => _userId = id);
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
                  padding: EdgeInsets.fromLTRB(pad, 4, pad, 0),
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
    final d = _data;
    final (whole, frac) = MF.split(d?.total ?? 0, decimals: _dec);
    final ch = d?.change;
    const periods = [
      ['today', 'Today'],
      ['week', 'Week'],
      ['month', 'Month'],
      ['year', 'Year'],
      ['custom', 'Dates'],
    ];
    String label(String k, String l) {
      if (k == 'custom' && _period == 'custom' && _from != null && _to != null) {
        final f = DateFormat('d MMM');
        return '${f.format(DateTime.parse(_from!))} – ${f.format(DateTime.parse(_to!))}';
      }
      return l;
    }

    return MgmtTopBar(
      title: 'Collections',
      subtitle: d?.period?.label,
      sidePad: pad,
      actions: [
        MgmtBarButton(
          icon: MPrivacy.hidden.value
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          tooltip: MPrivacy.hidden.value ? 'Show amounts' : 'Hide amounts',
          onTap: MPrivacy.toggle,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in periods)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label(p[0], p[1])),
                      selected: _period == p[0],
                      onSelected: (_) => _setPeriod(p[0]),
                      showCheckmark: false,
                      labelStyle: MT.chip.copyWith(
                          color: _period == p[0] ? MC.ink : Colors.white70),
                      selectedColor: Colors.white,
                      backgroundColor: Colors.white.withOpacity(0.08),
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Collected', style: MT.onDark),
          const SizedBox(height: 2),
          Opacity(
            opacity: d == null ? 0.35 : 1,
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
          const SizedBox(height: 4),
          Text.rich(TextSpan(style: MT.onDark, children: [
            if (ch != null)
              TextSpan(
                  text: '${MF.pct(ch)}  ',
                  style: TextStyle(
                      color: ch >= 0 ? const Color(0xFF2FD1BC) : const Color(0xFFFF7A7E),
                      fontWeight: FontWeight.w600)),
            TextSpan(
                text: d == null
                    ? ' '
                    : '${d.count} ${d.count == 1 ? 'receipt' : 'receipts'}'
                        '${d.period == null ? '' : ', vs ${d.period!.vs}'}'),
          ])),
          if (d != null && d.total > 0) ...[
            const SizedBox(height: 14),
            SegBar(
              values: [for (final k in d.byKind) k.value],
              colors: [for (final k in d.byKind) _kindColor[k.key] ?? MC.lavender],
              track: Colors.white24,
              height: 6,
            ),
          ],
        ],
      ),
    );
  }

  Widget _filters() {
    final d = _data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              MgmtChip(
                  label: 'All',
                  selected: _kind == 'all',
                  onTap: () => _setKind('all')),
              for (final k in d?.byKind ?? const <KindTotal>[]) ...[
                const SizedBox(width: 8),
                MgmtChip(
                  label: k.label,
                  count: MF.whole(k.value),
                  countColor: _kindColor[k.key],
                  selected: _kind == k.key,
                  onTap: () => _setKind(k.key),
                ),
              ],
            ],
          ),
        ),
        if ((d?.byUser.length ?? 0) > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: d!.byUser.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return MgmtChip(
                      label: 'All salesmen',
                      selected: _userId == 0,
                      onTap: () => _setUser(0));
                }
                final u = d.byUser[i - 1];
                return MgmtChip(
                  label: u.name,
                  count: MF.whole(u.value),
                  selected: _userId == u.id,
                  onTap: () => _setUser(u.id),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 12),
        MgmtSearchBox(
          controller: _search,
          hint: 'Receipt no, customer or cheque',
          onChanged: _onSearch,
          onClear: () {
            _search.clear();
            _onSearch('');
          },
        ),
        if (d != null && (_kind != 'all' || _userId > 0 || _q.isNotEmpty))
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(
                '${d.filteredCount} ${d.filteredCount == 1 ? 'receipt' : 'receipts'}, '
                '${MF.money(d.filteredTotal, decimals: _dec)}',
                style: MT.label),
          ),
      ],
    );
  }

  Widget _body() {
    if (_loading) return const MgmtListSkeleton();
    if (_error != null) {
      return MgmtMessage(
          icon: Icons.cloud_off_rounded,
          text: _error!,
          error: true,
          action: 'Try again',
          onAction: _load);
    }
    if (_rows.isEmpty) {
      return const MgmtMessage(
          icon: Icons.receipt_long_outlined,
          text: 'No receipts for this selection.');
    }
    // group by day, newest first (rows already come sorted)
    final groups = <String, List<ReceiptRow>>{};
    for (final r in _rows) {
      groups.putIfAbsent(r.date, () => []).add(r);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Row(
              children: [
                Expanded(child: Text(MF.dayLabel(e.key), style: MT.title.copyWith(fontSize: 15))),
                Text(MF.money(e.value.fold<double>(0, (a, r) => a + r.amount), decimals: _dec),
                    style: MT.label.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            decoration: MD.card(),
            child: Column(
              children: [
                for (var i = 0; i < e.value.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 68, color: MC.hairline),
                  _row(e.value[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _row(ReceiptRow r) {
    final c = _kindColor[r.kind] ?? MC.indigo;
    return InkWell(
      borderRadius: BorderRadius.circular(MR.card),
      onTap: () => _details(r),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: MC.tint(c), borderRadius: BorderRadius.circular(MR.tile)),
              child: Icon(_kindIcon[r.kind] ?? Icons.payments_outlined, color: c, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.customer,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.body.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                      [r.receiptNo, r.user, if (r.time != null) r.time!]
                          .where((e) => e.isNotEmpty)
                          .join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.label.copyWith(fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(MF.money(r.amount, decimals: _dec),
                style: MT.body.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  void _details(ReceiptRow r) {
    final c = _kindColor[r.kind] ?? MC.indigo;
    Widget line(String k, String? v) => (v == null || v.isEmpty)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Expanded(child: Text(k, style: MT.label.copyWith(fontSize: 13))),
                Flexible(
                    child: Text(v,
                        textAlign: TextAlign.right,
                        style: MT.body.copyWith(fontWeight: FontWeight.w600))),
              ],
            ),
          );
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(MR.sheetTop))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text(r.customer,
                          style: MT.title, maxLines: 2, overflow: TextOverflow.ellipsis)),
                  MgmtTag(r.type.isEmpty ? r.kind : r.type, c),
                ],
              ),
              const SizedBox(height: 6),
              Text(MF.money(r.amount, decimals: _dec), style: MT.figure.copyWith(fontSize: 26)),
              const SizedBox(height: 10),
              const Divider(color: MC.hairline),
              line('Receipt', r.receiptNo),
              line('Date', '${MF.date(r.date)}${r.time == null ? '' : ', ${r.time}'}'),
              line('Collected by', r.user),
              line('Cheque no', r.chequeNo),
              line('Cheque date', r.chequeDate == null ? null : MF.date(r.chequeDate!)),
              line('Bank', r.bank),
              line('Entered from', r.source == 'app' ? 'Mobile app' : 'Web'),
            ],
          ),
        ),
      ),
    );
  }
}
