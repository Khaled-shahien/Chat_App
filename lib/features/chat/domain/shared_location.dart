/// A point someone chose to share once. Mirrors `validLocation` in `firestore.rules`.
class SharedLocation {
  const SharedLocation({required this.lat, required this.lng, this.accuracy});

  final double lat;
  final double lng;

  /// Radius in metres the device is confident about; null when unknown.
  final double? accuracy;

  /// Parses a stored map; null when it is missing or out of range.
  static SharedLocation? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final lat = raw['lat'], lng = raw['lng'], acc = raw['accuracy'];
    if (lat is! num || lng is! num) return null;
    final l = SharedLocation(
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      accuracy: acc is num ? acc.toDouble() : null,
    );
    return LocationPolicy.isValid(l) ? l : null;
  }

  Map<String, Object> toMap() => {
    'lat': lat,
    'lng': lng,
    'accuracy': ?accuracy,
  };

  @override
  bool operator ==(Object other) =>
      other is SharedLocation &&
      other.lat == lat &&
      other.lng == lng &&
      other.accuracy == accuracy;

  @override
  int get hashCode => Object.hash(lat, lng, accuracy);
}

abstract final class LocationPolicy {
  static const maxAccuracy = 100000.0;
  static const preview = '📍 Location';

  static bool isValid(SharedLocation l) =>
      l.lat.isFinite &&
      l.lng.isFinite &&
      l.lat >= -90 &&
      l.lat <= 90 &&
      l.lng >= -180 &&
      l.lng <= 180 &&
      (l.accuracy == null || (l.accuracy! >= 0 && l.accuracy! <= maxAccuracy));

  /// Five decimals (about 1 m) is all a phone can measure; whole metres for accuracy.
  static SharedLocation normalize(double lat, double lng, double? accuracy) =>
      SharedLocation(
        lat: double.parse(lat.toStringAsFixed(5)),
        lng: double.parse(lng.toStringAsFixed(5)),
        accuracy: accuracy == null || !accuracy.isFinite || accuracy < 0
            ? null
            : accuracy.clamp(0, maxAccuracy).roundToDouble(),
      );

  /// `30.04442, 31.23571`
  static String coordinates(SharedLocation l) =>
      '${l.lat.toStringAsFixed(5)}, ${l.lng.toStringAsFixed(5)}';

  /// `±12 m`, `±1.5 km`
  static String accuracyLabel(double metres) => metres < 1000
      ? '±${metres.round()} m'
      : '±${(metres / 1000).toStringAsFixed(metres < 10000 ? 1 : 0)} km';

  /// Opens the point in the Google Maps app if installed, otherwise in the browser
  /// (Google's documented cross-platform Maps URL; no API key involved).
  static Uri mapsUrl(SharedLocation l) => Uri.https(
    'www.google.com',
    '/maps/search/',
    {'api': '1', 'query': '${l.lat},${l.lng}'},
  );
}
