import 'package:mobizapp/Models/appstate.dart';
import 'package:mobizapp/Utilities/rest_ds.dart';

/// (2026-12-09) The route and van of the signed-in user are loaded by the home
/// page in the background (get_user_detail). A screen opened before that call
/// finished (or after it failed) asked the server with route_id=null and got
/// nothing back - the Shops list showed "No Data" until the app was reopened.
/// Screens that need the route call [ensureRoute] first.
class SessionGuard {
  SessionGuard._();

  static Future<bool>? _inFlight;

  /// True when AppState has a store and a route (loading them if needed).
  static Future<bool> ensureRoute() {
    if (AppState().storeId != null && AppState().routeId != null) {
      return Future.value(true);
    }
    return _inFlight ??= _fetch().whenComplete(() => _inFlight = null);
  }

  /// True when AppState has a store and a van (the product lists are read
  /// per van: van_id=null gave an empty list, "No products found").
  static Future<bool> ensureVan() async {
    if (AppState().storeId != null && AppState().vanId != null) return true;
    await (_inFlight ??= _fetch().whenComplete(() => _inFlight = null));
    return AppState().storeId != null && AppState().vanId != null;
  }

  static Future<bool> _fetch() async {
    if (AppState().userId == null) return false;
    try {
      final res = await RestDatasource().getDetails(
          '/api/get_user_detail?user_id=${AppState().userId}', AppState().token);
      final data = (res is Map) ? res['data'] : null;
      if (data is List && data.isNotEmpty && data.first is Map) {
        final row = data.first as Map;
        int? asInt(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');
        AppState().routeId ??= asInt(row['route_id']);
        AppState().vanId ??= asInt(row['van_id']);
        AppState().storeId ??= asInt(row['store_id']);
      }
    } catch (_) {}
    return AppState().storeId != null && AppState().routeId != null;
  }
}
