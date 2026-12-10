import 'package:flutter/material.dart';
import 'package:mobizapp/Models/appstate.dart';

/// (2026-12-10) The side menu of the sales / driver home pages, in the
/// management dashboard's style (ink header with initials, indigo icons).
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

  static const _ink = Color(0xFF1A1833);
  static const _indigo = Color(0xFF5A4FF0);
  static const _text = Color(0xFF1C1B2E);
  static const _rose = Color(0xFFE5484D);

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

    Widget item(IconData icon, String label, VoidCallback onTap, {bool danger = false}) {
      return ListTile(
        leading: Icon(icon, color: danger ? _rose : _indigo),
        title: Text(label,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w500, color: danger ? _rose : _text)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        onTap: onTap,
      );
    }

    return Drawer(
      width: w < 420 ? w * 0.82 : 340,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(24))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 24, 20, 22),
            decoration: const BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.only(topRight: Radius.circular(24)),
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
                    gradient: LinearGradient(colors: [Color(0xFF7C73FF), _indigo]),
                  ),
                  child: Text(initials,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 14),
                Text(name.isEmpty ? 'Mobiz' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                if (email.isNotEmpty)
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFB9B6E0), fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(height: 8),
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
          item(Icons.logout_rounded, 'Log out', onLogout, danger: true),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 16 + MediaQuery.of(context).padding.bottom),
            child: Text('Version $version',
                style: const TextStyle(color: Color(0xFF77768C), fontSize: 12)),
          ),
        ],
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
