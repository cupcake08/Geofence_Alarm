import 'package:shared_preferences/shared_preferences.dart';
import 'package:latlong2/latlong.dart';

class Prefs {
  static const String _latKey = 'targetLat';
  static const String _lonKey = 'targetLon';
  static const String _radiusKey = 'radius';
  static const String _activeKey = 'isGeofenceActive';

  static Future<void> setTargetLocation(LatLng location) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_latKey, location.latitude);
    await prefs.setDouble(_lonKey, location.longitude);
  }

  static Future<LatLng?> getTargetLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_latKey);
    final lon = prefs.getDouble(_lonKey);
    if (lat != null && lon != null) {
      return LatLng(lat, lon);
    }
    return null;
  }

  static Future<void> setRadius(double radius) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_radiusKey, radius);
  }

  static Future<double?> getRadius() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_radiusKey);
  }

  static Future<void> setGeofenceActive(bool isActive) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_activeKey, isActive);
  }

  static Future<bool> isGeofenceActive() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_activeKey) ?? false;
  }
}
