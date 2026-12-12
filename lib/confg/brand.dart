import 'package:flutter/material.dart';

/// (2026-12-12) One look for the whole app, taken from the ERP's side menu:
/// deep purple tops, buttons and icons; a brighter purple for links and focus.
class Brand {
  Brand._();

  static const ink = Color(0xFF1E1B4B); // ERP side menu (top bars, buttons, icons)
  static const ink2 = Color(0xFF272366); // second stop of the side menu's gradient
  static const accent = Color(0xFF4F46E5); // links, focus, selected
  static const lavender = Color(0xFFA5A0FF); // light accents on the dark tops
  static const red = Color(0xFFEA1F33); // the logo's red
  static const line = Color(0xFFE8E8EF);
  static const soft = Color(0xFFF4F5F9);
  static const text = Color(0xFF1C1B2E);
  static const muted = Color(0xFF77768C);
  static const subOnDark = Color(0xFFA9A5D6);

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [ink, ink2],
  );

  /// white tile with a hairline and a very soft shadow (home icons, cards)
  static BoxDecoration tile({double radius = 18}) => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: line),
        boxShadow: const [BoxShadow(color: Color(0x0D1A1833), blurRadius: 8, offset: Offset(0, 2))],
      );
}

/// (2026-12-12) Cash green, Credit purple, Bill to bill amber: an invoice's bill
/// mode or a customer's payment terms. Nothing for an empty / unknown value.
class BillModeChip extends StatelessWidget {
  final String? mode;
  const BillModeChip(this.mode, {super.key});

  @override
  Widget build(BuildContext context) {
    final m = (mode ?? '').toUpperCase().replaceAll(' ', '');
    final (String label, Color fg, Color bg) = switch (m) {
      'CASH' => ('Cash', const Color(0xFF0E7C6B), const Color(0xFFE3F6F2)),
      'CREDIT' => ('Credit', Brand.accent, const Color(0xFFECEBFD)),
      'BILLTOBILL' => ('Bill to bill', const Color(0xFFB25E09), const Color(0xFFFFF1DC)),
      _ => ('', Colors.transparent, Colors.transparent),
    };
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700, height: 1.3)),
    );
  }
}

/// The thin rings, line chart and dot grid drawn over the purple tops (home header, login).
/// [centered] puts the rings around the middle (login logo); otherwise top-right (home header).
class BrandDecor extends StatelessWidget {
  final bool centered;
  const BrandDecor({super.key, this.centered = false});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(painter: _DecorPainter(centered), size: Size.infinite),
      );
}

class _DecorPainter extends CustomPainter {
  final bool centered;
  _DecorPainter(this.centered);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final c = centered ? Offset(w / 2, h * 0.49) : Offset(w - 40, 18);
    final radii = centered ? [150.0, 112.0, 76.0] : [120.0, 86.0, 52.0];
    final alphas = [0.10, 0.16, 0.24];
    for (var i = 0; i < radii.length; i++) {
      ring.color = Brand.lavender.withOpacity(alphas[i]);
      if (i == radii.length - 1) {
        _dashedCircle(canvas, c, radii[i], ring);
      } else {
        canvas.drawCircle(c, radii[i], ring);
      }
    }
    if (centered) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      arc.color = Brand.lavender.withOpacity(0.7);
      canvas.drawArc(Rect.fromCircle(center: c, radius: 112), 3.1416, 1.5708, false, arc);
      arc.color = Brand.red.withOpacity(0.55);
      canvas.drawArc(Rect.fromCircle(center: c, radius: 112), 0, 1.05, false, arc);
      canvas.drawCircle(Offset(c.dx, c.dy - 112), 3, Paint()..color = Brand.lavender);
    }
    // line chart
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final p1 = Path()
      ..moveTo(-10, h * 0.85)
      ..lineTo(w * 0.38, h * 0.52)
      ..lineTo(w * 0.64, h * 0.65)
      ..lineTo(w + 10, h * 0.30);
    line.color = const Color(0xFF7C6CFF).withOpacity(0.35);
    canvas.drawPath(p1, line);
    line.color = const Color(0xFF7C6CFF).withOpacity(0.14);
    canvas.drawPath(p1.shift(const Offset(0, 18)), line);
    final dot = Paint()..color = Brand.lavender;
    canvas.drawCircle(Offset(w * 0.38, h * 0.52), 3, dot);
    canvas.drawCircle(Offset(w * 0.64, h * 0.65), 3, dot);
    canvas.drawCircle(Offset(w * 0.38, h * 0.52), 8, Paint()..color = Brand.lavender.withOpacity(0.18));
    // dot grid
    final g = Paint()..color = Colors.white.withOpacity(0.10);
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < 3; k++) {
        canvas.drawCircle(Offset(24.0 + k * 16, h * 0.35 + r * 16), 1.2, g);
      }
    }
  }

  void _dashedCircle(Canvas canvas, Offset c, double r, Paint p) {
    const dash = 0.06, gap = 0.12;
    for (double a = 0; a < 6.283; a += dash + gap) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, dash, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant _DecorPainter old) => old.centered != centered;
}
