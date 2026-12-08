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