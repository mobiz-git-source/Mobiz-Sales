import 'package:url_launcher/url_launcher.dart';

class LocationUtils {
  /// Returns null for empty, junk text ("Click the icon..."), or out-of-range values.
  static ({double lat, double lng})? parse(String? raw) {
    final parts = (raw ?? '').split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    if (lat.abs() > 90 || lng.abs() > 180) return null;
    if (lat == 0 && lng == 0) return null;
    return (lat: lat, lng: lng);
  }

   static Future<bool> startNavigation(double lat, double lng) async {
    final web = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving');
    try {
      return await launchUrl(web, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}