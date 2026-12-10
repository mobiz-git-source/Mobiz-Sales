// class SalesReport {
//   final int todaySale;
//   final int weekSale;
//   final int monthSale;
//   final int beforeThisMonthSale;
//   final int totalSale;
//
//   SalesReport({
//     required this.todaySale,
//     required this.weekSale,
//     required this.monthSale,
//     required this.beforeThisMonthSale,
//     required this.totalSale,
//   });
//
//   factory SalesReport.fromJson(Map<String, dynamic> json) {
//     return SalesReport(
//       todaySale: json['today_sale'],
//       weekSale: json['week_sale'],
//       monthSale: json['month_sale'],
//       beforeThisMonthSale: json['befor_this_month_sale'],
//       totalSale: json['total_sale'],
//     );
//   }
// }
// (2026-12-10) amounts are decimals (they were cut to whole numbers with toInt)
class SalesReport {
  final double todaySale;
  final double weekSale;
  final double monthSale;
  final double beforeThisMonthSale;
  final double totalSale;

  SalesReport({
    required this.todaySale,
    required this.weekSale,
    required this.monthSale,
    required this.beforeThisMonthSale,
    required this.totalSale,
  });

  static double _d(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.replaceAll(',', '')) ?? 0;

  factory SalesReport.fromJson(Map<String, dynamic> json) {
    return SalesReport(
      todaySale: _d(json['today_sale']),
      weekSale: _d(json['week_sale']),
      monthSale: _d(json['month_sale']),
      beforeThisMonthSale: _d(json['befor_this_month_sale']),
      totalSale: _d(json['total_sale']),
    );
  }
}
