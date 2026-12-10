import 'package:flutter/material.dart';
import 'package:mobizapp/Models/management_dashboard.dart';
import 'package:mobizapp/Pages/Management/mgmt_widgets.dart';
import 'package:mobizapp/Utilities/management_service.dart';
import 'package:mobizapp/confg/mgmt_theme.dart';

/// (2026-12-10) Customer bill type / credit limit / credit days changes waiting
/// for management (the web's Credit limit approvals): approve or reject with a
/// reason. The customer keeps the old values until approved.
class CreditRequestsScreen extends StatefulWidget {
  const CreditRequestsScreen({super.key});

  @override
  State<CreditRequestsScreen> createState() => _CreditRequestsScreenState();
}

class _CreditRequestsScreenState extends State<CreditRequestsScreen> {
  CreditRequests? _data;
  String? _error;
  bool _loading = true;
  final Set<int> _busy = {};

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
      final d = await ManagementService.creditRequests();
      if (!mounted) return;
      setState(() => _data = d);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(CreditRequest r, bool approve) async {
    String? remarks;
    if (approve) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Approve this change?'),
          content: Text('${r.customer}: the new bill type, limit and days apply now.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: MC.teal),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Approve'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    } else {
      final ctrl = TextEditingController();
      remarks = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reject this change?'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(
              labelText: 'Reason',
              hintText: 'Why it is rejected (the requester sees this)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: MC.rose),
              onPressed: () {
                if (ctrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, ctrl.text.trim());
              },
              child: const Text('Reject'),
            ),
          ],
        ),
      );
      if (remarks == null || remarks.isEmpty) return;
    }

    setState(() => _busy.add(r.id));
    try {
      final msg = await ManagementService.decideCredit(r.id, approve, remarks: remarks);
      if (!mounted) return;
      setState(() => _data = CreditRequests(_data!.canApprove, _data!.decimals,
          _data!.items.where((x) => x.id != r.id).toList()));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: MC.rose));
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MD.sidePad(context);
    final d = _data;
    final items = d?.items ?? const <CreditRequest>[];
    return Scaffold(
      backgroundColor: MC.mist,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            MgmtTopBar(
              title: 'Credit approvals',
              subtitle: d == null
                  ? null
                  : items.isEmpty
                      ? 'Nothing waiting'
                      : '${items.length} waiting for a decision',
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
                      : items.isEmpty
                          ? const MgmtMessage(
                              icon: Icons.verified_outlined,
                              text: 'No credit changes are waiting for approval.')
                          : Column(children: [for (final r in items) _card(r, d!)]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(CreditRequest r, CreditRequests d) {
    final busy = _busy.contains(r.id);
    String money(double v) => MF.money(v, decimals: d.decimals);
    Widget change(String label, String from, String to) {
      final same = from == to;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(width: 92, child: Text(label, style: MT.label)),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(from,
                      style: MT.body.copyWith(
                          color: same ? MC.text : MC.muted,
                          decoration: same ? null : TextDecoration.lineThrough)),
                  if (!same) ...[
                    const Icon(Icons.arrow_forward_rounded, size: 16, color: MC.indigo),
                    Text(to, style: MT.body.copyWith(fontWeight: FontWeight.w700, color: MC.indigo)),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: MD.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MgmtAvatar(name: r.customer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.customer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MT.body.copyWith(fontWeight: FontWeight.w700, fontSize: 15)),
                    Text('Balance ${money(r.balance)}${r.code == null || r.code!.isEmpty ? '' : ' · ${r.code}'}',
                        style: MT.label),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: MC.hairline),
          ),
          change('Bill type', r.oldTerms, r.newTerms),
          change('Credit limit', money(r.oldLimit), money(r.newLimit)),
          change('Credit days', '${r.oldDays}', '${r.newDays}'),
          if (r.requestedBy != null || r.requestedAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  'Asked by ${r.requestedBy ?? '—'}${r.requestedAt == null ? '' : ' · ${r.requestedAt}'}',
                  style: MT.label.copyWith(fontSize: 12)),
            ),
          if (d.canApprove) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => _decide(r, false),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MC.rose,
                      side: const BorderSide(color: MC.rose),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : () => _decide(r, true),
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                    style: FilledButton.styleFrom(
                      backgroundColor: MC.teal,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('Only management users can approve or reject.', style: MT.label),
            ),
        ],
      ),
    );
  }
}
