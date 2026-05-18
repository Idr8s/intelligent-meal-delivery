import 'dart:math';

class EtaPredictionAlgorithm {

  // ─── Constants ────────────────────────────────────────────
  // Road networks are never straight lines.  Empirical studies
  // show urban road distance is typically 1.2–1.4× the crow-
  // flies Haversine distance.  A factor of 1.3 is a widely
  // used urban default.
  static const double _tortuosityFactor = 1.3;

  // Minimum ETA buffer (minutes) added to every trip to account
  // for traffic lights, turns, and handover time at the door.
  static const double _fixedBufferMinutes = 2.0;

  // ─── Haversine distance (km) ──────────────────────────────
  static double calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadius = 6371;

    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);

    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLng / 2) *
            sin(dLng / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
  }

  // ─── Time-of-day speed model ──────────────────────────────
  // Returns an expected urban delivery speed (km/h) based on
  // the current local hour.  Rush-hour windows (7-9 h and
  // 17-19 h) reduce speed; late-night windows increase it.
  // Falls back to a neutral 30 km/h for all other hours.
  static double _speedForCurrentHour() {
    final hour = DateTime.now().hour;

    if (hour >= 7  && hour < 9)  return 18.0; // morning rush
    if (hour >= 17 && hour < 19) return 18.0; // evening rush
    if (hour >= 12 && hour < 14) return 22.0; // lunch surge
    if (hour >= 22 || hour < 6)  return 40.0; // late night / early morning
    return 30.0;                               // normal hours
  }

  // ─── ETA prediction ───────────────────────────────────────
  // Steps:
  //   1. Haversine straight-line distance
  //   2. ×tortuosityFactor  → realistic road distance
  //   3. ÷ time-of-day speed → travel time in hours
  //   4. ×60                → minutes
  //   5. + fixedBuffer      → accounts for stops / handover
  //
  // speedKmPerHour is kept as an override so callers that
  // already have a real road speed (e.g. from ORS) can pass it
  // in; pass null to use the time-of-day model.
  static double calculateETA({
    required double currentLat,
    required double currentLng,
    required double targetLat,
    required double targetLng,
    double? speedKmPerHour,
  }) {
    final straightLineKm = calculateDistance(
      currentLat, currentLng,
      targetLat,  targetLng,
    );

    // Apply tortuosity to estimate road distance.
    final roadDistanceKm = straightLineKm * _tortuosityFactor;

    // Use caller-supplied speed or derive from time of day.
    final speed = speedKmPerHour ?? _speedForCurrentHour();

    final travelMinutes = (roadDistanceKm / speed) * 60;

    return travelMinutes + _fixedBufferMinutes;
  }

  // ─── Utility ──────────────────────────────────────────────
  static double _toRadians(double degree) => degree * pi / 180;
}