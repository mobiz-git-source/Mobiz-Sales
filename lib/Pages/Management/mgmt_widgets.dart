import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:mobizapp/confg/mgmt_theme.dart';

/// Edge-to-edge sales line: indigo area fill, solid line, dotted previous period.
class Sparkline extends StatelessWidget {
  final List<double> current;
  final List<double> previous;
  final double height;
  final double bottomPad; // room kept free for the white sheet that slides over

  const Sparkline({
    super.key,
    required this.current,
    required this.previous,
    this.height = 120,
    this.bottomPad = 34,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SparkPainter(current, previous, bottomPad)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> cur, prev;
  final double bottomPad;
  _SparkPainter(this.cur, this.prev, this.bottomPad);

  static const _top = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (cur.length < 2) return;

    final all = [...cur, ...prev];
    var minV = all.reduce(math.min);
    var maxV = all.reduce(math.max);
    if (maxV == minV) {
      maxV = minV + 1;
    }
    final range = maxV - minV;
    final h = size.height - _top - bottomPad;
    final w = size.width - 8; // keep the end dot inside

    List<Offset> pts(List<double> v) => [
          for (var i = 0; i < v.length; i++)
            Offset(w * i / (v.length - 1), _top + (1 - (v[i] - minV) / range) * h)
        ];

    Path smooth(List<Offset> p) {
      final path = Path()..moveTo(p.first.dx, p.first.dy);
      for (var i = 0; i < p.length - 1; i++) {
        final a = p[i], b = p[i + 1];
        final mx = (a.dx + b.dx) / 2;
        path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
      }
      return path;
    }

    final cp = pts(cur);
    final line = smooth(cp);

    // area fill
    final area = Path.from(line)
      ..lineTo(cp.last.dx, size.height)
      ..lineTo(cp.first.dx, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [MC.indigo.withOpacity(0.55), MC.indigo.withOpacity(0)],
        ).createShader(Offset.zero & size),
    );

    // previous period, dotted
    if (prev.length >= 2) {
      final pp = smooth(pts(prev));
      final dotted = Path();
      for (final m in pp.computeMetrics()) {
        var d = 0.0;
        while (d < m.length) {
          dotted.addPath(m.extractPath(d, math.min(d + 3, m.length)), Offset.zero);
          d += 7;
        }
      }
      canvas.drawPath(
        dotted,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withOpacity(0.35),
      );
    }

    // current line + end dot
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF8E86FF),
    );
    canvas.drawCircle(cp.last, 6, Paint()..color = MC.ink);
    canvas.drawCircle(cp.last, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter o) =>
      o.cur != cur || o.prev != prev || o.bottomPad != bottomPad;
}

/// Horizontal bar split into coloured parts (collection kinds, aging buckets).
class SegBar extends StatelessWidget {
  final List<double> values;
  final List<Color> colors;
  final double height;
  final double gap;
  final Color track;

  const SegBar({
    super.key,
    required this.values,
    required this.colors,
    this.height = 5,
    this.gap = 3,
    this.track = MC.hairline,
  });

  @override
  Widget build(BuildContext context) {
    final vis = <int>[
      for (var i = 0; i < values.length; i++)
        if (values[i] > 0) i
    ];
    final sum = vis.fold<double>(0, (a, i) => a + values[i]);
    if (vis.isEmpty || sum <= 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
            color: track, borderRadius: BorderRadius.circular(height)),
      );
    }
    return Row(
      children: [
        for (final i in vis)
          Expanded(
            flex: math.max(1, (values[i] / sum * 1000).round()),
            child: Container(
              height: height,
              margin: EdgeInsets.only(right: i == vis.last ? 0 : gap),
              decoration: BoxDecoration(
                color: colors[i % colors.length],
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
      ],
    );
  }
}

/// Single progress bar, fraction 0..1.
class MiniBar extends StatelessWidget {
  final double fraction;
  final Color color;
  final double height;
  final Color track;

  const MiniBar({
    super.key,
    required this.fraction,
    required this.color,
    this.height = 4,
    this.track = MC.hairline,
  });

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track)),
            FractionallySizedBox(
              widthFactor: f == 0 ? 0.0 : math.max(f, 0.02),
              child: ColoredBox(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Initials avatar in a soft tint.
class MgmtAvatar extends StatelessWidget {
  final String name;
  final int index;
  final double size;

  const MgmtAvatar({
    super.key,
    required this.name,
    this.index = 0,
    this.size = 44,
  });

  static const _cols = [
    MC.indigo,
    MC.teal,
    Color(0xFFB26A00),
    MC.rose,
  ];

  @override
  Widget build(BuildContext context) {
    final c = _cols[index % _cols.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: MC.tint(c), shape: BoxShape.circle),
      child: Text(
        MF.initials(name),
        style: MT.body
            .copyWith(color: c, fontWeight: FontWeight.w600, fontSize: size * 0.33),
      ),
    );
  }
}
// ───────────────────────── shared screen parts (2026-12-09) ─────────────────────────

/// Dark top bar used by the management list screens: back, title, subtitle,
/// optional actions; [child] (totals) goes underneath.
class MgmtTopBar extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? child;
  final double sidePad;

  const MgmtTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.child,
    this.sidePad = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          sidePad, MediaQuery.of(context).padding.top + 6, sidePad, 20),
      decoration: const BoxDecoration(
        color: MC.ink,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(MR.sheetTop)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back',
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white, size: 18),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MT.title.copyWith(color: Colors.white, fontSize: 18)),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MT.onDark.copyWith(fontSize: 12)),
                  ],
                ),
              ),
              ...actions,
            ],
          ),
          if (child != null) ...[const SizedBox(height: 16), child!],
        ],
      ),
    );
  }
}

/// Round icon button for the dark bars.
class MgmtBarButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const MgmtBarButton(
      {super.key, required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08), shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// Pill chip: selected = ink, else soft grey. Optional [count] after the label.
class MgmtChip extends StatelessWidget {
  final String label;
  final String? count;
  final bool selected;
  final Color? countColor;
  final VoidCallback onTap;

  const MgmtChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.countColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? MC.ink : MC.surface,
      borderRadius: BorderRadius.circular(MR.chip),
      child: InkWell(
        borderRadius: BorderRadius.circular(MR.chip),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text.rich(
            TextSpan(
              style: MT.chip.copyWith(color: selected ? Colors.white : MC.text),
              children: [
                TextSpan(text: label),
                if (count != null)
                  TextSpan(
                    text: '  $count',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white70
                            : (countColor ?? MC.muted)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// (2026-12-10) A choice pill on the dark top area: white when selected,
/// a faint outline with readable light text when not.
class MgmtDarkPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const MgmtDarkPill({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Colors.white : Colors.white.withOpacity(0.10),
      shape: StadiumBorder(
          side: BorderSide(color: selected ? Colors.white : Colors.white.withOpacity(0.22))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(label,
              style: MT.chip.copyWith(
                  color: selected ? MC.ink : Colors.white,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
        ),
      ),
    );
  }
}

/// Search field on a soft grey pill; shows a clear button while not empty.
class MgmtSearchBox extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const MgmtSearchBox({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: MC.surface,
        borderRadius: BorderRadius.circular(MR.chip),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: MC.muted, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: MT.body,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: MT.label.copyWith(fontSize: 14),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            InkResponse(
              onTap: onClear,
              child: const Icon(Icons.close_rounded, color: MC.muted, size: 18),
            ),
        ],
      ),
    );
  }
}

/// Empty / error message with an icon and an optional button.
class MgmtMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final bool error;

  const MgmtMessage({
    super.key,
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
    this.error = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
                color: MC.tint(error ? MC.rose : MC.indigo),
                shape: BoxShape.circle),
            child: Icon(icon, size: 30, color: error ? MC.rose : MC.indigo),
          ),
          const SizedBox(height: 14),
          Text(text,
              textAlign: TextAlign.center,
              style: MT.body.copyWith(color: error ? MC.rose : MC.muted)),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// Small coloured tag ("5 days late", "Cash").
class MgmtTag extends StatelessWidget {
  final String text;
  final Color color;
  const MgmtTag(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: MC.tint(color), borderRadius: BorderRadius.circular(8)),
      child: Text(text,
          style: MT.label.copyWith(
              color: color == MC.saffron ? const Color(0xFFB26A00) : color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600)),
    );
  }
}

/// Grey placeholder rows while a list loads.
class MgmtListSkeleton extends StatelessWidget {
  final int rows;
  const MgmtListSkeleton({super.key, this.rows = 6});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
              color: MC.surface, borderRadius: BorderRadius.circular(6)),
        );
    return Column(
      children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                        color: MC.surface, shape: BoxShape.circle)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [bar(160, 12), const SizedBox(height: 8), bar(100, 10)],
                  ),
                ),
                bar(70, 14),
              ],
            ),
          ),
      ],
    );
  }
}
