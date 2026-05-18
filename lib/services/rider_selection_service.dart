import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'route_service.dart';

// ============================================================
// RIDER SELECTION SERVICE — Intelligent scoring engine
//
// Scoring approach: min-max normalise each metric across the
// candidate set before weighting, so that km and minutes are
// on the same 0-1 scale and weights are truly proportional.
//
// Score formula (lower = better):
//   score = distNorm  × 0.40
//           + etaNorm × 0.35
//           + trafficNorm × 0.15
//           − ratingNorm  × 0.10   ← bonus for quality
//           + workloadPenalty       ← flat penalty per active order
//           + tieBreaker
// ============================================================
class RiderSelectionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final RouteService _routeService = RouteService();

  Future<Map<String, dynamic>?> findBestRider({
    required double restaurantLat,
    required double restaurantLng,
    Function(String message)? onStatusUpdate,

    /// 🧪 TEST MODE — shifts restaurant coords to stress-test scoring
    bool testMode = false,
  }) async {
    try {
      onStatusUpdate?.call('Searching available riders…');

      final adjustedLat = restaurantLat + (testMode ? 0.05 : 0.0);
      final adjustedLng = restaurantLng + (testMode ? 0.05 : 0.0);

      final snapshot = await _firestore
          .collection('riders')
          .where('status', isEqualTo: 'idle')
          .get();

      if (snapshot.docs.isEmpty) {
        onStatusUpdate?.call('No riders available right now.');
        return null;
      }

      onStatusUpdate?.call('Analysing rider locations…');

      // ── Step 1: collect raw metrics for every valid rider ──
      final List<Map<String, dynamic>> candidates = [];

      for (final doc in snapshot.docs) {
        final rider = doc.data();

        final riderLat = (rider['lat'] as num?)?.toDouble();
        final riderLng = (rider['lng'] as num?)?.toDouble();
        if (riderLat == null || riderLng == null) continue;

        onStatusUpdate?.call('Calculating optimal routes…');

        final routeData = await _routeService.getRouteData(
          startLat: riderLat,
          startLng: riderLng,
          endLat:   adjustedLat,
          endLng:   adjustedLng,
        );

        final etaMinutes    = (routeData['durationMinutes'] ?? 9999).toDouble();
        final distanceKm    = (routeData['distanceKm']      ?? 9999).toDouble();
        final trafficFactor = (routeData['trafficFactor']   ?? 1.0).toDouble();
        final activeOrders  = (rider['activeOrders']        ?? 0)   as int;
        final rating        = (rider['rating']              ?? 3.0).toDouble();

        candidates.add({
          'riderId':       doc.id,
          'etaMinutes':    etaMinutes,
          'distanceKm':    distanceKm,
          'trafficFactor': trafficFactor,
          'activeOrders':  activeOrders,
          'rating':        rating.clamp(1.0, 5.0),
          'riderData':     rider,
        });
      }

      if (candidates.isEmpty) {
        onStatusUpdate?.call('No valid rider routes found.');
        return null;
      }

      // ── Step 2: compute per-metric min/max for normalisation ──
      double minDist    = double.infinity, maxDist    = 0;
      double minEta     = double.infinity, maxEta     = 0;
      double minTraffic = double.infinity, maxTraffic = 0;

      for (final c in candidates) {
        final d = c['distanceKm']    as double;
        final e = c['etaMinutes']    as double;
        final t = c['trafficFactor'] as double;

        if (d < minDist)    minDist    = d;
        if (d > maxDist)    maxDist    = d;
        if (e < minEta)     minEta     = e;
        if (e > maxEta)     maxEta     = e;
        if (t < minTraffic) minTraffic = t;
        if (t > maxTraffic) maxTraffic = t;
      }

      // ── Step 3: score each candidate ──────────────────────
      // Min-max helper: returns 0 when all values are equal
      // (avoids division by zero and treats a single candidate
      // as perfectly scored on that metric).
      double norm(double v, double lo, double hi) =>
          (hi == lo) ? 0.0 : (v - lo) / (hi - lo);

      final List<Map<String, dynamic>> scored = [];

      for (final c in candidates) {
        final distNorm    = norm(c['distanceKm'],    minDist,    maxDist);
        final etaNorm     = norm(c['etaMinutes'],    minEta,     maxEta);
        final trafficNorm = norm(c['trafficFactor'], minTraffic, maxTraffic);

        // Rating: normalise 1-5 → 0-1; higher rating = lower score.
        final ratingNorm = ((c['rating'] as double) - 1.0) / 4.0;

        // Flat penalty per active order, capped at 3 orders.
        final workloadPenalty = (c['activeOrders'] as int).clamp(0, 3) * 0.10;

        // Tiny deterministic tie-breaker (< 0.001 impact).
        final tieBreaker = ((c['riderId'] as String).hashCode.abs() % 100) / 100000.0;

        // Composite score — all terms now live on a 0-1 scale.
        final score =
            (distNorm    * 0.40) +
            (etaNorm     * 0.35) +
            (trafficNorm * 0.15) -
            (ratingNorm  * 0.10) +
            workloadPenalty      +
            tieBreaker;

        scored.add({
          ...c,
          'score':          score,
          'distNorm':       distNorm,
          'etaNorm':        etaNorm,
          'trafficNorm':    trafficNorm,
          'ratingNorm':     ratingNorm,
          'workloadPenalty':workloadPenalty,
        });
      }

      onStatusUpdate?.call('Comparing rider efficiency…');
      scored.sort((a, b) => (a['score'] as double).compareTo(b['score'] as double));

      final best = scored.first;
      onStatusUpdate?.call('Best rider selected ✓');
      return best;
    } catch (e) {
      onStatusUpdate?.call('Error selecting rider: $e');
      debugPrint('RiderSelectionService error: $e');
      return null;
    }
  }
}
