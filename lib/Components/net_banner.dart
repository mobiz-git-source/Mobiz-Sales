import 'package:flutter/material.dart';
import 'package:mobizapp/Utilities/net_status.dart';

/// (2026-12-12) The bar shown over every screen when the server cannot be
/// reached: red "No network" with a countdown and "Try now", green "Back online"
/// for 2 seconds after it reconnects, and "Not saved" when a save failed.
/// Placed by MaterialApp.builder in main.dart.
class NetBanner extends StatelessWidget {
  final Widget child;
  const NetBanner({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + kToolbarHeight + 6;
    return Stack(
      children: [
        child,
        Positioned(
          left: 12,
          right: 12,
          top: top,
          child: ValueListenableBuilder<NetState>(
            valueListenable: NetStatus.state,
            builder: (context, s, _) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: SizeTransition(sizeFactor: a, axisAlignment: -1, child: c),
              ),
              child: s == NetState.online
                  ? const SizedBox.shrink()
                  : s == NetState.back
                      ? const _Bar(
                          key: ValueKey('back'),
                          color: Color(0xFF12A594),
                          icon: Icons.wifi_rounded,
                          title: 'Back online',
                        )
                      : const _DownBar(key: ValueKey('down')),
            ),
          ),
        ),
      ],
    );
  }
}

class _DownBar extends StatelessWidget {
  const _DownBar({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: NetStatus.notSaved,
      builder: (context, notSaved, _) => ValueListenableBuilder<int>(
        valueListenable: NetStatus.retryIn,
        builder: (context, secs, _) => _Bar(
          color: const Color(0xFFD9363E),
          icon: Icons.wifi_off_rounded,
          title: notSaved ? 'Not saved – no network' : 'No network',
          subtitle: notSaved
              ? 'Your last save did not reach the server. Check the list before saving again.'
              : secs > 0
                  ? "Can't reach the server. Trying again in $secs s"
                  : "Can't reach the server. Trying again…",
          action: 'Try now',
          onAction: NetStatus.tryNow,
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  const _Bar({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      elevation: 6,
      shadowColor: const Color(0x401E1B4B),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12.5)),
                ],
              ),
            ),
            if (action != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withOpacity(0.16),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(action!, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}
