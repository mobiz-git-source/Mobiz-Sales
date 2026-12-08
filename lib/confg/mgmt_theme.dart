import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Colours from the design note.
class MC {
  MC._();
  static const ink = Color(0xFF1A1833); // top area, selected chips
  static const mist = Color(0xFFEEF0F5); // page background
  static const card = Colors.white;
  static const hairline = Color(0xFFE8E8EF);
  static const indigo = Color(0xFF5A4FF0); // bars, links
  static const saffron = Color(0xFFF2A93B); // selected period, needs a decision
  static const teal = Color(0xFF12A594); // up, collected
  static const rose = Color(0xFFE5484D); // down, late, overdue
  static const orange = Color(0xFFF5803E); // attention: serious
  static const text = Color(0xFF1C1B2E);
  static const muted = Color(0xFF77768C);
  static const lavender = Color(0xFFA9A5D6); // decimals of the big number

  // tinted squares for icons / avatars
  static Color tint(Color c) => c.withOpacity(0.12);

  static Color tone(String tone) {
    switch (tone) {
      case 'critical':
        return rose;
      case 'serious':
        return orange;
      case 'warning':
        return saffron;
      default:
        return indigo;
    }
  }

  // aging buckets: green -> red
  static const aging = [
    Color(0xFF12A594),
    Color(0xFF7CD0C4),
    Color(0xFFF2A93B),
    Color(0xFFF5803E),
    Color(0xFFE5484D),
  ];
}

/// Corner radii from the design note.
class MR {
  MR._();
  static const card = 22.0;
  static const chip = 20.0;
  static const tile = 12.0;
  static const sheetTop = 28.0;
}

/// Onest, tabular figures everywhere (numbers line up).
/// Needs the font registered in pubspec.yaml (family: Onest).
class MT {
  MT._();
  static const _f = [FontFeature.tabularFigures()];

  static TextStyle _s(double size, FontWeight w, Color c,
          {double? ls, double? height}) =>
      TextStyle(
        fontFamily: 'Onest',
        fontSize: size,
        fontWeight: w,
        color: c,
        letterSpacing: ls,
        height: height,
        fontFeatures: _f,
      );

  static final big = _s(46, FontWeight.w300, Colors.white, ls: -1.5);
  static final bigDecimals = _s(26, FontWeight.w300, MC.lavender, ls: -0.5);
  static final bigCurrency = _s(16, FontWeight.w400, MC.lavender);

  static final figure = _s(20, FontWeight.w600, MC.text);
  static final label = _s(12.5, FontWeight.w400, MC.muted);
  static final body = _s(14, FontWeight.w500, MC.text);
  static final title = _s(17, FontWeight.w600, MC.text);
  static final link = _s(13, FontWeight.w500, MC.indigo);
  static final onDark = _s(13, FontWeight.w400, Colors.white70);
  static final chip = _s(13, FontWeight.w500, MC.text);

  static TextStyle colored(TextStyle s, Color c) => s.copyWith(color: c);
}

/// Number formatting.
class MF {
  MF._();

  static String money(num v, {int decimals = 2}) {
    final pattern = decimals > 0 ? '#,##0.${'0' * decimals}' : '#,##0';
    return NumberFormat(pattern).format(v);
  }

  /// "180,647.52" -> ("180,647", ".52") for the big hero number.
  static (String, String) split(num v, {int decimals = 2}) {
    final s = money(v, decimals: decimals);
    final i = s.lastIndexOf('.');
    return i < 0 ? (s, '') : (s.substring(0, i), s.substring(i));
  }

  /// No decimals, used for the small rows (salesmen, aging).
  static String whole(num v) => money(v, decimals: 0);

  /// "▲ 12.4%" / "▼ 6%". Null -> hide.
  static String? pct(double? p, {int digits = 1}) {
    if (p == null) return null;
    final arrow = p >= 0 ? '▲' : '▼';
    final n = p.abs();
    final txt = n > 999
        ? '999+'
        : (n >= 10 ? n.round().toString() : n.toStringAsFixed(digits));
    return '$arrow $txt%';
  }

  static Color pctColor(double? p) => (p ?? 0) >= 0 ? MC.teal : MC.rose;

  /// Two-letter avatar initials: "Sibin K." -> "SK".
  static String initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }
}