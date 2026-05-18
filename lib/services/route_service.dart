import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouteService {
  static const String apiKey =
      'Your api key here'; // Replace with your OpenRouteService API key

  /// Existing route polyline function
  static Future<List<LatLng>> getRouteCoordinates({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async {
    final url = Uri.parse(
      'https://api.openrouteservice.org/v2/directions/driving-car'
      '?api_key=$apiKey'
      '&start=$startLng,$startLat'
      '&end=$endLng,$endLat',
    );

    final response = await http.get(url);

    if (response.statusCode != 200) {
      return [];
    }

    final data = jsonDecode(response.body);

    final coordinates =
        data['features'][0]['geometry']['coordinates'];

    List<LatLng> routePoints = [];

    for (var point in coordinates) {
      routePoints.add(
        LatLng(
          point[1],
          point[0],
        ),
      );
    }

    return routePoints;
  }

  /// 🔥 INTELLIGENT ROUTE DATA (ETA + DISTANCE + TRAFFIC)
  Future<Map<String, dynamic>> getRouteData({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async {
    try {
      final url = Uri.parse(
        'https://api.openrouteservice.org/v2/directions/driving-car'
        '?api_key=$apiKey'
        '&start=$startLng,$startLat'
        '&end=$endLng,$endLat',
      );

      final response = await http.get(url);

      if (response.statusCode != 200) {
        return {
          'distanceKm': 9999.0,
          'durationMinutes': 9999.0,
          'trafficFactor': 1.0,
        };
      }

      final data = jsonDecode(response.body);

      final summary =
          data['features'][0]['properties']['summary'];

      final distanceMeters =
          (summary['distance'] ?? 0).toDouble();

      final durationSeconds =
          (summary['duration'] ?? 0).toDouble();

      final distanceKm =
          distanceMeters / 1000;

      final durationMinutes =
          durationSeconds / 60;

      /// 🚦 Traffic estimation (higher = more congestion)
      final trafficFactor =
          distanceMeters > 0
              ? durationSeconds / (distanceMeters / 1000)
              : 1.0;

      return {
        'distanceKm': distanceKm,
        'durationMinutes': durationMinutes,
        'trafficFactor': trafficFactor,
      };
    } catch (e) {
      print('Route data error: $e');

      return {
        'distanceKm': 9999.0,
        'durationMinutes': 9999.0,
        'trafficFactor': 1.0,
      };
    }
  }
}