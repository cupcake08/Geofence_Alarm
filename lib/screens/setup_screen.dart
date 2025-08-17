import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_animations/flutter_map_animations.dart';
import 'package:latlong2/latlong.dart';
import '../services/geolocation_service.dart';
import '../utils/prefs.dart';
import 'map_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _coordsController = TextEditingController();
  late final AnimatedMapController _animatedMapController;
  Timer? _debounce;

  // --- State Management with ValueNotifiers ---
  final ValueNotifier<LatLng?> _confirmedCoordinates = ValueNotifier(null);
  final ValueNotifier<bool> _isStartingGeofence = ValueNotifier(false);
  final ValueNotifier<double> _currentRadius = ValueNotifier(500.0);

  @override
  void initState() {
    super.initState();
    _animatedMapController = AnimatedMapController(vsync: this);
    _checkClipboardOnLoad();
  }

  @override
  void dispose() {
    _coordsController.dispose();
    _animatedMapController.dispose();
    _confirmedCoordinates.dispose();
    _isStartingGeofence.dispose();
    _currentRadius.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // --- Clipboard Logic ---
  bool _isCoordinateString(String text) {
    final pattern = RegExp(r'^\s*-?\d{1,3}(\.\d+)?\s*,\s*-?\d{1,3}(\.\d+)?\s*$');
    return pattern.hasMatch(text);
  }

  Future<void> _checkClipboardOnLoad() async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clipboardData?.text;
    if (text != null && _isCoordinateString(text)) {
      _coordsController.text = text;
    }
  }

  Future<void> _pasteFromClipboard() async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clipboardData?.text;
    if (text != null) {
      _coordsController.text = text;
    }
  }
  // --- End Clipboard Logic ---

  double _calculateZoom(double radiusInMeters) {
    double radiusScale = radiusInMeters / 256;
    double zoomLevel = 16 - log(radiusScale) / log(2);
    return zoomLevel.clamp(2, 18);
  }

  double _valueToRadius(double value) {
    int v = value.round();
    if (v <= 9) return (v + 1) * 100.0;
    return (v - 9 + 1) * 1000.0;
  }

  double _radiusToValue(double radius) {
    if (radius <= 1000) return (radius / 100.0) - 1;
    return (radius / 1000.0) - 1 + 9;
  }

  String _formatRadiusLabel(double radius) {
    if (radius < 1000) return "${radius.toInt()} meters";
    return "${(radius / 1000).toStringAsFixed(1)} km";
  }

  void _confirmCoordinates() {
    if (_formKey.currentState!.validate()) {
      final parts = _coordsController.text.split(',');
      final lat = double.parse(parts[0].trim());
      final lon = double.parse(parts[1].trim());
      _confirmedCoordinates.value = LatLng(lat, lon);
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _startGeofencing() async {
    if (_confirmedCoordinates.value == null) {
       ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please confirm a location first.')),
      );
      return;
    }

    _isStartingGeofence.value = true;

    final currentBgLocation = await GeolocationService.getCurrentPosition();
    if (currentBgLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not get current location. Please try again.')),
      );
      _isStartingGeofence.value = false;
      return;
    }

    final currentPosition = LatLng(
      currentBgLocation.coords.latitude,
      currentBgLocation.coords.longitude,
    );

    final distanceInMeters = const Distance()(currentPosition, _confirmedCoordinates.value!);

    if (distanceInMeters <= _currentRadius.value) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You are already inside the destination area.'),
          backgroundColor: Colors.orange,
        ),
      );
      _isStartingGeofence.value = false;
      return;
    }

    await Prefs.setTargetLocation(_confirmedCoordinates.value!);
    await Prefs.setRadius(_currentRadius.value);
    await Prefs.setGeofenceActive(true);

    await GeolocationService.initialize();
    await GeolocationService.addGeofence(
      identifier: 'my_geofence',
      center: _confirmedCoordinates.value!,
      radius: _currentRadius.value,
    );
    await GeolocationService.start();

    _isStartingGeofence.value = false;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const MapScreen()),
    );
  }

  Widget _buildCoordinateInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _coordsController,
          decoration: InputDecoration(
            labelText: 'Latitude, Longitude',
            hintText: 'e.g., 12.9716, 77.5946',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.gps_fixed),
            suffixIcon: IconButton(
              icon: const Icon(Icons.content_paste),
              onPressed: _pasteFromClipboard,
              tooltip: 'Paste from Clipboard',
            ),
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          validator: (value) {
            if (value == null || value.isEmpty) return 'Please enter coordinates';
            final parts = value.split(',');
            if (parts.length != 2) return 'Use a comma to separate values';
            final lat = double.tryParse(parts[0].trim());
            final lon = double.tryParse(parts[1].trim());
            if (lat == null || lon == null) return 'Invalid number format';
            if (lat < -90 || lat > 90) return 'Invalid latitude (-90 to 90)';
            if (lon < -180 || lon > 180) return 'Invalid longitude (-180 to 180)';
            return null;
          },
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Confirm Location'),
          onPressed: _confirmCoordinates,
        ),
      ],
    );
  }

  Widget _buildCoordinatesDisplay(LatLng coordinates) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              'Destination: ${coordinates.latitude.toStringAsFixed(4)}, ${coordinates.longitude.toStringAsFixed(4)}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              _confirmedCoordinates.value = null;
            },
            tooltip: 'Edit Coordinates',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LOCATION ALARM'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                '1. Set Your Destination',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              ValueListenableBuilder<LatLng?>(
                valueListenable: _confirmedCoordinates,
                builder: (context, coordinates, child) {
                  return coordinates == null
                      ? _buildCoordinateInput()
                      : _buildCoordinatesDisplay(coordinates);
                },
              ),
              ValueListenableBuilder<LatLng?>(
                valueListenable: _confirmedCoordinates,
                builder: (context, coordinates, child) {
                  if (coordinates == null) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 24),
                      Text(
                        '2. Define Alarm Radius',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12.0),
                        child: SizedBox(
                          height: 250,
                          child: FlutterMap(
                            mapController: _animatedMapController.mapController,
                            options: MapOptions(
                              initialCenter: coordinates,
                              initialZoom: _calculateZoom(_currentRadius.value),
                              onMapReady: () {
                                _animatedMapController.animateTo(
                                  dest: coordinates,
                                  zoom: _calculateZoom(_currentRadius.value),
                                );
                              },
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                                subdomains: const ['a', 'b', 'c'],
                              ),
                              ValueListenableBuilder<double>(
                                valueListenable: _currentRadius,
                                builder: (context, radius, child) {
                                  return CircleLayer(
                                    circles: [
                                      CircleMarker(
                                        point: coordinates,
                                        radius: radius,
                                        useRadiusInMeter: true,
                                        color: Colors.blue.withValues(alpha: .3),
                                        borderColor: Colors.blue,
                                        borderStrokeWidth: 2,
                                      )
                                    ],
                                  );
                                }
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .05),
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        child: ValueListenableBuilder<double>(
                          valueListenable: _currentRadius,
                          builder: (context, radius, child) {
                            return Column(
                              children: [
                                Text(
                                  'Radius: ${_formatRadiusLabel(radius)}',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                Slider(
                                  value: _radiusToValue(radius),
                                  min: 0,
                                  max: 18,
                                  divisions: 18,
                                  label: _formatRadiusLabel(radius),
                                  activeColor: Colors.blue.shade300,
                                  inactiveColor: Colors.grey.shade700,
                                  onChanged: (double value) {
                                    _currentRadius.value = _valueToRadius(value);
                                    if (_debounce?.isActive ?? false) _debounce!.cancel();
                                    _debounce = Timer(const Duration(milliseconds: 250), () {
                                      _animatedMapController.animateTo(
                                        zoom: _calculateZoom(_currentRadius.value),
                                      );
                                    });
                                  },
                                ),
                              ],
                            );
                          }
                        ),
                      ),
                      const SizedBox(height: 24),
                      // --- More Appealing Final Button ---
                      ValueListenableBuilder<bool>(
                        valueListenable: _isStartingGeofence,
                        builder: (context, isLoading, child) {
                          return Container(
                            decoration: BoxDecoration(
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.blue.withValues(alpha: .4),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                              gradient: const LinearGradient(
                                colors: [Colors.blue, Colors.lightBlueAccent],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ElevatedButton.icon(
                              icon: isLoading
                                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.alarm_add, color: Colors.white),
                              label: const Text('Set Alarm', style: TextStyle(color: Colors.white)),
                              onPressed: isLoading ? null : _startGeofencing,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          );
                        }
                      ),
                    ],
                  );
                }
              ),
            ],
          ),
        ),
      ),
    );
  }
}
