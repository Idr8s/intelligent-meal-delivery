import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../models/order_model.dart';
import 'route_service.dart';

// ============================================================
// RIDER SIMULATOR SERVICE
//
// FIX: now accepts real start/end coordinates so the
// simulated route matches the actual order geography.
// Also drives full order status milestones.
// ============================================================
class RiderSimulatorService {
  Timer? _timer;
  int _currentIndex = 0;
  List<LatLng> _routePoints = [];

  // For the standalone map-screen demo mode
  Future<void> startSimulation(
    String riderId, {
    double startLat = 52.5185,
    double startLng = 5.4714,
    double endLat   = 52.5205,
    double endLng   = 5.4750,
    String? orderId,
  }) async {
    _timer?.cancel();
    _currentIndex = 0;

    _routePoints = await RouteService.getRouteCoordinates(
      startLat: startLat,
      startLng: startLng,
      endLat:   endLat,
      endLng:   endLng,
    );

    final db  = FirebaseFirestore.instance;
    final mid = (_routePoints.length * 0.5).floor();
    final q75 = (_routePoints.length * 0.75).floor();

    bool pickedEmitted  = false;
    bool enRouteEmitted = false;

    _timer = Timer.periodic(const Duration(milliseconds: 500), (t) async {
      if (_currentIndex >= _routePoints.length) {
        t.cancel();

        if (orderId != null) {
          await db.collection('orders').doc(orderId).update({
            'status': OrderStatus.reached,
          });

          await Future.delayed(const Duration(seconds: 3));

          await db.collection('orders').doc(orderId).update({
            'status':      OrderStatus.delivered,
            'deliveredAt': FieldValue.serverTimestamp(),
          });

          await db.collection('riders').doc(riderId).update({'status': 'idle'});
        }
        return;
      }

      final point = _routePoints[_currentIndex];

      await db.collection('riders').doc(riderId).update({
        'lat': point.latitude,
        'lng': point.longitude,
      });

      if (orderId != null) {
        if (!pickedEmitted && _currentIndex >= mid) {
          pickedEmitted = true;
          await db.collection('orders').doc(orderId).update({
            'status': OrderStatus.pickedUp,
          });
        }
        if (!enRouteEmitted && _currentIndex >= q75) {
          enRouteEmitted = true;
          await db.collection('orders').doc(orderId).update({
            'status': OrderStatus.enRoute,
          });
        }
      }

      _currentIndex++;
    });
  }

  void stopSimulation() => _timer?.cancel();
}
