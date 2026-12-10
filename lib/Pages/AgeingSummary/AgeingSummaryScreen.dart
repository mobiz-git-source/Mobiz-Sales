import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:open_file/open_file.dart';
import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';

import '../../Models/appstate.dart';
import '../../Components/load_state.dart';
import '../../Utilities/date_helper.dart';
import '../../Utilities/rest_ds.dart';
import '../../confg/mgmt_theme.dart';
import '../Management/mgmt_widgets.dart';

class AgeingSummaryScreen extends StatefulWidget {
  static const routeName = "/AgeingSummaryScreen";

  const AgeingSummaryScreen({super.key});

  @override
  State<AgeingSummaryScreen> createState() => _AgeingSummaryScreenState();
}

class _AgeingSummaryScreenState extends State<AgeingSummaryScreen> {
  List<dynamic> customers = [];
  Map<String, dynamic>? apiData;
  Map<String, dynamic>? filteredData;
  double totalOutstanding = 0.0;
  bool isLoading = true;
  String errorMessage = '';
TextEditingController customerSearchController = TextEditingController();
  DateTime asOnDate = DateTime.now();
  String reportType = 'All';

  @override
  void initState() {
    super.initState();
    _fetchAgeingData();
  }

  Future<void> _fetchAgeingData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await http.get(
        Uri.parse('${RestDatasource().BASE_URL}/api/aging-report?store_id=${AppState().storeId}&user_id=${AppState().userId}'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == true) {
          setState(() {
            apiData = data;
            filteredData = json.decode(json.encode(data)); // Deep copy
            customers = filteredData?['data'] ?? [];
            totalOutstanding = _parseAmount(filteredData?['grand_totals']?['balance'] ?? 0);
          });
        } else {
          throw Exception(data['message'] ?? 'Failed to load ageing data');
        }
      } else {
        throw Exception('Failed to load data. Status code: ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = LoadState.reason(e);
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void applyFilters() {
  if (apiData == null) return;

  final searchText = customerSearchController.text.toLowerCase();

  final dataCopy = json.decode(json.encode(apiData));

  dataCopy['data'] = (dataCopy['data'] as List).where((customer) {
    return customer['name']
            ?.toString()
            .toLowerCase()
            .contains(searchText) ??
        false;
  }).toList();

  setState(() {
    filteredData = dataCopy;
    customers = filteredData?['data'] ?? [];
    totalOutstanding =
        _parseAmount(filteredData?['grand_totals']?['balance'] ?? 0);
  });
}
  double _parseAmount(dynamic value) {
    if (value == null) return 0.0;
    if (value is String) return double.tryParse(value) ?? 0.0;
    if (value is int) return value.toDouble();
    if (value is double) return value;
    return 0.0;
  }
 String _formatDate(String dateString) {
    return DateHelper.displayDate(dateString);
  }

  String _formatAmount(dynamic amount) {
    if (amount is num) {
      return amount.toStringAsFixed(AppState().noOfDecimals ?? 2);
    }
    return amount?.toString() ?? '0.00';
  }

 String _formatDisplayDate(String? apiDate) {
    if (apiDate == null) return 'N/A';
    return DateHelper.displayDate(apiDate);
  }

  Future<void> _generateAndSharePdf() async {
    if (filteredData == null) return;

    final pdf = pw.Document();
    List<pw.TableRow> _buildPdfDataRows() {
      List<pw.TableRow> rows = [];

      if (filteredData == null || filteredData!['data'] == null) return rows;

      for (var customer in filteredData!['data']) {
        rows.add(pw.TableRow(
          children: [
            pw.Padding(
              child: pw.Text(customer['name'] ?? '',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              padding: pw.EdgeInsets.all(4),
            ),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
            pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
          ],
          decoration: pw.BoxDecoration(color: PdfColors.grey100),
        ));

        // Invoice rows
        if (customer['invoices'] != null) {
          for (var invoice in customer['invoices']) {
            rows.add(pw.TableRow(
              children: [
                pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
                pw.Padding(
                  child: pw.Text(invoice['invoice_no'] ?? ''),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(_formatDate(invoice['invoice_date'] ?? '')),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(invoice['days']?.toString() ?? ''),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(invoice['bucket'] == '0_30'
                      ? _formatAmount(invoice['unpaid'])
                      : ''),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(invoice['bucket'] == '31_60'
                      ? _formatAmount(invoice['unpaid'])
                      : ''),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(invoice['bucket'] == '61_90'
                      ? _formatAmount(invoice['unpaid'])
                      : ''),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(invoice['bucket'] == '91_120'
                      ? _formatAmount(invoice['unpaid'])
                      : ''),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(invoice['bucket'] == '120_plus'
                      ? _formatAmount(invoice['unpaid'])
                      : ''),
                  padding: pw.EdgeInsets.all(4),
                ),
                pw.Padding(
                  child: pw.Text(_formatAmount(invoice['unpaid'])),
                  padding: pw.EdgeInsets.all(4),
                ),
              ],
            ));
          }
        }

        // Customer total row
        if (customer['total'] != null) {
          rows.add(pw.TableRow(
            children: [
              pw.Padding(
                child: pw.Text('Total for ${customer['name']}',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
              pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
              pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
              pw.Padding(
                child: pw.Text(_formatAmount(customer['total']['0_30'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(_formatAmount(customer['total']['31_60'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(_formatAmount(customer['total']['61_90'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(_formatAmount(customer['total']['91_120'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(_formatAmount(customer['total']['120_plus'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(_formatAmount(customer['total']['balance']),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
            ],
            decoration: pw.BoxDecoration(color: PdfColors.grey200),
          ));
        }

        // Divider
        rows.add(pw.TableRow(
          children: List.generate(10,
                  (index) => pw.Container(height: 1, color: PdfColors.grey400)),
        ));
      }

      return rows;
    }

    pw.Widget _buildPdfGrandTotals() {
      return pw.Table(
        border: pw.TableBorder.all(),
        columnWidths: {
          0: pw.FlexColumnWidth(3),
          1: pw.FlexColumnWidth(1.5),
          2: pw.FlexColumnWidth(1.5),
          3: pw.FlexColumnWidth(1),
          4: pw.FlexColumnWidth(1.5),
          5: pw.FlexColumnWidth(1.5),
          6: pw.FlexColumnWidth(1.5),
          7: pw.FlexColumnWidth(1.5),
          8: pw.FlexColumnWidth(1.5),
          9: pw.FlexColumnWidth(2),
        },
        children: [
          pw.TableRow(
            children: [
              pw.Padding(
                child: pw.Text('Grand Total',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
              pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
              pw.Padding(child: pw.Text(''), padding: pw.EdgeInsets.all(4)),
              pw.Padding(
                child: pw.Text(
                    _formatAmount(filteredData!['grand_totals']['0_30'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(
                    _formatAmount(filteredData!['grand_totals']['31_60'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(
                    _formatAmount(filteredData!['grand_totals']['61_90'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(
                    _formatAmount(filteredData!['grand_totals']['91_120'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(
                    _formatAmount(filteredData!['grand_totals']['120_plus'])),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text(
                    _formatAmount(filteredData!['grand_totals']['balance']),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
            ],
            decoration: pw.BoxDecoration(color: PdfColors.grey300),
          ),
        ],
      );
    }

    pw.Widget _buildPdfTable() {
      return pw.Table(
        border: pw.TableBorder.all(),
        columnWidths: {
          0: pw.FlexColumnWidth(3),
          1: pw.FlexColumnWidth(1.5),
          2: pw.FlexColumnWidth(1.6),
          3: pw.FlexColumnWidth(1),
          4: pw.FlexColumnWidth(1.5),
          5: pw.FlexColumnWidth(1.5),
          6: pw.FlexColumnWidth(1.5),
          7: pw.FlexColumnWidth(1.5),
          8: pw.FlexColumnWidth(1.5),
          9: pw.FlexColumnWidth(2),
        },
        children: [
          // Table Header
          pw.TableRow(
            children: [
              pw.Padding(
                child: pw.Text('Customer Name',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('Invoice No',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('Invoice Date',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('Days',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('0-30',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('31-60',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('61-90',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('91-120',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('120+',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
              pw.Padding(
                child: pw.Text('Balance',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                padding: pw.EdgeInsets.all(4),
              ),
            ],
            decoration: pw.BoxDecoration(color: PdfColors.grey300),
          ),
          ..._buildPdfDataRows(),
        ],
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Ageing Summary Report',
                    style: pw.TextStyle(
                        fontSize: 18, fontWeight: pw.FontWeight.bold)),
               pw.Text(
                    'As on: ${DateHelper.displayFromDateTime(asOnDate)}'),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            children: [
              pw.Text('Report Type: $reportType'),
              // pw.SizedBox(width: 20),
              // if (customerSearchController.text.isNotEmpty)
              //   pw.Text('Search: ${customerSearchController.text}'),
            ],
          ),
          pw.SizedBox(height: 20),
          _buildPdfTable(),
          if (filteredData!['grand_totals'] != null) ...[
            pw.SizedBox(height: 20),
            pw.Text('Grand Totals',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            _buildPdfGrandTotals(),
          ],
        ],
      ),
    );
    final output = await getTemporaryDirectory();
    final file = File("${output.path}/Ageing Summary.pdf");
    await file.writeAsBytes(await pdf.save());
    await OpenFile.open(file.path);
  }

  // 2026-12-10: redesigned in the management style (dark top with the total,
  // a bar per age bucket you can tap to filter, customer cards that open to
  // their invoices). The data, search and PDF are unchanged.
  static const _buckets = [
    ('0_30', '0-30 days'),
    ('31_60', '31-60 days'),
    ('61_90', '61-90 days'),
    ('91_120', '91-120 days'),
    ('120_plus', 'Over 120 days'),
  ];
  String? _bucket; // null = all customers

  int get _dec => AppState().noOfDecimals ?? 2;

  List<dynamic> get _shown => _bucket == null
      ? customers
      : customers
          .where((c) => _parseAmount(c['total']?[_bucket]) > 0)
          .toList();

  @override
  Widget build(BuildContext context) {
    final pad = MD.sidePad(context);
    final (whole, frac) = MF.split(totalOutstanding, decimals: _dec);
    final shown = _shown;
    return Scaffold(
      backgroundColor: MC.mist,
      body: RefreshIndicator(
        onRefresh: _fetchAgeingData,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            MgmtTopBar(
              title: 'Ageing report',
              subtitle: 'As on ${DateHelper.displayFromDateTime(asOnDate)}',
              sidePad: pad,
              actions: [
                if (filteredData != null)
                  MgmtBarButton(
                      icon: Icons.picture_as_pdf_outlined,
                      tooltip: 'Open as PDF',
                      onTap: _generateAndSharePdf),
              ],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total outstanding', style: MT.onDark),
                  const SizedBox(height: 2),
                  Opacity(
                    opacity: isLoading && apiData == null ? 0.35 : 1,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('${AppState().currencyCode} ', style: MT.bigCurrency),
                          Text(whole, style: MT.big),
                          if (frac.isNotEmpty) Text(frac, style: MT.bigDecimals),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: customerSearchController,
                            onChanged: (_) => applyFilters(),
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            cursorColor: Colors.white,
                            decoration: const InputDecoration(
                              hintText: 'Search customer',
                              hintStyle: TextStyle(color: Colors.white54),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                          ),
                        ),
                        if (customerSearchController.text.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              customerSearchController.clear();
                              applyFilters();
                            },
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white70, size: 18),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 18, pad, 24),
              child: isLoading && apiData == null
                  ? const MgmtListSkeleton(rows: 6)
                  : errorMessage.isNotEmpty && apiData == null
                      ? MgmtMessage(
                          icon: Icons.cloud_off_rounded,
                          text: errorMessage,
                          error: true,
                          action: 'Try again',
                          onAction: _fetchAgeingData)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _bucketCard(),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                      _bucket == null
                                          ? 'Customers'
                                          : 'Customers with ${_label(_bucket!).toLowerCase()}',
                                      style: MT.title.copyWith(fontSize: 15)),
                                ),
                                Text('${shown.length}', style: MT.label),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (shown.isEmpty)
                              MgmtMessage(
                                  icon: Icons.people_outline_rounded,
                                  text: customerSearchController.text.isNotEmpty
                                      ? 'No customer matches "${customerSearchController.text}"'
                                      : 'Nothing outstanding')
                            else
                              for (var i = 0; i < shown.length; i++)
                                _customerCard(shown[i], i),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }

  String _label(String key) =>
      _buckets.firstWhere((b) => b.$1 == key, orElse: () => (key, key)).$2;

  Widget _bucketCard() {
    final g = filteredData?['grand_totals'] as Map? ?? {};
    final vals = [for (final b in _buckets) _parseAmount(g[b.$1])];
    final total = vals.fold<double>(0, (a, b) => a + b);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: MD.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('How old the balance is', style: MT.label)),
              if (_bucket != null)
                GestureDetector(
                  onTap: () => setState(() => _bucket = null),
                  child: Text('Show all', style: MT.link),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SegBar(values: vals, colors: MC.aging, height: 8),
          const SizedBox(height: 8),
          for (var i = 0; i < _buckets.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() =>
                  _bucket = _bucket == _buckets[i].$1 ? null : _buckets[i].$1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: _bucket == _buckets[i].$1
                      ? MC.tint(MC.aging[i])
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          color: MC.aging[i], borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_buckets[i].$2, style: MT.body)),
                    Text(
                        total <= 0
                            ? ''
                            : '${(vals[i] / total * 100).toStringAsFixed(0)}%  ',
                        style: MT.label),
                    Text(MF.money(vals[i], decimals: _dec),
                        style: MT.body.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _customerCard(dynamic c, int index) {
    final t = c['total'] as Map? ?? {};
    final vals = [for (final b in _buckets) _parseAmount(t[b.$1])];
    final balance = _parseAmount(t['balance']);
    final invoices = c['invoices'] as List<dynamic>? ?? [];
    final oldest = invoices.fold<int>(0, (a, inv) {
      final d = int.tryParse('${inv['days'] ?? ''}') ?? 0;
      return d > a ? d : a;
    });
    final name = (c['name'] ?? 'Unknown customer').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: MD.card(radius: 16),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          leading: MgmtAvatar(name: name, index: index),
          title: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MT.body.copyWith(fontWeight: FontWeight.w600)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegBar(values: vals, colors: MC.aging, height: 5),
                const SizedBox(height: 6),
                Text(
                    '${invoices.length} invoice${invoices.length == 1 ? '' : 's'}'
                    '${oldest > 0 ? ' · oldest $oldest days' : ''}',
                    style: MT.label.copyWith(fontSize: 11.5)),
              ],
            ),
          ),
          trailing: Text(MF.money(balance, decimals: _dec),
              style: MT.body.copyWith(
                  fontWeight: FontWeight.w700,
                  color: balance < 0 ? MC.rose : MC.text)),
          children: [
            const Divider(height: 1, color: MC.hairline),
            for (final inv in invoices) _invoiceRow(inv),
          ],
        ),
      ),
    );
  }

  Widget _invoiceRow(dynamic inv) {
    final days = int.tryParse('${inv['days'] ?? ''}') ?? 0;
    final i = _buckets.indexWhere((b) => b.$1 == inv['bucket']);
    final col = i < 0 ? MC.muted : MC.aging[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${inv['invoice_no'] ?? '-'}',
                    style: MT.body.copyWith(fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(_formatDisplayDate(inv['invoice_date']?.toString()),
                    style: MT.label.copyWith(fontSize: 11.5)),
              ],
            ),
          ),
          MgmtTag('$days days', col),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(_formatAmount(_parseAmount(inv['unpaid'] ?? inv['amount'])),
                  style: MT.body.copyWith(fontWeight: FontWeight.w700, fontSize: 13.5)),
              Text('of ${_formatAmount(_parseAmount(inv['amount']))}',
                  style: MT.label.copyWith(fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}
