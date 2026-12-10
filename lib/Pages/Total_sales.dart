import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../Components/load_state.dart';
import '../Models/Total_salesModel.dart';
import '../Models/appstate.dart';
import '../Utilities/rest_ds.dart';
import '../confg/mgmt_theme.dart';
import 'Management/mgmt_widgets.dart';

/// A customer's sales: today, this week, this month, before this month and
/// the total (2026-12-10: redesigned in the management style; the amounts keep
/// their decimals, and the customer is read before loading - it used the
/// customer of the previous screen).
class TotalSales extends StatefulWidget {
  static const routeName = "/TotalSales";

  const TotalSales({super.key});

  @override
  State<TotalSales> createState() => _TotalSalesState();
}

class _TotalSalesState extends State<TotalSales> {
  int? _customerId;
  String? _customerName;
  SalesReport? _data;
  String? _error;
  bool _loading = true;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      final v = args['id'];
      _customerId = v is int ? v : int.tryParse('${v ?? ''}');
      _customerName = args['name']?.toString();
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await http.get(Uri.parse(
          '${RestDatasource().BASE_URL}/api/get_customer_sales_report?customer_id=$_customerId'));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final d = SalesReport.fromJson(jsonDecode(res.body)['data']);
      if (!mounted) return;
      setState(() => _data = d);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = LoadState.reason(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _dec => AppState().noOfDecimals ?? 2;
  String get _cur => AppState().currencyCode;

  @override
  Widget build(BuildContext context) {
    final pad = MD.sidePad(context);
    final d = _data;
    final (whole, frac) = MF.split(d?.totalSale ?? 0, decimals: _dec);
    return Scaffold(
      backgroundColor: MC.mist,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            MgmtTopBar(
              title: 'Total sales',
              subtitle: _customerName,
              sidePad: pad,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('All sales to this customer', style: MT.onDark),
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
                          Text('$_cur ', style: MT.bigCurrency),
                          Text(whole, style: MT.big),
                          if (frac.isNotEmpty) Text(frac, style: MT.bigDecimals),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 18, pad, 24),
              child: _loading && d == null
                  ? const MgmtListSkeleton(rows: 4)
                  : _error != null && d == null
                      ? MgmtMessage(
                          icon: Icons.cloud_off_rounded,
                          text: _error!,
                          error: true,
                          action: 'Try again',
                          onAction: _load)
                      : _breakdown(d!),
            ),
          ],
        ),
      ),
    );
  }

  Widget _breakdown(SalesReport d) {
    final parts = <(String, String, double, IconData, Color)>[
      ('Today', 'Sales made today', d.todaySale, Icons.today_rounded, MC.teal),
      ('This week', 'Since Monday', d.weekSale, Icons.date_range_rounded, MC.indigo),
      ('This month', 'Since the 1st', d.monthSale, Icons.calendar_month_rounded, const Color(0xFFB26A00)),
      ('Before this month', 'Everything earlier', d.beforeThisMonthSale, Icons.history_rounded, MC.muted),
    ];
    final top = parts.map((p) => p.$3).fold<double>(0, (a, b) => b > a ? b : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          decoration: MD.card(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Share of the total', style: MT.label),
              const SizedBox(height: 10),
              SegBar(
                values: [d.monthSale, d.beforeThisMonthSale],
                colors: const [Color(0xFFB26A00), MC.lavender],
              ),
              const SizedBox(height: 8),
              Text(
                  d.totalSale <= 0
                      ? 'No sales yet'
                      : '${(d.monthSale / d.totalSale * 100).toStringAsFixed(0)}% of all sales were made this month',
                  style: MT.label.copyWith(fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final p in parts)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            decoration: MD.card(radius: 16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: MC.tint(p.$5), borderRadius: BorderRadius.circular(MR.tile)),
                  child: Icon(p.$4, color: p.$5, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text(p.$1,
                                  style: MT.body.copyWith(fontWeight: FontWeight.w600))),
                          Text(MF.money(p.$3, decimals: _dec),
                              style: MT.body.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      MiniBar(fraction: top <= 0 ? 0 : p.$3 / top, color: p.$5, height: 5),
                      const SizedBox(height: 4),
                      Text(p.$2, style: MT.label.copyWith(fontSize: 11.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
