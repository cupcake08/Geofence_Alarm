import 'package:flutter_background_geolocation/flutter_background_geolocation.dart'
    as bg;
import 'package:latlong2/latlong.dart';
import 'notification_service.dart';

class GeolocationService {
  static const String _geofenceIdentifier = "my_geofence_identifier";

  static Future<void> initialize() async {
    bg.BackgroundGeolocation.onGeofence((bg.GeofenceEvent event) {
      if (event.action == 'ENTER') {
        NotificationService.triggerAlarm("App is Active: Entered Geofence");
      }
    });

    await bg.BackgroundGeolocation.ready(bg.Config(
      desiredAccuracy: bg.Config.DESIRED_ACCURACY_HIGH,
      distanceFilter: 10.0,
      stopOnTerminate: false,
      startOnBoot: true,
      debug: false,
      logLevel: bg.Config.LOG_LEVEL_OFF,
      notification: bg.Notification(
        title: "Geofence Service Active",
        text: "Monitoring your location for geofence alerts.",
      ),
      geofenceProximityRadius: 1000,
    ));
  }

  static Future<bool> addGeofence({
    required String identifier,
    required LatLng center,
    required double radius,
  }) async {
    await bg.BackgroundGeolocation.removeGeofence(_geofenceIdentifier);
    return bg.BackgroundGeolocation.addGeofence(bg.Geofence(
      identifier: identifier,
      radius: radius,
      latitude: center.latitude,
      longitude: center.longitude,
      notifyOnEntry: true,
      notifyOnExit: false,
      notifyOnDwell: false,
    ));
  }

  static Future<void> start() => bg.BackgroundGeolocation.start();
  static Future<void> stop() => bg.BackgroundGeolocation.stop();

  static void onLocation(Function(bg.Location) callback) {
    bg.BackgroundGeolocation.onLocation(callback);
  }

  static Future<bg.Location?> getCurrentPosition() {
    return bg.BackgroundGeolocation.getCurrentPosition(
      samples: 1,
      persist: true,
    );
  }
}
