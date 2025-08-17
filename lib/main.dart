import 'package:flutter/material.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart'
    as bg;
import 'screens/setup_screen.dart';
import 'screens/map_screen.dart';
import 'services/notification_service.dart';
import 'utils/prefs.dart';

/// Main function of the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize services
  await NotificationService.initialize();
  bg.BackgroundGeolocation.registerHeadlessTask(headlessTask);

  // Check if a geofence is already active
  final bool isGeofenceActive = await Prefs.isGeofenceActive();

  runApp(GeofenceApp(isGeofenceActive: isGeofenceActive));
}

/// This function is called in the background when a geofence event occurs.
@pragma('vm:entry-point')
void headlessTask(bg.HeadlessEvent headlessEvent) async {
  if (headlessEvent is bg.GeofenceEvent) {
    if ((headlessEvent as bg.GeofenceEvent).action == 'ENTER') {
      NotificationService.triggerAlarm("Headless Task: Entered Geofence");
    }
  }
}

class GeofenceApp extends StatelessWidget {
  final bool isGeofenceActive;
  const GeofenceApp({super.key, required this.isGeofenceActive});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geofence Alarm',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
      ),
      // If a geofence is active, go to MapScreen, otherwise go to SetupScreen
      home: isGeofenceActive ? const MapScreen() : const SetupScreen(),
    );
  }
}
