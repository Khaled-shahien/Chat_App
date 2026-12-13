import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/location_source.dart';
import '../domain/shared_location.dart';

class DeviceLocationSource implements LocationSource {
  static const _timeLimit = Duration(seconds: 20);

  @override
  Future<LocationFix> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationServiceOff();
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      switch (permission) {
        case LocationPermission.denied:
          return const LocationDenied();
        case LocationPermission.deniedForever:
          return const LocationDeniedForever();
        case LocationPermission.whileInUse:
        case LocationPermission.always:
        case LocationPermission.unableToDetermine:
          break;
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: defaultTargetPlatform == TargetPlatform.android
            // The platform LocationManager, not Google Play services: the fused provider
            // asks the user to opt in to Google's "Location Accuracy" (sending Wi-Fi and
            // sensor data to Google) and fails if they decline, even with GPS on.
            ? AndroidSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: _timeLimit,
                forceLocationManager: true,
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: _timeLimit,
              ),
      );
      return LocationFound(
        LocationPolicy.normalize(p.latitude, p.longitude, p.accuracy),
      );
    } on LocationServiceDisabledException {
      return const LocationServiceOff();
    } on PermissionDeniedException {
      return const LocationDenied();
    } catch (_) {
      return const LocationUnavailable();
    }
  }

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();
}
