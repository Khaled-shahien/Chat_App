import 'shared_location.dart';

/// Outcome of asking the device for its current position.
sealed class LocationFix {
  const LocationFix();
}

class LocationFound extends LocationFix {
  const LocationFound(this.location);
  final SharedLocation location;
}

/// Location services are switched off for the whole device.
class LocationServiceOff extends LocationFix {
  const LocationServiceOff();
}

/// The user refused this time; asking again is allowed.
class LocationDenied extends LocationFix {
  const LocationDenied();
}

/// The user refused permanently; only the system settings can change it.
class LocationDeniedForever extends LocationFix {
  const LocationDeniedForever();
}

/// No fix in time, or the platform failed.
class LocationUnavailable extends LocationFix {
  const LocationUnavailable();
}

/// The device's position, asked for only when the user chooses to share it.
abstract interface class LocationSource {
  /// Asks for "while using the app" permission if needed, then one fresh fix.
  Future<LocationFix> current();

  Future<void> openLocationSettings();
  Future<void> openAppSettings();
}
