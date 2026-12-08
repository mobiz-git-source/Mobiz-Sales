import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobizapp/Models/management_dashboard.dart';

import 'package:mobizapp/Utilities/management_service.dart';
import 'package:mobizapp/confg/mgmt_theme.dart';

/// Cheques (PDC) screen, read-only.
///
/// Open it with:
///   Navigator.pushNamed(context, PdcScreen.routeName, arguments: {
///     'direction': 'in',          // optional: 'in' (default) | 'out'
///     'due': 'overdue',           // optional: overdue | today | week | later | all
///   });
/// - From the dashboard tile: pass no `due` -> Overdue if it has cheques, else Next 7 days.
/// - From an attention item: pass its `action.due`.
class PdcScreen extends StatefulWidget {
  static const routeName = '/pdc';
  const PdcScreen({super.key});

  @override
  State<PdcScreen> createState() => _PdcScreenState();
}

class _PdcScreenState extends State<PdcScreen> {
  static const _amber = Color(0xFFB26A00); // readable amber text on a tint

  String _direction = 'in';
  String _due = 'overdue';
  bool _autoDue = true; // pick the first tab automatically
  String _q = '';

  PdcPage? _data; // page 1 of the current filter: tabs + bounced + total
  List<PdcRow> _rows = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _reqId = 0; // drops answers of outdated requests

  final _scroll = ScrollController();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  bool _argsRead = false;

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
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsRead) return;
    _argsRead = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      final d = args['direction']?.toString();
      if (d == 'in' || d == 'out') _direction = d!;
      final due = args['due']?.toString();
      if (due != null && due.isNotEmpty) {
        _due = due;
        _autoDue = false;
      }
    }
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _searchCtrl.dispose();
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
      final p = await ManagementService.pdc(
          direction: _direction, due: _due, q: _q, page: 1);
      if (!mounted || id != _reqId) return;

      // First open without a tab: Overdue if it has cheques, else Next 7 days.
      if (_autoDue) {
        _autoDue = false;
        if (_due == 'overdue' && (p.tab('overdue')?.count ?? 0) == 0) {
          _due = 'week';
          return _load(refresh: refresh);
        }
      }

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
      final p = await ManagementService.pdc(
          direction: _direction, due: _due, q: _q, page: _page + 1);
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  // ───────────────────────── actions ─────────────────────────

  void _setDirection(String d) {
    if (d == _direction) return;
    setState(() {
      _direction = d;
      _autoDue = true; // re-pick the default tab for this direction
      _due = 'overdue';
    });
    _load();
  }

  void _setDue(String key) {
    if (key == _due) return;
    setState(() => _due = key);
    _load();
  }

  void _onSearchChanged(String _) {
    setState(() {}); // clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _applySearch);
  }

  void _applySearch() {
    final v = _searchCtrl.text.trim();
    if (v == _q) return;
    _q = v;
    _load();
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final groups = _groups();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: MC.mist,
        body: RefreshIndicator(
          onRefresh: () => _load(refresh: true),
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _header()),
              if ((_data?.bounced.count ?? 0) > 0)
                SliverToBoxAdapter(child: _bouncedBanner(_data!.bounced)),
              if (_data != null) SliverToBoxAdapter(child: _tabChips()),
              SliverToBoxAdapter(child: _searchBox()),
              if (_loading)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (_error != null)
                SliverToBoxAdapter(child: _errorBox())
              else if (groups.isEmpty)
                SliverToBoxAdapter(child: _emptyBox())
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => _groupTile(groups[i]),
                    childCount: groups.length,
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 56 + MediaQuery.of(context).padding.bottom,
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
    );
  }

  // ───────────────────────── header (dark top) ─────────────────────────

  Widget _header() {
    final all = _data?.tab('all');
    final (whole, dec) = MF.split(all?.amount ?? 0, decimals: _dec);
    final n = all?.count ?? 0;

    return Container(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.of(context).padding.top + 8, 20, 22),
      decoration: const BoxDecoration(
        color: MC.ink,
        borderRadius:
            BorderRadius.vertical(bottom: Radius.circular(MR.sheetTop)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.maybePop(context),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
              const SizedBox(width: 6),
              Text('Cheques',
                  style: MT.title.copyWith(color: Colors.white, fontSize: 18)),
              const Spacer(),
              _directionSwitch(),
            ],
          ),
          const SizedBox(height: 22),
          Text('Waiting to clear', style: MT.onDark),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(whole, style: MT.big),
                Text(dec, style: MT.bigDecimals),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(_data == null ? ' ' : '$n ${n == 1 ? 'cheque' : 'cheques'}',
              style: MT.onDark),
          const SizedBox(height: 16),
          _splitBar(),
          const SizedBox(height: 12),
          _splitStats(),
        ],
      ),
    );
  }

  Widget _directionSwitch() {
    Widget item(String key, String label) {
      final sel = _direction == key;
      return GestureDetector(
        onTap: () => _setDirection(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: sel ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(MR.chip),
          ),
          child: Text(label,
              style: MT.chip.copyWith(
                  color: sel ? MC.ink : Colors.white60,
                  fontWeight: sel ? FontWeight.w600 : FontWeight.w400)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(MR.chip + 3),
      ),
      child: Row(children: [item('in', 'Received'), item('out', 'Issued')]),
    );
  }

  static const _splitKeys = ['overdue', 'today', 'week', 'later'];
  static const _splitColors = [
    MC.rose,
    MC.saffron,
    MC.lavender,
    Color(0xFF4A4690),
  ];

  Widget _splitBar() {
    final amounts = [
      for (final k in _splitKeys) (_data?.tab(k)?.amount ?? 0).abs()
    ];
    final sum = amounts.fold<double>(0, (a, b) => a + b);
    if (sum == 0) {
      return Container(
        height: 6,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(3),
        ),
      );
    }
    final visible = [
      for (var i = 0; i < amounts.length; i++)
        if (amounts[i] > 0) i
    ];
    return Row(
      children: [
        for (final i in visible)
          Expanded(
            flex: math.max(1, (amounts[i] / sum * 1000).round()),
            child: Container(
              height: 6,
              margin: EdgeInsets.only(right: i == visible.last ? 0 : 3),
              decoration: BoxDecoration(
                color: _splitColors[i],
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    );
  }

  Widget _splitStats() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final k in _splitKeys)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(MF.whole(_data?.tab(k)?.amount ?? 0),
                  style: MT.body.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(_data?.tab(k)?.label ?? '',
                  style: MT.onDark.copyWith(fontSize: 12)),
            ],
          ),
      ],
    );
  }

  // ───────────────────────── bounced / chips / search ─────────────────────────

  Widget _bouncedBanner(PdcBounced b) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: MC.tint(MC.rose),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _setDue('all'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.undo_rounded, color: MC.rose, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: MT.label.copyWith(color: MC.rose, fontSize: 13),
                      children: [
                        TextSpan(
                          text:
                              '${b.count} bounced, ${MF.money(b.amount, decimals: _dec)}. ',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const TextSpan(
                            text: 'Re-present or return them on the web.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabChips() {
    final tabs = _data!.tabs;
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        itemCount: tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final t = tabs[i];
          final sel = t.key == _due;
          final countColor = sel
              ? Colors.white70
              : (t.key == 'overdue' && t.count > 0 ? MC.rose : MC.muted);
          return GestureDetector(
            onTap: () => _setDue(t.key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sel ? MC.ink : Colors.white,
                borderRadius: BorderRadius.circular(MR.chip),
              ),
              child: Text.rich(
                TextSpan(
                  style: MT.chip.copyWith(color: sel ? Colors.white : MC.text),
                  children: [
                    TextSpan(text: '${t.label} '),
                    TextSpan(
                      text: '${t.count}',
                      style: TextStyle(
                          color: countColor, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _searchBox() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(MR.chip),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: MC.muted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: _onSearchChanged,
                onSubmitted: (_) {
                  _debounce?.cancel();
                  _applySearch();
                },
                textInputAction: TextInputAction.search,
                style: MT.body,
                decoration: InputDecoration(
                  hintText: 'Cheque number, customer or receipt',
                  hintStyle: MT.label.copyWith(fontSize: 14),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            if (_searchCtrl.text.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _searchCtrl.clear();
                  _debounce?.cancel();
                  _applySearch();
                  setState(() {});
                },
                child: const Icon(Icons.close_rounded,
                    color: MC.muted, size: 18),
              ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── list ─────────────────────────

  List<_Group> _groups() {
    final out = <_Group>[];
    for (final r in _rows) {
      if (out.isNotEmpty && out.last.key == r.date) {
        out.last.rows.add(r);
      } else {
        out.add(_Group(r.date, r.chequeDate, [r]));
      }
    }
    return out;
  }

  Widget _groupTile(_Group g) {
    final d = g.date;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                children: [
                  Text(d == null ? '' : '${d.day}',
                      style: MT.figure.copyWith(fontWeight: FontWeight.w500)),
                  Text(d == null ? '' : DateFormat('EEE').format(d),
                      style: MT.label.copyWith(fontSize: 11.5)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: MC.card,
                borderRadius: BorderRadius.circular(MR.card),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < g.rows.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: MC.hairline),
                    _row(g.rows[i]),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(PdcRow r) {
    final sub = [
      if (r.chequeNo.isNotEmpty) 'Chq ${r.chequeNo}',
      if (r.bank.isNotEmpty) r.bank,
      if (r.reference.isNotEmpty) r.reference,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.party,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MT.body.copyWith(fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.label.copyWith(fontSize: 12)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(MF.money(r.amount, decimals: _dec),
                  style: MT.body.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              _dueTag(r),
            ],
          ),
        ],
      ),
    );
  }

  /// <0: "N days late" red · 0: Today · 1: Tomorrow · 2-7: in N days (amber)
  /// more than 7: the date (indigo)
  Widget _dueTag(PdcRow r) {
    final d = r.days;
    final String text;
    final Color fg;
    final Color bg;
    if (d < 0) {
      text = '${-d} ${-d == 1 ? 'day' : 'days'} late';
      fg = MC.rose;
      bg = MC.tint(MC.rose);
    } else if (d == 0) {
      text = 'Today';
      fg = _amber;
      bg = MC.tint(MC.saffron);
    } else if (d == 1) {
      text = 'Tomorrow';
      fg = _amber;
      bg = MC.tint(MC.saffron);
    } else if (d <= 7) {
      text = 'in $d days';
      fg = _amber;
      bg = MC.tint(MC.saffron);
    } else {
      text = r.chequeDate == null ? r.date : DateFormat('d MMM').format(r.chequeDate!);
      fg = MC.indigo;
      bg = MC.tint(MC.indigo);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(text,
          style: MT.label
              .copyWith(color: fg, fontSize: 11.5, fontWeight: FontWeight.w500)),
    );
  }

  Widget _emptyBox() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
        child: Column(
          children: [
            const Icon(Icons.inbox_outlined, size: 40, color: MC.muted),
            const SizedBox(height: 10),
            Text('No cheques here', style: MT.label.copyWith(fontSize: 14)),
          ],
        ),
      );

  Widget _errorBox() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 24),
        child: Column(
          children: [
            Text(_error ?? 'Something went wrong',
                textAlign: TextAlign.center,
                style: MT.label.copyWith(fontSize: 14, color: MC.rose)),
            const SizedBox(height: 14),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
}

class _Group {
  final String key; // the row's formatted date, rows are already sorted by it
  final DateTime? date;
  final List<PdcRow> rows;
  _Group(this.key, this.date, this.rows);
}