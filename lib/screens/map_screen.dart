import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_animations/flutter_map_animations.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart'
    as bg;
import '../services/geolocation_service.dart';
import '../services/notification_service.dart';
import '../utils/prefs.dart';
import 'setup_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with TickerProviderStateMixin {
  late final AnimatedMapController _animatedMapController;
  LatLng? _currentPosition;
  CircleMarker? _geofenceCircle;
  LatLng? _targetPosition;

  @override
  void initState() {
    super.initState();
    _animatedMapController = AnimatedMapController(vsync: this);
    _loadDataAndSetupListeners();
  }

  Future<void> _loadDataAndSetupListeners() async {
    // Load saved data
    _targetPosition = await Prefs.getTargetLocation();
    final radius = await Prefs.getRadius();
    if (_targetPosition != null && radius != null) {
      _updateGeofenceCircle(_targetPosition!, radius);
    }

    // Setup listeners
    GeolocationService.onLocation((bg.Location location) {
      if (mounted) {
        setState(() {
          _currentPosition =
              LatLng(location.coords.latitude, location.coords.longitude);
        });
      }
    });

    // Get initial position
    final initialPos = await GeolocationService.getCurrentPosition();
    if (initialPos != null && mounted) {
      setState(() {
        _currentPosition = LatLng(
            initialPos.coords.latitude, initialPos.coords.longitude);
        _animatedMapController.mapController.move(_currentPosition!, 15.0);
      });
    }
  }

  void _updateGeofenceCircle(LatLng center, double radius) {
    setState(() {
      _geofenceCircle = CircleMarker(
        point: center,
        radius: radius,
        useRadiusInMeter: true,
        color: Colors.blue.withValues(alpha: .3),
        borderColor: Colors.blue,
        borderStrokeWidth: 2,
      );
    });
  }

  Future<void> _stopGeofencing() async {
    // Stop all background activity
    await GeolocationService.stop();
    // Set the flag to false
    await Prefs.setGeofenceActive(false);

    // Navigate back to the setup screen
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const SetupScreen()),
    );
  }

  @override
  void dispose() {
    _animatedMapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Geofence Active'),
        actions: [
          IconButton(
            icon: const Icon(Icons.stop_circle_outlined),
            onPressed: _stopGeofencing,
            tooltip: 'Stop Geofencing',
          ),
        ],
      ),
      body: FlutterMap(
        mapController: _animatedMapController.mapController,
        options: MapOptions(
          initialCenter: _currentPosition ?? _targetPosition ?? const LatLng(51.5, -0.09),
          initialZoom: 15.0,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
            subdomains: const ['a', 'b', 'c'],
          ),
          if (_geofenceCircle != null)
            CircleLayer(circles: [_geofenceCircle!]),
          if (_currentPosition != null)
            MarkerLayer(
              markers: [
                Marker(
                  width: 80.0,
                  height: 80.0,
                  point: _currentPosition!,
                  child: const Icon(Icons.my_location,
                      color: Colors.red, size: 40.0),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'recenter_btn',
            mini: true,
            onPressed: () {
              if (_currentPosition != null) {
                _animatedMapController.animateTo(
                  dest: _currentPosition!,
                  zoom: 15.0,
                );
              }
            },
            child: const Icon(Icons.my_location),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'dismiss_btn',
            onPressed: NotificationService.dismissAlarm,
            backgroundColor: Colors.red.shade700,
            child: const Icon(Icons.alarm_off),
          ),
        ],
      ),
    );
  }
}
