import 'dart:async';
import 'dart:collection';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../algorithms/eta_prediction_algorithm.dart';
import '../models/order_model.dart';

// ============================================================
// MAP TRACKING SCREEN  —  v3 fixes
//
//   1. Static position cache — survives screen pop/push
//   2. Animation queue — no dropped updates, no restart spam
//   3. Order status banner derived from Firestore stream
//   4. Customer + restaurant coords read from order doc
//   5. Camera moved via _mapController.move() after first seed
//      so the map doesn't stay locked at (0,0) / grey tiles
//   6. Order doc observed via .snapshots() not .get() so the
//      stream keeps firing after the rider stops moving
// ============================================================
class MapTrackingScreen extends StatefulWidget {
  final String riderId;
  final String orderId;

  const MapTrackingScreen({
    super.key,
    required this.riderId,
    required this.orderId,
  });

  @override
  State<MapTrackingScreen> createState() => _MapTrackingScreenState();
}

class _MapTrackingScreenState extends State<MapTrackingScreen>
    with SingleTickerProviderStateMixin {
  // ── FIX 1: static position cache keyed by riderId ─────────
  static final Map<String, LatLng> _positionCache = {};

  final MapController _mapController = MapController();

  late final AnimationController _animCtrl;

  // ── FIX 2: animation queue ─────────────────────────────────
  final Queue<LatLng> _queue = Queue();
  bool _animating = false;

  // ── All positions sourced from Firestore ───────────────────
  // _defaultPos is only used as FlutterMap's required initialCenter.
  // The camera is immediately moved via _mapController.move() on the
  // first snapshot so the user never actually sees (0,0).
  static const LatLng _defaultPos = LatLng(0, 0);
  late LatLng _currentPos;
  LatLng? _customerPos;
  LatLng? _restaurantPos;

  bool _posSeeded = false;

  // ── Tile loading skeleton ──────────────────────────────
  // True until onMapReady fires + tiles have had time to render.
  // While true, an animated overlay hides the blank grey tile background.
  bool _mapTilesLoaded = false;

  @override
  void initState() {
    super.initState();
    _currentPos = _positionCache[widget.riderId] ?? _defaultPos;
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    // Simulation is owned by OrderService — do NOT call startSimulation here.
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  // ── FIX 5: move camera after seeding _currentPos ──────────
  void _seedPosition(LatLng pos) {
    _posSeeded = true;
    setState(() => _currentPos = pos);
    _positionCache[widget.riderId] = pos;
    // Move the FlutterMap camera to the rider's real position.
    // initialCenter fires only once at widget creation so we must use
    // move() for every subsequent programmatic repositioning.
    try {
      _mapController.move(pos, 15);
    } catch (_) {
      // Controller may not be ready on the very first frame; the
      // setState above will rebuild FlutterMap with the correct
      // initialCenter fallback on that edge case.
    }
  }

  void _enqueue(LatLng newPos) {
    if (_queue.isNotEmpty && _queue.last == newPos) return;
    if (_queue.isEmpty && newPos == _currentPos) return;
    _queue.add(newPos);
    if (!_animating) _drainQueue();
  }

  void _drainQueue() {
    if (_queue.isEmpty) {
      _animating = false;
      return;
    }

    _animating = true;
    final target = _queue.removeFirst();
    final start  = _currentPos;

    Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut),
    )
      ..addListener(() {
        final t   = _animCtrl.value;
        final lat = start.latitude  + (target.latitude  - start.latitude)  * t;
        final lng = start.longitude + (target.longitude - start.longitude) * t;
        final pos = LatLng(lat, lng);
        setState(() => _currentPos = pos);
        _positionCache[widget.riderId] = pos;
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _drainQueue();
      });

    _animCtrl.forward(from: 0);
  }

  Color _statusColor(String status) {
    switch (status) {
      case OrderStatus.dispatched: return Colors.blue;
      case OrderStatus.pickedUp:   return Colors.orange;
      case OrderStatus.enRoute:    return Colors.deepOrange;
      case OrderStatus.reached:    return Colors.green;
      case OrderStatus.delivered:  return Colors.teal;
      default:                     return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.riderId.trim().isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No rider assigned yet.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Live Rider Tracking')),
      body: StreamBuilder<_TrackingSnapshot>(
        // ── FIX 6: order doc now uses .snapshots() (live) ─────
        stream: _buildStream(widget.riderId, widget.orderId),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!;

          if (!data.riderExists) {
            return const Center(child: Text('Rider not found.'));
          }

          // ── Resolve customer + restaurant from order doc ────
          if (data.customerPos != null &&
              data.customerPos != _customerPos) {
            _customerPos = data.customerPos;
          }
          if (data.restaurantPos != null &&
              data.restaurantPos != _restaurantPos) {
            _restaurantPos = data.restaurantPos;
          }

          final newPos = data.riderPos;

          // ── Seed / animate rider position ───────────────────
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (!_posSeeded) {
              // FIX 5: teleport + move camera on first snapshot
              _seedPosition(newPos);
            } else {
              _enqueue(newPos);
            }
          });

          final orderStatus = data.orderStatus;

          // ETA — only meaningful before delivery and when coords known
          final customerPos = _customerPos;
          final isDelivered = orderStatus == OrderStatus.delivered ||
              orderStatus == OrderStatus.reached;
          final etaText = isDelivered
              ? 'Delivered'
              : customerPos != null
                  ? '${EtaPredictionAlgorithm.calculateETA(
                        currentLat: _currentPos.latitude,
                        currentLng: _currentPos.longitude,
                        targetLat:  customerPos.latitude,
                        targetLng:  customerPos.longitude,
                      ).toStringAsFixed(1)} min'
                  : '—';

          return Column(
            children: [
              // ── ETA bar ────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    vertical: 12, horizontal: 16),
                color: Colors.orange,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.timer, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      isDelivered ? '✓ $etaText' : 'ETA: $etaText',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Status banner ──────────────────────────────
              if (orderStatus.isNotEmpty)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      vertical: 8, horizontal: 16),
                  color: _statusColor(orderStatus),
                  child: Row(
                    children: [
                      const Icon(Icons.local_shipping,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        OrderStatus.label(orderStatus),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),

              // ── Map ────────────────────────────────────────
              Expanded(
                child: Stack(
                  children: [
                    FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _posSeeded
                        ? _currentPos
                        : (_customerPos ?? _defaultPos),
                    initialZoom: 15,
                    onMapReady: () {
                      // Give tiles ~1 s to render after the controller
                      // is ready before hiding the skeleton overlay.
                      Future.delayed(const Duration(milliseconds: 1200), () {
                        if (mounted) setState(() => _mapTilesLoaded = true);
                      });
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.app',
                    ),
                    if (_restaurantPos != null && _customerPos != null)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: [
                              _restaurantPos!,
                              _currentPos,
                              _customerPos!,
                            ],
                            strokeWidth: 5,
                            color: Colors.orange,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        if (_restaurantPos != null)
                          _marker(_restaurantPos!,
                              Icons.restaurant, Colors.green),
                        _marker(_currentPos,
                            Icons.delivery_dining, Colors.red),
                        if (_customerPos != null)
                          _marker(_customerPos!, Icons.home, Colors.blue),
                      ],
                    ),
                  ],
                    ),
                    // ── Skeleton overlay ───────────────────────────
                    // Fades out once tiles are ready so the user never
                    // sees markers floating on a blank grey background.
                    AnimatedOpacity(
                      opacity: _mapTilesLoaded ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 600),
                      child: _mapTilesLoaded
                          ? const SizedBox.shrink()
                          : _MapLoadingSkeleton(
                              riderPos: _currentPos,
                              customerPos: _customerPos,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Marker _marker(LatLng point, IconData icon, Color color) => Marker(
        point:  point,
        width:  56,
        height: 56,
        child:  Icon(icon, color: color, size: 36),
      );

  // ── FIX 6: both rider AND order use live .snapshots() ─────
  // Previously the order doc was fetched with .get() inside asyncMap,
  // which is a one-shot read. When the simulation finishes the rider
  // stops writing to Firestore, the rider stream stops firing, and the
  // screen freezes. Now both are live streams combined with rxdart-free
  // switchMap pattern so either change triggers a rebuild.
  Stream<_TrackingSnapshot> _buildStream(String riderId, String orderId) {
    final riderStream = FirebaseFirestore.instance
        .collection('riders')
        .doc(riderId)
        .snapshots();

    final orderStream = FirebaseFirestore.instance
        .collection('orders')
        .doc(orderId)
        .snapshots();

    // Zip-like: emit whenever either stream fires, carrying latest of both.
    // We use a simple asyncMap on the order stream that re-reads the rider,
    // and vice-versa. The cleanest approach without rxdart is to use
    // StreamBuilder inside StreamBuilder, but since we're already in a
    // single StreamBuilder we combine via a shared controller.
    //
    // Practical solution: listen to BOTH and merge into one stream of
    // _TrackingSnapshot using a StreamController.
    late final controller =
        StreamController<_TrackingSnapshot>.broadcast();

    DocumentSnapshot? latestRider;
    DocumentSnapshot? latestOrder;

    void emit() {
      if (latestRider == null || latestOrder == null) return;
      if (!controller.hasListener) return;
      controller.add(_TrackingSnapshot.from(latestRider!, latestOrder!));
    }

    final riderSub = riderStream.listen((doc) {
      latestRider = doc;
      emit();
    });

    final orderSub = orderStream.listen((doc) {
      latestOrder = doc;
      emit();
    });

    controller.onCancel = () {
      riderSub.cancel();
      orderSub.cancel();
    };

    return controller.stream;
  }
}

// ── Value object — parsed once per snapshot ────────────────
class _TrackingSnapshot {
  final bool riderExists;
  final LatLng riderPos;
  final LatLng? customerPos;
  final LatLng? restaurantPos;
  final String orderStatus;

  static const LatLng _zero = LatLng(0, 0);

  const _TrackingSnapshot({
    required this.riderExists,
    required this.riderPos,
    required this.customerPos,
    required this.restaurantPos,
    required this.orderStatus,
  });

  factory _TrackingSnapshot.from(
      DocumentSnapshot riderDoc, DocumentSnapshot orderDoc) {
    if (!riderDoc.exists) {
      return const _TrackingSnapshot(
        riderExists:   false,
        riderPos:      _zero,
        customerPos:   null,
        restaurantPos: null,
        orderStatus:   '',
      );
    }

    final r = riderDoc.data()! as Map<String, dynamic>;
    final o = orderDoc.exists
        ? orderDoc.data() as Map<String, dynamic>
        : <String, dynamic>{};

    final riderPos = LatLng(
      (r['lat'] ?? 0.0).toDouble(),
      (r['lng'] ?? 0.0).toDouble(),
    );

    final customerPos =
        (o['customerLat'] != null && o['customerLng'] != null)
            ? LatLng(
                (o['customerLat'] as num).toDouble(),
                (o['customerLng'] as num).toDouble(),
              )
            : null;

    final restaurantPos =
        (o['restaurantLat'] != null && o['restaurantLng'] != null)
            ? LatLng(
                (o['restaurantLat'] as num).toDouble(),
                (o['restaurantLng'] as num).toDouble(),
              )
            : null;

    return _TrackingSnapshot(
      riderExists:   true,
      riderPos:      riderPos,
      customerPos:   customerPos,
      restaurantPos: restaurantPos,
      orderStatus:   o['status'] as String? ?? '',
    );
  }
}


// ============================================================
// MAP LOADING SKELETON
//
// Shown while OSM tiles are fetching. Gives the user meaningful
// context (status, coords) instead of blank grey + floating icons.
// ============================================================
class _MapLoadingSkeleton extends StatefulWidget {
  final LatLng riderPos;
  final LatLng? customerPos;

  const _MapLoadingSkeleton({
    required this.riderPos,
    required this.customerPos,
  });

  @override
  State<_MapLoadingSkeleton> createState() => _MapLoadingSkeletonState();
}

class _MapLoadingSkeletonState extends State<_MapLoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, _) {
        final shimmer = Color.lerp(
          const Color(0xFFE0E0E0),
          const Color(0xFFF5F5F5),
          _pulse.value,
        )!;

        return Container(
          color: const Color(0xFFEEEEEE),
          child: Column(
            children: [
              // ── Shimmer road lines ────────────────────────
              Expanded(
                child: Stack(
                  children: [
                    // Horizontal road strips
                    for (final frac in [0.2, 0.45, 0.68, 0.85])
                      Positioned(
                        top: MediaQuery.of(context).size.height * frac,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 10,
                          color: shimmer,
                        ),
                      ),
                    // Vertical road strips
                    for (final frac in [0.15, 0.4, 0.6, 0.8])
                      Positioned(
                        left: MediaQuery.of(context).size.width * frac,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          width: 10,
                          color: shimmer,
                        ),
                      ),
                    // ── Centre card ──────────────────────────
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 32),
                        padding: const EdgeInsets.symmetric(
                            vertical: 20, horizontal: 24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.12),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.map_outlined,
                                size: 40, color: Colors.orange),
                            const SizedBox(height: 12),
                            const Text(
                              'Loading map…',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Fetching road tiles',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Rider location pill
                            _CoordPill(
                              icon: Icons.delivery_dining,
                              color: Colors.red,
                              label: 'Rider',
                              lat: widget.riderPos.latitude,
                              lng: widget.riderPos.longitude,
                            ),
                            if (widget.customerPos != null) ...[
                              const SizedBox(height: 8),
                              _CoordPill(
                                icon: Icons.home,
                                color: Colors.blue,
                                label: 'You',
                                lat: widget.customerPos!.latitude,
                                lng: widget.customerPos!.longitude,
                              ),
                            ],
                            const SizedBox(height: 16),
                            SizedBox(
                              width: 120,
                              child: LinearProgressIndicator(
                                backgroundColor: Colors.grey.shade200,
                                color: Colors.orange,
                                minHeight: 3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CoordPill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final double lat;
  final double lng;

  const _CoordPill({
    required this.icon,
    required this.color,
    required this.label,
    required this.lat,
    required this.lng,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            '$label  ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
