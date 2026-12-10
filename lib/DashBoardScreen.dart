import 'package:mobizapp/Pages/Management/attention_list_screen.dart';
import 'package:mobizapp/Pages/Management/credit_requests_screen.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobizapp/InvoiceApproval/approval_list_screen.dart';
import 'package:mobizapp/InvoiceApproval/push_router.dart';
import 'package:mobizapp/Models/appstate.dart';
import 'package:mobizapp/Models/management_dashboard.dart';
import 'package:mobizapp/Pages/Cheque/PdcScreen.dart';
import 'package:mobizapp/Pages/Management/collections_screen.dart';
import 'package:mobizapp/Pages/Management/mgmt_widgets.dart';
import 'package:mobizapp/Pages/Management/receivables_screen.dart';


import 'package:mobizapp/Pages/Notifications/notifications.dart';


import 'package:mobizapp/Utilities/app_access.dart';
import 'package:mobizapp/Utilities/management_service.dart';
import 'package:mobizapp/Utilities/server_logout.dart';
import 'package:mobizapp/confg/mgmt_theme.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import 'Pages/loginpage.dart';
import 'Utilities/auth_client.dart';
import 'Utilities/sharepref.dart';

class DashboardScreen extends StatefulWidget {
  static const routeName = "/dashboard";

  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  static const _amber = Color(0xFFB26A00);
  static const _collapseAt = 250.0;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _scroll = ScrollController();
  final _collapsed = ValueNotifier<bool>(false);

  // period
  String _period = 'today'; // today | week | month | year | custom
  String? _from, _to; // yyyy-MM-dd, only for custom

  // data
  ManagementDashboard? _data;
  PdcPage? _pdc; // full pending total for the PDC tile
  bool _loading = true;
  String? _error;
  int _reqId = 0;
  Timer? _staleTimer;
  Timer? _autoTimer; // refreshes every 5 minutes while the app is open
  bool _inForeground = true;

  int _salesTab = 0; // 0 sales · 1 collection · 2 orders
  int notificationCount = 0;
  String _appVersion = 'Loading...';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PushRouter.approvalsChanged.addListener(_onApprovalsChanged);
    _scroll.addListener(() {
      _collapsed.value = _scroll.hasClients && _scroll.offset > _collapseAt;
    });
    MPrivacy.load();
    _load();
    _fetchAppVersion();
    _autoTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      // only while the app is on screen and the dashboard is the top page
      if (_inForeground && mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        _load(silent: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUnreadCount();
      PushRouter.consumePending();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PushRouter.approvalsChanged.removeListener(_onApprovalsChanged);
    _staleTimer?.cancel();
    _autoTimer?.cancel();
    _scroll.dispose();
    _collapsed.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      AppAccess.refresh().then((_) {
        if (mounted) _load(silent: true);
      });
      _loadUnreadCount();
    }
  }

  void _onApprovalsChanged() {
    _load(silent: true);
    _loadUnreadCount();
  }

  // ───────────────────────── data ─────────────────────────

  Future<void> _load({bool silent = false}) async {
    final id = ++_reqId;
    _staleTimer?.cancel();
    if (!silent) setState(() => _loading = true);
    try {
      final d = await ManagementService.dashboard(
          period: _period, from: _from, to: _to);
      if (!mounted || id != _reqId) return;
      setState(() {
        _data = d;
        _error = null;
        _loading = false;
      });
      // figures up to a day old are shown while new ones build
      if (d.stale) {
        _staleTimer =
            Timer(const Duration(seconds: 20), () => _load(silent: true));
      }
      if (d.cheques != null) _loadPdc();
    } catch (e) {
      if (!mounted || id != _reqId) return;
      setState(() {
        _loading = false;
        if (_data == null) _error = e.toString();
      });
      if (_data != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _loadPdc() async {
    try {
      final p = await ManagementService.pdc(direction: 'in', due: 'all', per: 1);
      if (mounted) setState(() => _pdc = p);
    } catch (_) {} // the tile falls back to the dashboard's cheques part
  }

  Future<void> _refresh() async {
    _loadUnreadCount();
    await _load(silent: true);
  }

  Future<void> _loadUnreadCount() async {
    try {
      final list = await NotificationService.getNotifications();
      final unread = list.where((e) {
        if (e is! Map) return false;
        final r = e['is_read'];
        return !(r == true || r == 1 || r == '1');
      }).length;
      if (!mounted) return;
      setState(() => notificationCount = unread);
    } catch (_) {}
  }

  Future<void> _fetchAppVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) setState(() => _appVersion = info.version);
  }

  // ───────────────────────── actions ─────────────────────────

  void _setPeriod(String key) {
    if (key == 'custom') {
      _pickRange();
      return;
    }
    if (key == _period) return;
    HapticFeedback.selectionClick();
    setState(() => _period = key);
    _load();
  }

  // ───────────────────────── navigation to the detail screens ─────────────────────────

  void _openCollections() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => CollectionsScreen(period: _period, from: _from, to: _to)));

  void _openReceivables({String filter = 'all'}) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => ReceivablesScreen(filter: filter)));

  void _openCustomer(int id, String name) {
    if (id > 0) {
      showCustomerDues(context, id, name: name);
    } else {
      _openReceivables();
    }
  }

  /// Share the period's headline figures (WhatsApp or any app that takes text).
  Future<void> _shareSummary() async {
    final d = _data;
    if (d == null) return;
    final dec = d.currencyDecimals;
    final cur = AppState().currencyCode;
    // the summary is for people the manager chooses to send it to: never masked
    String m(num v) => NumberFormatCache.money(v, dec);
    final sales = d.kpis?.tile('sales');
    final r = d.kpis?.tile('receivables');
    final lines = <String>[
      '*${d.period.label}* (${d.period.from}${d.period.to != d.period.from ? ' to ${d.period.to}' : ''})',
      if (sales != null)
        'Net sales: $cur ${m(sales.value)}${sales.change == null ? '' : ' (${MF.pct(sales.change)} vs ${d.period.vs})'}',
      if (d.collections != null)
        'Collected: $cur ${m(d.collections!.total)} from ${d.collections!.count} receipts',
      if (r != null) 'Receivable: $cur ${m(r.value)}, overdue $cur ${m(r.barValue ?? 0)}',
      if (_pdc?.tab('all') != null) 'Cheques in hand: $cur ${m(_pdc!.tab('all')!.amount)}',
      if ((d.salesmen?.sales ?? const []).isNotEmpty)
        'Top salesman: ${d.salesmen!.sales.first.name} ($cur ${m(d.salesmen!.sales.first.value)})',
    ];
    final text = lines.join('\n');
    try {
      final ok = await launchUrl(
          Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
          mode: LaunchMode.externalApplication);
      if (ok) return;
    } catch (_) {}
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Summary copied. Paste it in any app.')));
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final fmt = DateFormat('yyyy-MM-dd');
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: (_from != null && _to != null)
          ? DateTimeRange(
              start: DateTime.parse(_from!), end: DateTime.parse(_to!))
          : null,
    );
    if (r == null) return;
    setState(() {
      _period = 'custom';
      _from = fmt.format(r.start);
      _to = fmt.format(r.end);
    });
    _load();
  }

  void _openAction(AppAction? a) {
    if (a == null) return;
    switch (a.screen) {
      case 'invoice_approvals':
        Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ApprovalListScreen()))
            .then((_) => _load(silent: true));
        break;
      case 'pdc':
        Navigator.pushNamed(context, PdcScreen.routeName, arguments: {
          'direction': 'in',
          if (a.due != null) 'due': a.due,
        });
        break;
      case 'dues':
        _openReceivables(filter: 'overdue');
        break;
      // (2026-12-10) credit changes to approve, and the lists behind drafts / documents
      case 'credit_requests':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const CreditRequestsScreen()))
            .then((_) => _load(silent: true));
        break;
      case 'list':
        if (a.kind != null) {
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => AttentionListScreen(kind: a.kind!, title: 'Waiting on you')));
        }
        break;
    }
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    // rebuild everything when "Hide amounts" is switched
    return ValueListenableBuilder<bool>(
      valueListenable: MPrivacy.hidden,
      builder: (_, __, ___) => _page(context),
    );
  }

  Widget _page(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: MC.mist,
        drawer: _drawer(),
        body: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _refresh,
              edgeOffset: MediaQuery.of(context).padding.top,
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        _header(),
                        // the white sheet slides up over the bottom of the chart
                        Transform.translate(
                          offset: const Offset(0, -28),
                          child: _sheet(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: _collapsed,
                builder: (_, c, __) => IgnorePointer(
                  ignoring: !c,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: c ? 1 : 0,
                    child: _compactBar(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── header ─────────────────────────

  String _greeting() {
    final h = DateTime.now().hour;
    final g = h < 12 ? 'morning' : (h < 17 ? 'afternoon' : 'evening');
    final n = (AppState().name ?? '').trim();
    return n.isEmpty ? 'Good $g' : 'Good $g, $n';
  }

  Widget _header() {
    final pad = MD.sidePad(context, min: 20);
    final d = _data;
    final sales = d?.kpis?.tile('sales');
    final dec = d?.currencyDecimals ?? 2;
    final (whole, frac) = MF.split(sales?.value ?? 0, decimals: dec);
    final ch = sales?.change;
    final tail = [
      if (d != null) 'vs ${d.period.vs}',
      if ((sales?.sub ?? '').isNotEmpty) sales!.sub,
      if ((sales?.note ?? '').isNotEmpty) sales!.note!,
    ].join(' · ');
    final trend = d?.trend;

    return Container(
      color: MC.ink,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _scaffoldKey.currentState?.openDrawer(),
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                          colors: [Color(0xFF7C73FF), MC.indigo]),
                    ),
                    child: Text(
                      ((AppState().name ?? '?').trim().isEmpty
                              ? '?'
                              : AppState().name!.trim()[0])
                          .toUpperCase(),
                      style: MT.body.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MT.title
                              .copyWith(color: Colors.white, fontSize: 16)),
                      Text(
                          d == null || d.generatedAt.isEmpty
                              ? ' '
                              : 'Updated ${d.generatedAt}',
                          style: MT.onDark.copyWith(fontSize: 12)),
                    ],
                  ),
                ),
                MgmtBarButton(
                  icon: MPrivacy.hidden.value
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  tooltip: MPrivacy.hidden.value ? 'Show amounts' : 'Hide amounts',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    MPrivacy.toggle();
                  },
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () =>
                      Navigator.pushNamed(context, NotificationPage.routeName)
                          .then((_) => _loadUnreadCount()),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        shape: BoxShape.circle),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.notifications_none_rounded,
                            color: Colors.white, size: 22),
                        if (notificationCount > 0)
                          Positioned(
                            right: 11,
                            top: 10,
                            child: Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: MC.saffron,
                                shape: BoxShape.circle,
                                border: Border.all(color: MC.ink, width: 1.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _periodChips(pad),
          const SizedBox(height: 20),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sales?.label ?? 'Net sales', style: MT.onDark),
                const SizedBox(height: 4),
                Opacity(
                  opacity: _data == null ? 0.35 : 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(AppState().currencyCode,
                            style: MT.bigCurrency),
                        const SizedBox(width: 6),
                        Text(whole, style: MT.big),
                        Text(frac, style: MT.bigDecimals),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    style: MT.onDark.copyWith(fontSize: 13),
                    children: [
                      if (ch != null)
                        TextSpan(
                          text: '${MF.pct(ch)}  ',
                          style: TextStyle(
                              color: ch >= 0
                                  ? const Color(0xFF2FD1BC)
                                  : const Color(0xFFFF7A7E),
                              fontWeight: FontWeight.w600),
                        ),
                      TextSpan(text: tail),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Sparkline(
            current: (trend != null && trend.current.length >= 2)
                ? trend.current
                : (sales?.spark ?? const []),
            previous: trend?.previous ?? const [],
          ),
        ],
      ),
    );
  }

  Widget _periodChips(double pad) {
    const items = [
      ['today', 'Today'],
      ['week', 'Week'],
      ['month', 'Month'],
      ['year', 'Year'],
      ['custom', 'Dates'],
    ];
    String label(String key, String fallback) {
      if (key == 'custom' && _period == 'custom' && _from != null && _to != null) {
        final f = DateFormat('d MMM');
        return '${f.format(DateTime.parse(_from!))} – ${f.format(DateTime.parse(_to!))}';
      }
      return fallback;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: pad),
      child: Row(
        children: [
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(right: 22),
              child: InkWell(
                onTap: () => _setPeriod(it[0]),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label(it[0], it[1]),
                      style: MT.body.copyWith(
                        color: _period == it[0] ? Colors.white : Colors.white54,
                        fontWeight: _period == it[0]
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: 2,
                      width: 22,
                      decoration: BoxDecoration(
                        color:
                            _period == it[0] ? MC.saffron : Colors.transparent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// One-line bar that fades in once the top area has scrolled away.
  Widget _compactBar() {
    final d = _data;
    final sales = d?.kpis?.tile('sales');
    const quick = [
      ['today', 'Today'],
      ['week', 'Week'],
      ['month', 'Month'],
    ];
    return Container(
      color: MC.ink,
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.of(context).padding.top + 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d?.period.label ?? '',
                    style: MT.title.copyWith(color: Colors.white)),
                Text(
                    'Net sales ${MF.money(sales?.value ?? 0, decimals: d?.currencyDecimals ?? 2)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.onDark.copyWith(fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(MR.chip),
            ),
            child: Row(
              children: [
                for (final q in quick)
                  GestureDetector(
                    onTap: () => _setPeriod(q[0]),
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _period == q[0] ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(MR.chip),
                      ),
                      child: Text(q[1],
                          style: MT.chip.copyWith(
                              fontSize: 12.5,
                              color: _period == q[0] ? MC.ink : Colors.white60)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── sheet ─────────────────────────

  Widget _sheet() {
    final d = _data;
    final minH = (MediaQuery.of(context).size.height - 240)
        .clamp(0.0, double.infinity)
        .toDouble(); // keep the sheet full-height
    final pad = MD.sidePad(context);

    Widget body;
    if (d == null) {
      body = _error != null ? _errorBox() : _skeleton();
    } else {
      final att = d.attention?.items ?? const <AttentionItem>[];
      final sal = d.salesmen;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _kpiCard(d),
          if (att.isNotEmpty) ...[
            const SizedBox(height: 22),
          _sectionHeader('Waiting on you', trailing: '${att.length}'),
            _attentionCard(att),
          ],
          if (sal != null && sal.sales.isNotEmpty) ...[
            const SizedBox(height: 22),
            _salesmenSection(d),
          ],
          if (d.aging != null && d.aging!.buckets.isNotEmpty) ...[
            const SizedBox(height: 22),
            _agingSection(d.aging!),
          ],
          if (d.customers != null && d.customers!.rows.isNotEmpty) ...[
            const SizedBox(height: 22),
            _customersSection(d),
          ],
        ],
      );
    }

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minH),
      decoration: const BoxDecoration(
        color: MC.mist,
        borderRadius: BorderRadius.vertical(top: Radius.circular(MR.sheetTop)),
      ),
      padding: EdgeInsets.fromLTRB(
          pad, 16, pad, 28 + MediaQuery.of(context).padding.bottom + 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 3,
            child: _loading && d != null
                ? const LinearProgressIndicator(
                    color: MC.indigo, backgroundColor: Colors.transparent)
                : null,
          ),
          const SizedBox(height: 10),
          body,
        ],
      ),
    );
  }

  Widget _skeleton() {
    Widget box(double h) => Container(
          height: h,
          margin: const EdgeInsets.only(bottom: 18),
          decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(MR.card)),
        );
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.white,
      child: Column(children: [box(210), box(200), box(260)]),
    );
  }

  Widget _errorBox() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 50),
        child: Center(
          child: Column(
            children: [
              Text(_error ?? 'Something went wrong',
                  textAlign: TextAlign.center,
                  style: MT.label.copyWith(fontSize: 14, color: MC.rose)),
              const SizedBox(height: 12),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );

  // ───────────────────────── small builders ─────────────────────────

  Widget _card({required Widget child, EdgeInsets? padding}) => DecoratedBox(
        decoration: MD.card(),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(MR.card),
          clipBehavior: Clip.antiAlias,
          child: Padding(
              padding: padding ?? const EdgeInsets.all(16), child: child),
        ),
      );

  Widget _sectionHeader(String title, {String? trailing, VoidCallback? onLink, String? link}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: MT.title)),
          if (trailing != null)
            Text(trailing, style: MT.link),
          if (link != null)
            InkWell(onTap: onLink, child: Text(link, style: MT.link)),
        ],
      ),
    );
  }

  Widget _tag(String text, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(text,
            style: MT.label
                .copyWith(color: fg, fontSize: 11.5, fontWeight: FontWeight.w500)),
      );

   Widget _change(double? pct, String tail) {
  
    final t = (pct == null && tail.startsWith(', ')) ? tail.substring(2) : tail;
    final glue = (t.isEmpty || t.startsWith(',')) ? '' : ' ';
    return Text.rich(
      TextSpan(
        style: MT.label.copyWith(fontSize: 12),
        children: [
          if (pct != null)
            TextSpan(
              text: '${MF.pct(pct, digits: 0)}$glue',
              style: TextStyle(
                  color: MF.pctColor(pct), fontWeight: FontWeight.w600),
            ),
          TextSpan(text: t),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  // ───────────────────────── KPI card (one card, 2 × 2) ─────────────────────────

  // (2026-12-10) each figure is its own card with a coloured icon (was one
  // box cut into plain rectangles)
  Widget _cell({
    required String label,
    required String value,
    Widget? bottom,
    VoidCallback? onTap,
    IconData icon = Icons.insights_outlined,
    Color color = MC.indigo,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: MD.card(radius: 18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: MC.tint(color),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 18, color: color),
                    ),
                    const Spacer(),
                    if (onTap != null)
                      Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(color: MC.surface, shape: BoxShape.circle),
                        child: const Icon(Icons.arrow_forward_rounded, size: 15, color: MC.muted),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: MT.label),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: MT.figure),
                ),
                if (bottom != null) ...[const SizedBox(height: 8), bottom],
              ],
            ),
          ),
        ),
      ),
    );
  }

  (IconData, Color) _tileLook(String key) {
    switch (key) {
      case 'cash':
        return (Icons.account_balance_outlined, MC.teal);
      case 'payables':
        return (Icons.outbox_outlined, MC.orange);
      case 'purchases':
        return (Icons.shopping_cart_outlined, MC.indigo);
      case 'returns':
        return (Icons.assignment_return_outlined, MC.rose);
      default:
        return (Icons.insights_outlined, MC.indigo);
    }
  }

  Widget _kpiCard(ManagementDashboard d) {
    final dec = d.currencyDecimals;
    final cells = <Widget>[];

    // Collection
    final c = d.collections;
    if (c != null) {
      const kindColors = {'cash': MC.teal, 'cheque': MC.indigo, 'bank': MC.lavender};
      cells.add(_cell(
        label: 'Collected',
        value: MF.money(c.total, decimals: dec),
        onTap: _openCollections,
        icon: Icons.savings_outlined,
        color: MC.teal,
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegBar(
              values: [for (final k in c.byKind) k.value],
              colors: [
                for (final k in c.byKind)
                  kindColors[k.key] ?? MC.lavender
              ],
            ),
            const SizedBox(height: 8),
            _change(c.change, 'from ${c.count} receipts'),
          ],
        ),
      ));
    }

    // Receivables
    final r = d.kpis?.tile('receivables');
    if (r != null) {
      cells.add(_cell(
        label: r.label.isEmpty ? 'Receivable' : r.label,
        value: MF.money(r.value, decimals: dec),
        onTap: _openReceivables,
        icon: Icons.account_balance_wallet_outlined,
        color: MC.rose,
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MiniBar(
                fraction: (r.barPct ?? 0) / 100, color: MC.rose, height: 5),
            const SizedBox(height: 8),
            Text(
                '${MF.whole(r.barValue ?? 0)} overdue',
                style: MT.label.copyWith(color: MC.rose, fontSize: 12)),
            if (r.sub.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(r.sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MT.label.copyWith(fontSize: 11.5)),
            ],
          ],
        ),
      ));
    }

    // PDC in hand
    if (d.cheques != null) {
      final all = _pdc?.tab('all');
      final over = _pdc?.tab('overdue')?.count ?? 0;
      final week = _pdc?.tab('week')?.count ?? 0;
      cells.add(_cell(
        label: 'Cheques in hand',
        value: MF.money(all?.amount ?? d.cheques!.dueOrOverdue, decimals: dec),
        onTap: () => Navigator.pushNamed(context, PdcScreen.routeName),
        icon: Icons.payments_outlined,
        color: MC.indigo,
        bottom: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            if (over > 0) _tag('$over late', MC.rose, MC.tint(MC.rose)),
            if (week > 0)
              _tag('$week this week', _amber, MC.tint(MC.saffron)),
          ],
        ),
      ));
    }

    // Sales orders
    final o = d.kpis?.tile('orders');
    if (o != null) {
      cells.add(_cell(
        label: o.label.isEmpty ? 'Sales orders' : o.label,
        value: MF.money(o.value, decimals: dec),
        icon: Icons.receipt_long_outlined,
        color: const Color(0xFFB26A00),
        // TODO: open the sales orders list here if you want a tap target
        bottom: _change(o.change, o.sub.isEmpty ? '' : ', ${o.sub}'),
      ));
    }

    // Extra tiles the server may add (cash, payables, purchases, profit)
    for (final t in d.kpis?.tiles ?? const <KpiTile>[]) {
      // (2026-12-10) net profit is not shown (it is not the true profit without stock / period-end entries)
      if (const ['sales', 'receivables', 'orders', 'profit'].contains(t.key)) continue;
      final look = _tileLook(t.key);
      cells.add(_cell(
        label: t.label,
        value: MF.money(t.value, decimals: dec),
        icon: look.$1,
        color: look.$2,
      bottom: _change(t.change, (t.change != null && t.sub.isNotEmpty) ? ', ${t.sub}' : t.sub),
      ));
    }

    if (cells.isEmpty) return const SizedBox.shrink();

    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 12));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: cells[i]),
            const SizedBox(width: 12),
            Expanded(child: i + 1 < cells.length ? cells[i + 1] : const SizedBox()),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }

  // ───────────────────────── needs attention ─────────────────────────

  IconData _attIcon(AppAction? a) {
    switch (a?.screen) {
      case 'invoice_approvals':
        return Icons.fact_check_outlined;
      case 'pdc':
        return Icons.payments_outlined;
      case 'dues':
        return Icons.schedule_rounded;
      case 'credit_requests':
        return Icons.verified_user_outlined;
      case 'list':
        return (a?.kind ?? '').startsWith('docs')
            ? Icons.description_outlined
            : Icons.edit_note_rounded;
      default:
        return Icons.info_outline_rounded;
    }
  }

  Widget _attentionCard(List<AttentionItem> items) {
    return _card(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Divider(height: 1, color: MC.hairline),
              ),
            InkWell(
              onTap: items[i].action == null
                  ? null
                  : () => _openAction(items[i].action),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: MC.tint(MC.tone(items[i].tone)),
                        borderRadius: BorderRadius.circular(MR.tile),
                      ),
                      child: Icon(_attIcon(items[i].action),
                          color: MC.tone(items[i].tone), size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(items[i].title,
                              style: MT.body.copyWith(
                                  fontWeight: FontWeight.w600, fontSize: 14)),
                          if (items[i].detail.isNotEmpty)
                            Text(items[i].detail,
                                style: MT.label.copyWith(fontSize: 12)),
                        ],
                      ),
                    ),
                    if (items[i].amount != null) ...[
                      const SizedBox(width: 8),
                      Text(MF.whole(items[i].amount!),
                          style: MT.body.copyWith(fontWeight: FontWeight.w600)),
                    ],
                    if (items[i].action != null)
                      const Icon(Icons.chevron_right_rounded,
                          size: 18, color: MC.muted),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────── salesmen ─────────────────────────

  List<_RowData> _rowsFor(ManagementDashboard d, int tab) {
    if (tab == 1) {
      final u = d.collections?.byUser ?? const <NameValue>[];
      final top = u.isEmpty ? 0.0 : u.first.value;
      return [
        for (final r in u)
          _RowData(r.name, r.value, top <= 0 ? 0 : r.value / top, null, null)
      ];
    }
    final src = tab == 2 ? (d.salesmen?.orders ?? const []) : (d.salesmen?.sales ?? const <SalesmanRow>[]);
    final maxPct = src.isEmpty
        ? 0.0
        : src.map((e) => e.pctOfTop).reduce((a, b) => a > b ? a : b);
    final scale = maxPct <= 1.0 ? 1.0 : 100.0; // accepts 0..1 or 0..100
    return [
      for (final r in src)
        _RowData(r.name, r.value, r.pctOfTop / scale, r.change,
            '${r.count} inv · ${r.share.toStringAsFixed(0)}%')
    ];
  }

  Widget _salesmenSection(ManagementDashboard d) {
    final tabs = <(int, String)>[
      (0, 'Sales'),
      if ((d.collections?.byUser ?? const []).isNotEmpty) (1, 'Collected'),
      if (d.salesmen?.orders != null) (2, 'Orders'),
    ];
    if (!tabs.any((t) => t.$1 == _salesTab)) _salesTab = 0;
    final rows = _rowsFor(d, _salesTab);
    final title = tabs.firstWhere((t) => t.$1 == _salesTab).$2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Salesmen',
          link: rows.length > 5 ? 'See all' : null,
          onLink: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => _AllRowsPage(title: 'Salesmen · $title', rows: rows)),
          ),
        ),
        _card(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(
            children: [
              Row(
                children: [
                  for (final t in tabs)
                    Padding(
                      padding: const EdgeInsets.only(right: 20),
                      child: InkWell(
                        onTap: () => setState(() => _salesTab = t.$1),
                        child: Column(
                          children: [
                            Text(t.$2,
                                style: MT.body.copyWith(
                                    color: _salesTab == t.$1 ? MC.text : MC.muted,
                                    fontWeight: _salesTab == t.$1
                                        ? FontWeight.w600
                                        : FontWeight.w400)),
                            const SizedBox(height: 6),
                            Container(
                              height: 2,
                              width: 30,
                              color: _salesTab == t.$1
                                  ? MC.indigo
                                  : Colors.transparent,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 1, color: MC.hairline),
              for (var i = 0; i < rows.length && i < 5; i++) ...[
                if (i > 0) const Divider(height: 1, color: MC.hairline),
                _PersonRow(data: rows[i], index: i),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────── receivables by age ─────────────────────────

  Widget _agingSection(AgingPart a) {
    final n = a.buckets.length;
    Color colorAt(int i) => MC.aging[
        n <= 1 ? 0 : (i * (MC.aging.length - 1) / (n - 1)).round()];

    Widget legend(int i) => Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: colorAt(i), shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
                child: Text(a.buckets[i].label,
                    style: MT.label.copyWith(fontSize: 12.5))),
            Text(MF.whole(a.buckets[i].value),
                style: MT.body.copyWith(fontSize: 13)),
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Receivable by age',
            link: 'All dues',
            onLink: _openReceivables),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Total owed', style: MT.label)),
                  Text(MF.whole(a.total), style: MT.figure),
                ],
              ),
              const SizedBox(height: 12),
              SegBar(
                values: [for (final b in a.buckets) b.value],
                colors: [for (var i = 0; i < n; i++) colorAt(i)],
                height: 6,
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < n; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(child: legend(i)),
                      const SizedBox(width: 18),
                      Expanded(child: i + 1 < n ? legend(i + 1) : const SizedBox()),
                    ],
                  ),
                ),
              if (a.credits != 0)
                Text('Customer credits ${MF.whole(a.credits)}',
                    style: MT.label.copyWith(fontSize: 12)),
              if (a.topOverdue.isNotEmpty) ...[
                const SizedBox(height: 6),
                const Divider(height: 1, color: MC.hairline),
                for (var i = 0; i < a.topOverdue.length && i < 5; i++) ...[
                  if (i > 0) const Divider(height: 1, color: MC.hairline),
                  InkWell(
                    onTap: () => _openCustomer(a.topOverdue[i].id, a.topOverdue[i].name),
                    child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.topOverdue[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MT.body.copyWith(
                                      fontWeight: FontWeight.w600, fontSize: 14)),
                              Text('${a.topOverdue[i].days} days overdue',
                                  style: MT.label.copyWith(fontSize: 12)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(MF.whole(a.topOverdue[i].value),
                            style: MT.body.copyWith(
                                color: MC.rose, fontWeight: FontWeight.w600)),
                        const Icon(Icons.chevron_right_rounded,
                            size: 18, color: MC.muted),
                      ],
                    ),
                  ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────── top customers ─────────────────────────

  Widget _customersSection(ManagementDashboard d) {
    final rows = d.customers!.rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Top customers'),
        _card(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              for (var i = 0; i < rows.length && i < 10; i++) ...[
                if (i > 0) const Divider(height: 1, color: MC.hairline),
                InkWell(
                  onTap: () => _openCustomer(rows[i].id, rows[i].name),
                  child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(rows[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MT.body.copyWith(
                                    fontWeight: FontWeight.w600, fontSize: 14)),
                            Text(
                                '${rows[i].share.toStringAsFixed(1)}% of sales · balance ${MF.whole(rows[i].balance)}',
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
                          Text(MF.whole(rows[i].value),
                              style: MT.body
                                  .copyWith(fontWeight: FontWeight.w600)),
                          if (rows[i].change != null)
                            _change(rows[i].change, ''),
                        ],
                      ),
                    ],
                  ),
                ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────── drawer / logout (unchanged) ─────────────────────────

  Widget _drawer() {
    final name = (AppState().name ?? '').trim();
    final email = (AppState().email ?? '').trim();
    final w = MediaQuery.of(context).size.width;
    return Drawer(
      width: w < 420 ? w * 0.82 : 340,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(MR.sheetTop))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
                20, MediaQuery.of(context).padding.top + 24, 20, 22),
            decoration: const BoxDecoration(
              color: MC.ink,
              borderRadius: BorderRadius.only(topRight: Radius.circular(MR.sheetTop)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFF7C73FF), MC.indigo]),
                  ),
                  child: Text(name.isEmpty ? '?' : MF.initials(name),
                      style: MT.title.copyWith(color: Colors.white, fontSize: 20)),
                ),
                const SizedBox(height: 14),
                Text(name.isEmpty ? 'Management' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MT.title.copyWith(color: Colors.white)),
                if (email.isNotEmpty)
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MT.onDark.copyWith(fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _drawerItem(Icons.receipt_long_outlined, 'Collections', () {
            Navigator.pop(context);
            _openCollections();
          }),
          _drawerItem(Icons.account_balance_wallet_outlined, 'Receivables', () {
            Navigator.pop(context);
            _openReceivables();
          }),
          _drawerItem(Icons.payments_outlined, 'Cheques (PDC)', () {
            Navigator.pop(context);
            Navigator.pushNamed(context, PdcScreen.routeName);
          }),
          _drawerItem(Icons.verified_user_outlined, 'Credit approvals', () {
            Navigator.pop(context);
            Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const CreditRequestsScreen()))
                .then((_) => _load(silent: true));
          }),
          _drawerItem(Icons.fact_check_outlined, 'Invoice approvals', () {
            Navigator.pop(context);
            Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ApprovalListScreen()))
                .then((_) => _load(silent: true));
          }),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Divider(color: MC.hairline),
          ),
          _drawerItem(Icons.ios_share_rounded, 'Share summary', () {
            Navigator.pop(context);
            _shareSummary();
          }),
          SwitchListTile(
            secondary: const Icon(Icons.visibility_off_outlined, color: MC.text),
            title: Text('Hide amounts', style: MT.body),
            value: MPrivacy.hidden.value,
            activeColor: MC.indigo,
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            onChanged: (_) => MPrivacy.toggle(),
          ),
          const Spacer(),
          _drawerItem(Icons.logout_rounded, 'Log out', () => conformation(context),
              color: MC.rose),
          Padding(
            padding: EdgeInsets.fromLTRB(
                20, 4, 20, 16 + MediaQuery.of(context).padding.bottom),
            child: Text('Version $_appVersion', style: MT.label),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem(IconData icon, String label, VoidCallback onTap,
      {Color color = MC.text}) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: MT.body.copyWith(color: color)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      onTap: onTap,
    );
  }

  Future<void> conformation(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to use the app.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: MC.rose),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await serverLogout();
    await SharedPref().clear();
    await TokenStore.clear();
    await AppAccess.setFromLogin(null);
    AppState().loginState = "";
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
        LoginScreen.routeName, (Route<dynamic> route) => false);
  }
}

// ───────────────────────── salesman rows + "See all" page ─────────────────────────

class _RowData {
  final String name;
  final double value;
  final double fraction; // bar width 0..1, against the first row
  final double? change; // % vs previous period
  final String? sub;
  const _RowData(this.name, this.value, this.fraction, this.change, this.sub);
}

class _PersonRow extends StatelessWidget {
  final _RowData data;
  final int index;
  const _PersonRow({required this.data, required this.index});

  @override
  Widget build(BuildContext context) {
    final ch = data.change;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          MgmtAvatar(name: data.name, index: index),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(data.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MT.body.copyWith(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                    ),
                    const SizedBox(width: 8),
                    Text(MF.whole(data.value),
                        style: MT.body.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                        child: MiniBar(fraction: data.fraction, color: MC.indigo)),
                    SizedBox(
                      width: 56,
                      child: Text(
                        ch == null ? '' : MF.pct(ch, digits: 0)!,
                        textAlign: TextAlign.right,
                        style: MT.label.copyWith(
                            fontSize: 11.5,
                            color: MF.pctColor(ch),
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AllRowsPage extends StatelessWidget {
  final String title;
  final List<_RowData> rows;
  const _AllRowsPage({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MC.mist,
      appBar: AppBar(
        backgroundColor: MC.ink,
        foregroundColor: Colors.white,
        title: Text(title, style: MT.title.copyWith(color: Colors.white)),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: MC.card,
              borderRadius: BorderRadius.circular(MR.card),
            ),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: MC.hairline),
                  _PersonRow(data: rows[i], index: i),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}