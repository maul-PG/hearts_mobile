import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationService {
  // Strategic Fallback coordinates: M Bloc Space, South Jakarta (FR-25)
  static const double defaultLat = -6.2432;
  static const double defaultLng = 106.7978;

  /// Gets current device coordinates, with automatic fallback if permission is denied or in emulator
  static Future<LatLng> getCurrentPosition() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LatLng(defaultLat, defaultLng);
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return const LatLng(defaultLat, defaultLng);
        }
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 4),
      );

      return LatLng(position.latitude, position.longitude);
    } catch (_) {
      return const LatLng(defaultLat, defaultLng);
    }
  }

  /// Calculates the Haversine distance between two coordinates in kilometers (rounded to 2 decimal places)
  static double calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double r = 6371.0; // Earth radius in km
    final double dLat = _degToRad(lat2 - lat1);
    final double dLon = _degToRad(lon2 - lon1);

    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    final double distance = r * c;

    return (distance * 100).round() / 100.0;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
