import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:mobizapp/Components/load_state.dart';
import 'package:mobizapp/Utilities/rest_ds.dart';
import 'package:mobizapp/confg/brand.dart';

/// (2026-12-12) Material request in the app: production staff request raw
/// materials from the store for open production orders, as on the ERP's
/// Material request > Production orders page (same server logic, the app's login).
///
///   MaterialRequestScreen  open production orders with their material status; tick
///                          orders, then "Request materials"
///   MaterialRequestForm    from store, work center, shift, the orders' pending
///                          materials with the store's stock; Save draft / Submit
///   MyMaterialRequests     the user's own requests: Draft / Requested / Partly issued / Issued

// ─────────────────────────────────────────────────────────────────── server calls

class MrError implements Exception {
  final String message;
  const MrError(this.message);
  @override
  String toString() => message;
}

class MrApi {
  MrApi._();

  static Uri _u(String path, [Map<String, String>? q]) =>
      Uri.parse('${RestDatasource().BASE_URL}/api/material-request/$path')
          .replace(queryParameters: (q == null || q.isEmpty) ? null : q);

  static Map<String, dynamic> _body(http.Response r) {
    Map<String, dynamic> b = {};
    try {
      final d = jsonDecode(r.body);
      if (d is Map<String, dynamic>) b = d;
    } catch (_) {}
    final ok = r.statusCode < 400 && b['success'] != false;
    if (!ok) {
      final m = b['messages'] ?? b['error'] ?? b['message'];
      final text = m is List ? m.join('\n') : (m?.toString() ?? '');
      throw MrError(text.isNotEmpty
          ? text
          : r.statusCode == 401
              ? 'Your login has expired. Please log in again.'
              : 'The server answered ${r.statusCode}. Please try again.');
    }
    return b;
  }

  static Future<Map<String, dynamic>> get(String path, [Map<String, String>? q]) async =>
      _body(await http.get(_u(path, q), headers: const {'Accept': 'application/json'}));

  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> data) async {
    // one key per save: a repeated send of the same save gets the first answer
    final key = 'mr-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
    return _body(await http.post(_u(path),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Idempotency-Key': key,
        },
        body: jsonEncode(data)));
  }
}

String _num(num v, {int max = 3}) {
  final f = NumberFormat.decimalPattern('en')..maximumFractionDigits = max;
  return f.format(v);
}

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int? _i(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

// ─────────────────────────────────────────────────────────────────── shared look

class _Status {
  final String label;
  final Color fg, bg;
  const _Status(this.label, this.fg, this.bg);
}

const _orderStatus = {
  'none': _Status('To request', Color(0xFFB25E09), Color(0xFFFFF1DC)),
  'partly': _Status('Partly', Color(0xFF4F46E5), Color(0xFFECEBFD)),
  'requested': _Status('Requested', Color(0xFF1E1B4B), Color(0xFFE9E8F3)),
  'issued': _Status('Issued', Color(0xFF0E7C6B), Color(0xFFE3F6F2)),
  'nobom': _Status('No BOM', Color(0xFF77768C), Color(0xFFF1F1F5)),
};

const _requestStatus = {
  'draft': _Status('Draft', Color(0xFF77768C), Color(0xFFF1F1F5)),
  'requested': _Status('Requested', Color(0xFF4F46E5), Color(0xFFECEBFD)),
  'partly': _Status('Partly issued', Color(0xFFB25E09), Color(0xFFFFF1DC)),
  'issued': _Status('Issued', Color(0xFF0E7C6B), Color(0xFFE3F6F2)),
  'rejected': _Status('Rejected', Color(0xFFD9363E), Color(0xFFFDECEC)),
};

Widget _pill(_Status s) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(20)),
      child: Text(s.label,
          style: TextStyle(color: s.fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );

PreferredSizeWidget _bar(String title, {String? sub, List<Widget>? actions}) => AppBar(
      backgroundColor: Brand.ink,
      foregroundColor: Colors.white,
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          if (sub != null && sub.isNotEmpty)
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Brand.subOnDark)),
        ],
      ),
      actions: actions,
    );

/// count chips over the lists ("6 To request")
class _CountChip extends StatelessWidget {
  final String label;
  final int? count;
  final bool on;
  final VoidCallback onTap;
  const _CountChip(this.label, this.count, this.on, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: on ? Brand.ink : Brand.soft,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: on ? Brand.ink : Brand.line),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (count != null) ...[
                Text('$count',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: on ? Colors.white : Brand.ink)),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: on ? Colors.white : Brand.text)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────── production orders

class MaterialRequestScreen extends StatefulWidget {
  static const routeName = 'MaterialRequest';
  const MaterialRequestScreen({super.key});

  @override
  State<MaterialRequestScreen> createState() => _MaterialRequestScreenState();
}

class _MaterialRequestScreenState extends State<MaterialRequestScreen> {
  String _show = 'todo';
  final _search = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _orders = [];
  Map<String, dynamic> _kpi = {};
  final Map<int, Map<String, dynamic>> _ticked = {};
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await MrApi.get('orders', {
        'show': _show,
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
      });
      if (!mounted || gen != _gen) return;
      setState(() {
        _orders = ((b['orders'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _kpi = Map<String, dynamic>.from((b['kpi'] as Map?) ?? {});
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _error = e is MrError ? e.message : LoadState.reason(e);
        _loading = false;
      });
    }
  }

  void _setShow(String s) {
    if (s == _show) return;
    setState(() => _show = s);
    _load();
  }

  bool _canTick(Map<String, dynamic> o) =>
      o['status'] == 'none' || o['status'] == 'partly';

  void _toggle(Map<String, dynamic> o) {
    final id = _i(o['id']);
    if (id == null || !_canTick(o)) return;
    final loc = o['production_store'];
    setState(() {
      if (_ticked.containsKey(id)) {
        _ticked.remove(id);
        return;
      }
      // one request goes to one production location
      if (_ticked.isNotEmpty && _ticked.values.first['production_store'] != loc) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'These orders are for different production locations: request them separately.')));
        return;
      }
      _ticked[id] = o;
    });
  }

  Future<void> _request() async {
    final orders = _ticked.values.toList();
    final saved = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => MaterialRequestForm(orders: orders)));
    if (saved == true && mounted) {
      setState(_ticked.clear);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = (String key) => _i(_kpi[key]);
    final todo = (k('none') ?? 0) + (k('partly') ?? 0);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _bar('Material request', sub: 'Open production orders', actions: [
        TextButton.icon(
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const MyMaterialRequests())),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          icon: const Icon(Icons.receipt_long_rounded, size: 20),
          label: const Text('My requests'),
        ),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Search order no. or product',
              prefixIcon: const Icon(Icons.search_rounded, color: Brand.ink),
              isDense: true,
              filled: true,
              fillColor: Brand.soft,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        SizedBox(
          height: 50,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 6),
            children: [
              _CountChip('To request', _kpi.isEmpty ? null : todo, _show == 'todo', () => _setShow('todo')),
              _CountChip('Partly', k('partly'), _show == 'partly', () => _setShow('partly')),
              _CountChip('Requested', k('requested'), _show == 'requested', () => _setShow('requested')),
              _CountChip('Issued', k('issued'), _show == 'issued', () => _setShow('issued')),
              _CountChip('All', k('open'), _show == 'all', () => _setShow('all')),
            ],
          ),
        ),
        Expanded(
          child: _loading && _orders.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : (_error != null || _orders.isEmpty)
                  ? LoadState(
                      error: _error,
                      emptyText: _show == 'todo'
                          ? 'No production order is waiting for material.'
                          : 'No production orders here.',
                      onRetry: _load)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
                        itemCount: _orders.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _orderCard(_orders[i]),
                      ),
                    ),
        ),
      ]),
      bottomNavigationBar: _ticked.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _request,
                    icon: const Icon(Icons.assignment_rounded),
                    label: Text(_ticked.length == 1
                        ? 'Request materials for 1 order'
                        : 'Request materials for ${_ticked.length} orders'),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final id = _i(o['id']);
    final on = id != null && _ticked.containsKey(id);
    final can = _canTick(o);
    final st = _orderStatus[o['status']] ?? _orderStatus['nobom']!;
    final qty = '${_num(_d(o['quantity']))} ${o['unit'] ?? ''}'.trim();
    final pct = _i(o['requested_pct']) ?? 0;
    return Material(
      color: on ? const Color(0xFFF7F7FD) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: can ? () => _toggle(o) : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? Brand.ink : Brand.line, width: on ? 1.4 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 10),
              child: Icon(
                on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: can ? (on ? Brand.ink : const Color(0xFFB9B8CC)) : const Color(0xFFE2E2EA),
                size: 22,
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text('${o['no'] ?? ''}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: Brand.ink, fontSize: 14.5)),
                  ),
                  _pill(st),
                ]),
                const SizedBox(height: 3),
                Text('${o['product'] ?? ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Brand.text, fontSize: 14, height: 1.25)),
                const SizedBox(height: 4),
                Text(
                    [qty, o['location'], o['date']]
                        .where((x) => x != null && '$x'.isNotEmpty)
                        .join('  ·  '),
                    style: const TextStyle(color: Brand.muted, fontSize: 12.5)),
                if (o['status'] == 'partly') ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct / 100,
                      minHeight: 5,
                      backgroundColor: Brand.soft,
                      color: Brand.accent,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text('$pct% requested  ·  ${o['pending_materials'] ?? 0} materials still to request',
                      style: const TextStyle(color: Brand.muted, fontSize: 11.5)),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────── the request form

class _Line {
  final int productId;
  final String product;
  final String code;
  final int unitId;
  final String unit;
  final double unitF;
  final double pending; // in the line's unit
  final double? stock; // in the line's unit; null = not known
  final TextEditingController qty;
  _Line(this.productId, this.product, this.code, this.unitId, this.unit, this.unitF, this.pending,
      this.stock)
      : qty = TextEditingController(text: pending > 0 ? _plain(pending) : '');

  double get value => double.tryParse(qty.text.replaceAll(',', '').trim()) ?? 0;
  bool get short => stock != null && value > stock! + 0.0005;

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : double.parse(v.toStringAsFixed(3)).toString();
}

class MaterialRequestForm extends StatefulWidget {
  final List<Map<String, dynamic>> orders;
  const MaterialRequestForm({super.key, required this.orders});

  @override
  State<MaterialRequestForm> createState() => _MaterialRequestFormState();
}

class _MaterialRequestFormState extends State<MaterialRequestForm> {
  bool _loading = true;
  bool _saving = false;
  String? _error;

  List<Map<String, dynamic>> _from = [], _to = [], _work = [], _shifts = [];
  int? _fromId, _toId, _workId, _shiftId;
  String _date = DateFormat('yyyy-MM-dd').format(DateTime.now());
  List<_Line> _lines = [];
  bool _linesLoading = false;
  final _note = TextEditingController();

  List<int> get _orderIds =>
      widget.orders.map((o) => _i(o['id'])).whereType<int>().toList();

  @override
  void initState() {
    super.initState();
    _loadForm();
  }

  @override
  void dispose() {
    for (final l in _lines) {
      l.qty.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _list(dynamic v) =>
      ((v as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  Future<void> _loadForm() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await MrApi.get('form');
      _from = _list(b['from_warehouses']);
      _to = _list(b['to_warehouses']);
      _work = _list(b['workcenters']);
      _shifts = _list(b['shifts']);
      if (b['today'] is String) _date = b['today'];
      final loc = _i(widget.orders.first['production_store']);
      _toId = loc ?? (_to.length == 1 ? _i(_to.first['id']) : null);
      if (_from.length == 1) _fromId = _i(_from.first['id']);
      if (_work.length == 1) _workId = _i(_work.first['id']);
      final sh = _shiftsFor();
      if (sh.length == 1) _shiftId = _i(sh.first['id']);
      if (!mounted) return;
      setState(() => _loading = false);
      await _loadLines();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is MrError ? e.message : LoadState.reason(e);
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _shiftsFor() => _shifts
      .where((s) => _toId == null || s['production_store'] == null || _i(s['production_store']) == _toId)
      .toList();

  Future<void> _loadLines() async {
    setState(() => _linesLoading = true);
    try {
      final b = await MrApi.get('order-materials', {
        'orders': _orderIds.join(','),
        if (_fromId != null) 'from_warehouse_id': '$_fromId',
      });
      final old = {for (final l in _lines) l.productId: l.qty.text};
      for (final l in _lines) {
        l.qty.dispose();
      }
      _lines = _list(b['lines']).map((l) {
        final f = _d(l['unit_f']) == 0 ? 1.0 : _d(l['unit_f']);
        final stock = l['stock_base'] == null ? null : _d(l['stock_base']) / f;
        final line = _Line(_i(l['product_id']) ?? 0, '${l['product'] ?? ''}', '${l['code'] ?? ''}',
            _i(l['unit_id']) ?? 0, '${l['unit'] ?? ''}', f, _d(l['pending_base']) / f, stock);
        if (old.containsKey(line.productId)) line.qty.text = old[line.productId]!;
        return line;
      }).toList();
      if (!mounted) return;
      setState(() => _linesLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _linesLoading = false;
        _error = e is MrError ? e.message : LoadState.reason(e);
      });
    }
  }

  Future<void> _save(bool draft) async {
    String? miss;
    if (_fromId == null) {
      miss = 'Choose the store to take the material from.';
    } else if (_toId == null) {
      miss = 'Choose the production location.';
    } else if (_workId == null) {
      miss = 'Choose the work center.';
    } else if (_shiftId == null) {
      miss = 'Choose the shift.';
    } else if (!_lines.any((l) => l.value > 0)) {
      miss = 'Enter a quantity for at least one material.';
    }
    if (miss != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(miss)));
      return;
    }
    final lines = _lines.where((l) => l.value > 0).toList();
    setState(() => _saving = true);
    try {
      final b = await MrApi.post('store', {
        'request_date': _date,
        'production_order_ids': _orderIds,
        'from_warehouse_id': _fromId,
        'to_warehouse_id': _toId,
        'workcenter_id': _workId,
        'shift_id': _shiftId,
        'narration': _note.text.trim(),
        'action': draft ? 'draft' : 'submit',
        'product_id': lines.map((l) => l.productId).toList(),
        'unit': lines.map((l) => l.unitId).toList(),
        'requested_quantity': lines.map((l) => l.value).toList(),
      });
      if (!mounted) return;
      final m = b['messages'];
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(m is List && m.isNotEmpty
              ? '${m.first}'
              : (draft ? 'Saved as draft.' : 'Request submitted.'))));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      // a save that could not reach the server is shown by the "Not saved" bar
      if (e is MrError) {
        showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Not saved'),
            content: Text(e.message),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))
            ],
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nos = widget.orders.map((o) => '${o['no'] ?? ''}').join(', ');
    final loc = '${widget.orders.first['location'] ?? ''}';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _bar('Request materials', sub: [nos, loc].where((x) => x.isNotEmpty).join('  ·  ')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : (_error != null && _lines.isEmpty)
              ? LoadState(error: _error, emptyText: '', onRetry: _loadForm)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 120),
                  children: [
                    _pick('From store', Icons.warehouse_rounded, _from, _fromId, (v) {
                      setState(() => _fromId = v);
                      _loadLines(); // the store's stock
                    }),
                    if (_toId == null || _to.length > 1 && widget.orders.first['production_store'] == null)
                      _pick('Production location', Icons.factory_rounded, _to, _toId, (v) {
                        setState(() {
                          _toId = v;
                          _shiftId = null;
                        });
                      }),
                    Row(children: [
                      Expanded(
                          child: _pick('Work center', Icons.precision_manufacturing_rounded, _work,
                              _workId, (v) => setState(() => _workId = v))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _pick('Shift', Icons.schedule_rounded, _shiftsFor(), _shiftId,
                              (v) => setState(() => _shiftId = v))),
                    ]),
                    _dateField(),
                    const SizedBox(height: 10),
                    Row(children: [
                      const Text('Materials',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700, color: Brand.ink)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            'pending for the ${widget.orders.length == 1 ? 'order' : '${widget.orders.length} orders'}',
                            style: const TextStyle(color: Brand.muted, fontSize: 12.5)),
                      ),
                      if (_linesLoading)
                        const SizedBox(
                            width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    ]),
                    const SizedBox(height: 4),
                    const Text('Needed · in store · request',
                        style: TextStyle(color: Brand.muted, fontSize: 11.5)),
                    const SizedBox(height: 8),
                    if (_lines.isEmpty && !_linesLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                            child: Text('Nothing is pending on these orders.',
                                style: TextStyle(color: Brand.muted))),
                      ),
                    for (final l in _lines) _lineCard(l),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _note,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Note (optional)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
      bottomNavigationBar: _loading || (_error != null && _lines.isEmpty)
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                child: Row(children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: _saving ? null : () => _save(true),
                        child: const Text('Save draft',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _saving ? null : () => _save(false),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                            : const Text('Submit request',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }

  Widget _pick(String label, IconData icon, List<Map<String, dynamic>> items, int? value,
      ValueChanged<int?> onChanged) {
    final has = items.any((e) => _i(e['id']) == value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<int>(
        value: has ? value : null,
        isExpanded: true,
        items: [
          for (final e in items.where((e) => _i(e['id']) != null))
            DropdownMenuItem<int>(
                value: _i(e['id'])!,
                child: Text('${e['name'] ?? ''}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: _saving ? null : onChanged,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Brand.ink, size: 20),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _dateField() {
    final shown = DateFormat('dd MMM yyyy').format(DateTime.tryParse(_date) ?? DateTime.now());
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _saving
          ? null
          : () async {
              final now = DateTime.now();
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.tryParse(_date) ?? now,
                firstDate: now.subtract(const Duration(days: 30)),
                lastDate: now.add(const Duration(days: 30)),
              );
              if (d != null) setState(() => _date = DateFormat('yyyy-MM-dd').format(d));
            },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Request date',
          prefixIcon: const Icon(Icons.event_rounded, color: Brand.ink, size: 20),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(shown),
      ),
    );
  }

  Widget _lineCard(_Line l) {
    return StatefulBuilder(builder: (context, set) {
      final short = l.short;
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: short ? const Color(0xFFF3B4B7) : Brand.line),
          color: short ? const Color(0xFFFFF7F7) : Colors.white,
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.product,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Brand.text, fontSize: 14)),
              const SizedBox(height: 3),
              Text.rich(TextSpan(
                style: const TextStyle(fontSize: 12.5, color: Brand.muted),
                children: [
                  TextSpan(text: 'Needed ${_num(l.pending)} ${l.unit}'),
                  const TextSpan(text: '   ·   '),
                  TextSpan(
                    text: l.stock == null ? 'In store –' : 'In store ${_num(l.stock!)}',
                    style: short
                        ? const TextStyle(color: Color(0xFFD9363E), fontWeight: FontWeight.w700)
                        : null,
                  ),
                ],
              )),
            ]),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            child: TextField(
              controller: l.qty,
              enabled: !_saving,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              onChanged: (_) => set(() {}),
              decoration: InputDecoration(
                isDense: true,
                suffixText: l.unit,
                suffixStyle: const TextStyle(fontSize: 11, color: Brand.muted),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

// ─────────────────────────────────────────────────────────────────── my requests

class MyMaterialRequests extends StatefulWidget {
  const MyMaterialRequests({super.key});

  @override
  State<MyMaterialRequests> createState() => _MyMaterialRequestsState();
}

class _MyMaterialRequestsState extends State<MyMaterialRequests> {
  String _status = 'all';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic> _counts = {};
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await MrApi.get('mine', {'status': _status});
      if (!mounted || gen != _gen) return;
      setState(() {
        _rows = ((b['requests'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _counts = Map<String, dynamic>.from((b['counts'] as Map?) ?? {});
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() {
        _error = e is MrError ? e.message : LoadState.reason(e);
        _loading = false;
      });
    }
  }

  void _set(String s) {
    if (s == _status) return;
    setState(() => _status = s);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = (String k) => _i(_counts[k]);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _bar('My requests', sub: 'Material requests you made'),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 6),
            children: [
              _CountChip('All', c('all'), _status == 'all', () => _set('all')),
              _CountChip('Draft', c('draft'), _status == 'draft', () => _set('draft')),
              _CountChip('Requested', c('requested'), _status == 'requested', () => _set('requested')),
              _CountChip('Partly issued', c('partly'), _status == 'partly', () => _set('partly')),
              _CountChip('Issued', c('issued'), _status == 'issued', () => _set('issued')),
            ],
          ),
        ),
        Expanded(
          child: _loading && _rows.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : (_error != null || _rows.isEmpty)
                  ? LoadState(
                      error: _error, emptyText: 'No material requests here.', onRetry: _load)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                        itemCount: _rows.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _card(_rows[i]),
                      ),
                    ),
        ),
      ]),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final st = _requestStatus[r['state']] ??
        _Status('${r['state'] ?? ''}', Brand.muted, const Color(0xFFF1F1F5));
    final n = _i(r['lines']) ?? 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: Brand.tile(radius: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${r['no'] ?? ''}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.ink, fontSize: 14.5)),
          ),
          _pill(st),
        ]),
        const SizedBox(height: 4),
        if ('${r['orders'] ?? ''}'.isNotEmpty)
          Text('For ${r['orders']}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Brand.text, fontSize: 13.5)),
        const SizedBox(height: 3),
        Text(
            [
              '$n ${n == 1 ? 'material' : 'materials'}',
              r['from'],
              r['shift'],
              r['date'],
            ].where((x) => x != null && '$x'.isNotEmpty).join('  ·  '),
            style: const TextStyle(color: Brand.muted, fontSize: 12.5)),
      ]),
    );
  }
}
