import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// (2026-12-09) "Hide amounts": managers open the dashboard in front of others.
/// While on, every amount formatted by [MF] shows as dots. Remembered on the phone.
class MPrivacy {
  MPrivacy._();
  static const _key = 'mgmt_hide_amounts';
  static final hidden = ValueNotifier<bool>(false);
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      hidden.value = p.getBool(_key) ?? false;
    } catch (_) {}
  }

  static Future<void> toggle() async {
    hidden.value = !hidden.value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key, hidden.value);
    } catch (_) {}
  }
}

/// Colours from the design note.
class MC {
  MC._();
  static const ink = Color(0xFF1E1B4B); // top area, selected chips
  // (2026-12-09) the page is white now (the grey page was not liked); cards are
  // white with a hairline border and a very soft shadow, inputs / chips use
  // [surface].
  static const mist = Colors.white; // page background
  static const card = Colors.white;
  static const surface = Color(0xFFF4F5F9); // search boxes, unselected chips
  static const hairline = Color(0xFFE8E8EF);
  static const indigo = Color(0xFF4F46E5); // bars, links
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
  static const card = 20.0;
  static const chip = 20.0;
  static const tile = 12.0;
  static const sheetTop = 28.0;
}

/// Card look used on every management screen: white, hairline, soft shadow.
class MD {
  MD._();
  static BoxDecoration card({double radius = MR.card}) => BoxDecoration(
        color: MC.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: MC.hairline),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F1A1833), blurRadius: 18, offset: Offset(0, 6)),
        ],
      );

  static ShapeBorder cardShape({double radius = MR.card}) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: const BorderSide(color: MC.hairline),
      );

  /// Content width on tablets / landscape: centred, at most [max] wide.
  static const double maxContent = 760;

  /// Side padding that keeps content at most [maxContent] wide.
  static double sidePad(BuildContext context, {double min = 16}) {
    final w = MediaQuery.of(context).size.width;
    return w > maxContent + 2 * min ? (w - maxContent) / 2 : min;
  }

  static bool isWide(BuildContext context) =>
      MediaQuery.of(context).size.width >= 600;
}

/// The app's standard font (Roboto on Android, SF on iOS), with tabular
/// figures so numbers line up. (2026-12-09: was 'Onest', never bundled.)
class MT {
  MT._();
  static const _f = [FontFeature.tabularFigures()];

  static TextStyle _s(double size, FontWeight w, Color c,
          {double? ls, double? height}) =>
      TextStyle(
        fontSize: size,
        fontWeight: w,
        color: c,
        letterSpacing: ls,
        height: height,
        fontFeatures: _f,
      );

  static final big = _s(40, FontWeight.w700, Colors.white, ls: -0.8);
  static final bigDecimals = _s(24, FontWeight.w600, MC.lavender);
  static final bigCurrency = _s(15, FontWeight.w500, MC.lavender);

  static final figure = _s(20, FontWeight.w700, MC.text, ls: -0.3);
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

  static const masked = '••••';

  static String money(num v, {int decimals = 2}) {
    if (MPrivacy.hidden.value) return masked;
    final pattern = decimals > 0 ? '#,##0.${'0' * decimals}' : '#,##0';
    return NumberFormat(pattern).format(v);
  }

  /// "180,647.52" -> ("180,647", ".52") for the big hero number.
  static (String, String) split(num v, {int decimals = 2}) {
    if (MPrivacy.hidden.value) return (masked, '');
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
  /// "2026-12-09" -> "Wed, 9 Dec" ("Today" / "Yesterday" when it is).
  static String dayLabel(String ymd) {
    final d = DateTime.tryParse(ymd);
    if (d == null) return ymd;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat(d.year == now.year ? 'EEE, d MMM' : 'd MMM yyyy').format(d);
  }

  /// "2026-12-09" -> "9 Dec 2026".
  static String date(String ymd) {
    final d = DateTime.tryParse(ymd);
    return d == null ? ymd : DateFormat('d MMM yyyy').format(d);
  }

  static String initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }
}