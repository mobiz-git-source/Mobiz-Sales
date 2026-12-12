import 'package:flutter/material.dart';
import 'package:mobizapp/Models/appstate.dart';
import 'package:mobizapp/confg/brand.dart';

/// (2026-12-12) The side menu of the sales / driver home pages, in the ERP side
/// menu's look: deep purple gradient, initials avatar, the current page marked
/// with a lavender bar on its left.
class AppDrawer extends StatelessWidget {
  final String version;
  final VoidCallback? onPrinter;
  final VoidCallback onLogout;
  final List<AppDrawerItem> extra;

  const AppDrawer({
    super.key,
    required this.version,
    required this.onLogout,
    this.onPrinter,
    this.extra = const [],
  });

  static const _rose = Color(0xFFFF8A8F);

  @override
  Widget build(BuildContext context) {
    final name = (AppState().name ?? '').trim();
    final email = (AppState().email ?? '').trim();
    final w = MediaQuery.of(context).size.width;
    final initials = name.isEmpty
        ? '?'
        : name
            .split(RegExp(r'\s+'))
            .where((x) => x.isNotEmpty)
            .take(2)
            .map((x) => x[0].toUpperCase())
            .join();

    Widget item(IconData icon, String label, VoidCallback onTap,
        {bool danger = false, bool active = false}) {
      final fg = danger ? _rose : (active ? Colors.white : const Color(0xFFD9D6F5));
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Material(
          color: active ? const Color(0x477C6CFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              decoration: active
                  ? const BoxDecoration(
                      border: Border(left: BorderSide(color: Brand.lavender, width: 3)))
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(children: [
                Icon(icon, color: danger ? _rose : (active ? Brand.lavender : fg), size: 21),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: fg)),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Drawer(
      width: w < 420 ? w * 0.82 : 340,
      backgroundColor: Brand.ink,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(24))),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Brand.ink, Brand.ink2],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 24, 20, 18),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.10),
                      border: Border.all(color: Brand.lavender.withOpacity(0.55)),
                    ),
                    child: Text(initials,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name.isEmpty ? 'Mobiz' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                        if (email.isNotEmpty)
                          Text(email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Brand.subOnDark, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.white.withOpacity(0.08)),
            const SizedBox(height: 10),
            item(Icons.home_rounded, 'Home', () => Navigator.pop(context), active: true),
            for (final e in extra)
              item(e.icon, e.label, () {
                Navigator.pop(context);
                e.onTap();
              }),
            if (onPrinter != null)
              item(Icons.print_outlined, 'Printer', () {
                Navigator.pop(context);
                onPrinter!();
              }),
            const Spacer(),
            Divider(height: 1, color: Colors.white.withOpacity(0.08)),
            const SizedBox(height: 6),
            item(Icons.logout_rounded, 'Log out', onLogout, danger: true),
            Padding(
              padding: EdgeInsets.fromLTRB(26, 4, 20, 16 + MediaQuery.of(context).padding.bottom),
              child: Text('Version $version',
                  style: const TextStyle(color: Color(0xFF8E8AC0), fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

class AppDrawerItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const AppDrawerItem(this.icon, this.label, this.onTap);
}
