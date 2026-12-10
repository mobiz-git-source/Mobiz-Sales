import 'package:flutter/material.dart';
import 'package:mobizapp/Models/management_dashboard.dart';
import 'package:mobizapp/Pages/Management/mgmt_widgets.dart';
import 'package:mobizapp/Utilities/management_service.dart';
import 'package:mobizapp/confg/mgmt_theme.dart';

/// (2026-12-10) The rows behind a "Waiting on you" item that has no screen of
/// its own: draft invoices from earlier days, draft purchases, expired and
/// expiring company documents (GET management/attention/{kind}).
class AttentionListScreen extends StatefulWidget {
  final String kind;
  final String title;
  const AttentionListScreen({super.key, required this.kind, required this.title});

  @override
  State<AttentionListScreen> createState() => _AttentionListScreenState();
}

class _AttentionListScreenState extends State<AttentionListScreen> {
  AttentionList? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ManagementService.attentionList(widget.kind);
      if (!mounted) return;
      setState(() => _data = d);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  IconData get _icon {
    if (widget.kind.startsWith('docs')) return Icons.description_outlined;
    if (widget.kind == 'draft_purchases') return Icons.shopping_cart_outlined;
    return Icons.receipt_long_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final pad = MD.sidePad(context);
    final d = _data;
    final rows = d?.rows ?? const <AttentionRow>[];
    final total = rows.fold<double>(0, (a, r) => a + (r.amount ?? 0));
    return Scaffold(
      backgroundColor: MC.mist,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            MgmtTopBar(
              title: d?.title.isNotEmpty == true ? d!.title : widget.title,
              subtitle: d == null
                  ? null
                  : '${rows.length} ${rows.length == 1 ? 'item' : 'items'}'
                      '${total > 0 ? ' · ${MF.money(total, decimals: d.decimals)}' : ''}',
              sidePad: pad,
            ),
            Padding(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 24),
                  child: _loading && d == null
                      ? const MgmtListSkeleton()
                      : _error != null && d == null
                          ? MgmtMessage(
                              icon: Icons.cloud_off_rounded,
                              text: _error!,
                              error: true,
                              action: 'Try again',
                              onAction: _load)
                          : rows.isEmpty
                              ? const MgmtMessage(
                                  icon: Icons.task_alt_rounded, text: 'Nothing left here.')
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (final r in rows) _row(r, d!.decimals),
                                    if (d!.note.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(d.note, style: MT.label),
                                      ),
                                  ],
                                ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(AttentionRow r, int decimals) {
    final c = MC.tone(r.tone);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: MD.card(radius: 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: c,
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                          color: MC.tint(c), borderRadius: BorderRadius.circular(MR.tile)),
                      child: Icon(_icon, color: c, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MT.body.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text([r.sub, if (r.date != null) r.date!].where((x) => x.isNotEmpty).join(' · '),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: MT.label),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (r.amount != null)
                          Text(MF.money(r.amount!, decimals: decimals),
                              style: MT.body.copyWith(fontWeight: FontWeight.w700)),
                        if (r.badge != null) ...[
                          const SizedBox(height: 4),
                          MgmtTag(r.badge!, c),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
