import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../algorithms/eta_prediction_algorithm.dart';
import '../models/cart_item.dart';
import '../models/order_model.dart';
import 'route_service.dart';

class OrderService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ======================================================
  // INTELLIGENT RIDER ASSIGNMENT
  // Uses Haversine distance (accurate great-circle km) as
  // a fast pre-filter to pick the nearest idle rider.
  //
  // Previously this used a raw Euclidean distance in degree-
  // space, which over-weights longitude differences at higher
  // latitudes (a 1° longitude gap shrinks as you move away
  // from the equator).  Haversine fixes that correctly.
  // ======================================================
  Future<String?> _intelligentRiderAssignment(
    String restaurantId, {
    Function(String)? onStatusUpdate,
  }) async {
    onStatusUpdate?.call('Fetching restaurant location…');

    final restDoc =
        await _db.collection('restaurants').doc(restaurantId).get();

    if (!restDoc.exists) {
      onStatusUpdate?.call('Restaurant not found.');
      return null;
    }

    final restLat = (restDoc['lat'] ?? 0.0).toDouble();
    final restLng = (restDoc['lng'] ?? 0.0).toDouble();

    onStatusUpdate?.call('Searching for available riders…');

    final availableRiders = await _db
        .collection('riders')
        .where('status', isEqualTo: 'idle')
        .get();

    if (availableRiders.docs.isEmpty) {
      onStatusUpdate?.call('No riders available right now.');
      return null;
    }

    onStatusUpdate?.call('Analysing rider proximity…');

    String? bestRiderId;
    double closestDistanceKm = double.infinity;

    for (final doc in availableRiders.docs) {
      final riderLat = (doc['lat'] ?? 0.0).toDouble();
      final riderLng = (doc['lng'] ?? 0.0).toDouble();

      // Haversine gives true surface distance in km,
      // correctly accounting for latitude compression.
      final distanceKm = EtaPredictionAlgorithm.calculateDistance(
        riderLat, riderLng,
        restLat,  restLng,
      );

      if (distanceKm < closestDistanceKm) {
        closestDistanceKm = distanceKm;
        bestRiderId = doc.id;
      }
    }

    if (bestRiderId != null) {
      onStatusUpdate?.call('Optimal rider selected — locking assignment…');
      await _db.collection('riders').doc(bestRiderId).update({
        'status': 'busy',
      });
      onStatusUpdate?.call('Rider accepted the order!');
    }

    return bestRiderId;
  }

  // ======================================================
  // DEPLOY ORDER  (FIX: accepts customer location + callback)
  // ======================================================
  Future<String> deployOrder(
    String customerId,
    String restaurantId,
    List<CartItem> cartItems,
    double total, {
    /// Real GPS coordinates of the customer's location.
    /// Pass null to auto-derive a demo position near the restaurant
    /// (approx 400 m north-east offset) so the map is always coherent.
    double? customerLat,
    double? customerLng,

    /// Live status callback — wire to DeliveryStateService.updateStatus
    Function(String)? onStatusUpdate,
  }) async {
    final structuredItems = cartItems.map((e) => {
      'mealId':   e.meal.id,
      'name':     e.meal.name,
      'quantity': e.quantity,
      'price':    e.meal.price,
    }).toList();

    onStatusUpdate?.call('Creating order…');

    // Fetch restaurant coords early so we can derive the demo customer
    // position when real GPS is not provided.
    final restDoc =
        await _db.collection('restaurants').doc(restaurantId).get();
    final restLat = (restDoc.data()?['lat'] ?? 52.5185).toDouble();
    final restLng = (restDoc.data()?['lng'] ?? 5.4714).toDouble();

    // When no real GPS is supplied, place the demo customer ~400 m
    // north-east of the restaurant so the route is short and coherent.
    final resolvedCustomerLat = customerLat ?? (restLat + 0.004);
    final resolvedCustomerLng = customerLng ?? (restLng + 0.006);

    final orderRef = await _db.collection('orders').add({
      'customerId':   customerId,
      'restaurantId': restaurantId,
      'items':        structuredItems,
      'totalAmount':  total,
      'status':       OrderStatus.preparing,
      'riderId':      '',
      'customerLat':  resolvedCustomerLat,
      'customerLng':  resolvedCustomerLng,
      'timestamp':    FieldValue.serverTimestamp(),
    });

    final riderId = await _intelligentRiderAssignment(
      restaurantId,
      onStatusUpdate: onStatusUpdate,
    );

    if (riderId != null) {
      await orderRef.update({
        'riderId':       riderId,
        'status':        OrderStatus.accepted,
        'restaurantLat': restLat,
        'restaurantLng': restLng,
      });

      onStatusUpdate?.call('Rider is heading to the kitchen…');

      _simulateDelivery(
        riderId:     riderId,
        orderId:     orderRef.id,
        restLat:     restLat,
        restLng:     restLng,
        customerLat: resolvedCustomerLat,
        customerLng: resolvedCustomerLng,
      );
    }

    return orderRef.id;
  }

  // ======================================================
  // FULL DELIVERY SIMULATION
  //
  // Lifecycle:
  //   accepted → dispatched
  //     Phase 1: rider current pos → restaurant  (picking up food)
  //   → picked_up (at restaurant)
  //     Phase 2: restaurant → customer           (delivering food)
  //   → en_route (75% of phase 2) → reached → delivered
  //     Phase 3: customer → restaurant           (rider return journey)
  //   → rider idle
  //
  // Previously Phase 1 was missing — the route was computed from
  // restaurant→customer and mislabelled "rider→restaurant", which
  // meant the rider appeared to start at the restaurant rather than
  // their actual position, and the return journey was never simulated.
  // ======================================================
  void _simulateDelivery({
    required String riderId,
    required String orderId,
    required double restLat,
    required double restLng,
    required double customerLat,
    required double customerLng,
  }) async {
    // Read rider's current GPS position to use as Phase 1 start.
    final riderDoc = await _db.collection('riders').doc(riderId).get();
    final riderStartLat = (riderDoc.data()?['lat'] ?? restLat).toDouble();
    final riderStartLng = (riderDoc.data()?['lng'] ?? restLng).toDouble();

    // ── Phase 1: rider → restaurant (food pick-up) ───────
    final toRestaurant = await RouteService.getRouteCoordinates(
      startLat: riderStartLat,
      startLng: riderStartLng,
      endLat:   restLat,
      endLng:   restLng,
    );

    // ── Phase 2: restaurant → customer (delivery) ────────
    final toCustomer = await RouteService.getRouteCoordinates(
      startLat: restLat,
      startLng: restLng,
      endLat:   customerLat,
      endLng:   customerLng,
    );

    // Fallback: if routes are unavailable skip straight to delivered.
    if (toRestaurant.isEmpty && toCustomer.isEmpty) {
      await _db.collection('orders').doc(orderId).update({
        'status':      OrderStatus.delivered,
        'deliveredAt': FieldValue.serverTimestamp(),
      });
      await _db.collection('riders').doc(riderId).update({'status': 'idle'});
      return;
    }

    // ── helper: drive a list of waypoints at 500 ms per step ──
    Future<void> driveRoute(List<LatLng> points) async {
      int i = 0;
      final completer = Completer<void>();
      Timer.periodic(const Duration(milliseconds: 500), (t) async {
        if (i >= points.length) {
          t.cancel();
          completer.complete();
          return;
        }
        final p = points[i++];
        await _db.collection('riders').doc(riderId).update({
          'lat': p.latitude,
          'lng': p.longitude,
        });
      });
      await completer.future;
    }

    // ── Phase 1 ───────────────────────────────────────────
    await _db.collection('orders').doc(orderId).update({
      'status': OrderStatus.dispatched,
    });

    if (toRestaurant.isNotEmpty) await driveRoute(toRestaurant);

    // Rider has arrived at the restaurant — food picked up.
    await _db.collection('orders').doc(orderId).update({
      'status': OrderStatus.pickedUp,
    });

    // ── Phase 2 ───────────────────────────────────────────
    if (toCustomer.isNotEmpty) {
      final enRouteTrigger = (toCustomer.length * 0.75).floor();
      int i = 0;
      bool enRouteEmitted = false;
      final completer = Completer<void>();

      Timer.periodic(const Duration(milliseconds: 500), (t) async {
        if (i >= toCustomer.length) {
          t.cancel();
          completer.complete();
          return;
        }
        final p = toCustomer[i++];
        await _db.collection('riders').doc(riderId).update({
          'lat': p.latitude,
          'lng': p.longitude,
        });
        if (!enRouteEmitted && i >= enRouteTrigger) {
          enRouteEmitted = true;
          await _db.collection('orders').doc(orderId).update({
            'status': OrderStatus.enRoute,
          });
        }
      });

      await completer.future;
    }

    // Rider reached the customer's door.
    await _db.collection('orders').doc(orderId).update({
      'status': OrderStatus.reached,
    });

    // Simulate handover (3 s), then mark delivered.
    await Future.delayed(const Duration(seconds: 3));

    await _db.collection('orders').doc(orderId).update({
      'status':      OrderStatus.delivered,
      'deliveredAt': FieldValue.serverTimestamp(),
    });

    // ── Phase 3: customer → restaurant (rider return) ────
    // Added: previously the rider stayed at the customer's location
    // after delivery instead of returning to base.
    final toBase = await RouteService.getRouteCoordinates(
      startLat: customerLat,
      startLng: customerLng,
      endLat:   restLat,
      endLng:   restLng,
    );

    if (toBase.isNotEmpty) await driveRoute(toBase);

    // Rider is free again at the restaurant/base.
    await _db.collection('riders').doc(riderId).update({
      'status': 'idle',
      'lat': restLat,
      'lng': restLng,
    });
  }

  // ======================================================
  // RIDER RESET — called every startup
  // Frees riders stuck as busy from a killed simulation.
  // ======================================================
  Future<void> _resetRidersToIdle() async {
    final riders = await _db.collection('riders').get();
    for (final doc in riders.docs) {
      await doc.reference.update({'status': 'idle', 'isOnline': true});
    }
  }

  // ======================================================
  // DEMO DATA SEEDING
  // ======================================================
  Future<void> seedSystemMockDatabase() async {
    // Always reset riders first — handles the case where the app
    // was killed mid-delivery and riders are stuck as busy.
    await _resetRidersToIdle();

    final restCheck =
        await _db.collection('restaurants').limit(1).get();
    if (restCheck.docs.isNotEmpty) return;

    final resA = await _db.collection('restaurants').add({
      'name':    'Metropolitan Gourmet Burger',
      'cuisine': 'American Burgers & Fries',
      'lat':     52.5185,
      'lng':     5.4714,
    });

    final resB = await _db.collection('restaurants').add({
      'name':    'Pizzeria da Luigi',
      'cuisine': 'Italian Pizza',
      'lat':     52.5205,
      'lng':     5.4750,
    });

    await _db.collection('meals').add({
      'restaurantId': resA.id,
      'name':         'Classic Burger',
      'description':  'Premium grilled burger',
      'price':        14.99,
      'rating':       4.8,
      'category':     'Fast Food',
    });

    await _db.collection('meals').add({
      'restaurantId': resB.id,
      'name':         'Truffle Pizza',
      'description':  'Italian artisan pizza',
      'price':        19.99,
      'rating':       4.9,
      'category':     'Dinner',
    });

    // FIX: seed includes both 'status' AND 'isOnline' so both
    // OrderService (queries status==idle) and RiderSelectionService
    // (queries isOnline==true) work correctly.
    for (final r in [
      {
        'id':       'rider_alpha',
        'name':     'Rider Alpha',
        'lat':      52.5185,
        'lng':      5.4714,
        'latitude': 52.5185,
        'longitude':5.4714,
        'status':   'idle',
        'isOnline': true,
        'rating':   4.8,
        'activeOrders': 0,
      },
      {
        'id':       'rider_beta',
        'name':     'Rider Beta',
        'lat':      52.5190,
        'lng':      5.4720,
        'latitude': 52.5190,
        'longitude':5.4720,
        'status':   'idle',
        'isOnline': true,
        'rating':   4.6,
        'activeOrders': 0,
      },
    ]) {
      final id = r.remove('id') as String;
      await _db.collection('riders').doc(id).set(r);
    }
  }
}
