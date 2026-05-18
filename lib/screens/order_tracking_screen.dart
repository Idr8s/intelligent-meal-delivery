import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/order_model.dart';
import '../services/delivery_state_service.dart';
import '../services/firestore_service.dart';
import 'map_tracking_screen.dart';

// ============================================================
// ORDER TRACKING SCREEN
//
// Fixes applied:
//   1. orderId no longer shadows the constructor parameter
//   2. Full 7-step delivery lifecycle displayed
//   3. DeliveryStateService dispatch messages shown in UI
//   4. Map button passes both riderId AND orderId
// ============================================================
class OrderTrackingScreen extends StatelessWidget {
  // FIX 1: removed `final String orderId = 'order_001'` field
  // that was shadowing the constructor param.
  final String orderId;

  const OrderTrackingScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    final firestoreService = context.read<FirestoreService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Order Tracking'),
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: firestoreService.streamOrderTracking(orderId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text('Order not found.'),
            );
          }

          final data      = snapshot.data!.data()! as Map<String, dynamic>;
          final status    = data['status'] as String? ?? OrderStatus.preparing;
          final riderId   = (data['riderId'] ?? '') as String;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── FIX 3: Dispatch progress messages ────────
                _DispatchProgressBanner(),

                const SizedBox(height: 16),

                // ── Order status card ─────────────────────────
                _StatusCard(
                  orderId: orderId,
                  status: status,
                  riderId: riderId,
                ),

                const SizedBox(height: 24),

                // ── FIX 2: Full 7-step timeline ───────────────
                _LifecycleTimeline(currentStatus: status),

                const SizedBox(height: 28),

                // ── Map button ────────────────────────────────
                ElevatedButton.icon(
                  onPressed: riderId.trim().isEmpty
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MapTrackingScreen(
                                riderId: riderId,
                                // FIX 4: pass orderId to map screen
                                orderId: orderId,
                              ),
                            ),
                          ),
                  icon:  const Icon(Icons.map),
                  label: const Text('Open Live Map'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF5722),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    disabledBackgroundColor: Colors.grey[300],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Live rider location card ───────────────────
                if (riderId.trim().isNotEmpty)
                  _RiderLocationCard(riderId: riderId),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Dispatch Progress Banner ──────────────────────────────────
class _DispatchProgressBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Consumer<DeliveryStateService>(
      builder: (_, svc, _) {
        if (!svc.isDispatching && svc.log.isEmpty) {
          return const SizedBox.shrink();
        }

        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            color: svc.isDispatching
                ? Colors.orange.shade50
                : Colors.green.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: svc.isDispatching
                  ? Colors.orange.shade300
                  : Colors.green.shade300,
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (svc.isDispatching)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.orange,
                      ),
                    )
                  else
                    const Icon(Icons.check_circle,
                        color: Colors.green, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    svc.isDispatching
                        ? 'Finding your rider…'
                        : 'Rider dispatched!',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ],
              ),
              if (svc.latestMessage.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  svc.latestMessage,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ── Status Card ───────────────────────────────────────────────
class _StatusCard extends StatelessWidget {
  final String orderId;
  final String status;
  final String riderId;

  const _StatusCard({
    required this.orderId,
    required this.status,
    required this.riderId,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'Order #${orderId.substring(0, orderId.length.clamp(0, 8))}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              OrderStatus.label(status),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFFFF5722),
              ),
            ),
            if (riderId.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Rider: $riderId',
                style: const TextStyle(
                    fontSize: 13, color: Colors.grey),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── FIX 2: Full Lifecycle Timeline ───────────────────────────
class _LifecycleTimeline extends StatelessWidget {
  final String currentStatus;

  const _LifecycleTimeline({required this.currentStatus});

  static const List<String> _steps = [
    OrderStatus.preparing,
    OrderStatus.accepted,
    OrderStatus.dispatched,
    OrderStatus.pickedUp,
    OrderStatus.enRoute,
    OrderStatus.reached,
    OrderStatus.delivered,
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(_steps.length, (i) {
        final step    = _steps[i];
        final isLast  = i == _steps.length - 1;
        final isDone  = OrderStatus.isAtOrPast(currentStatus, step);
        final isCur   = currentStatus == step;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  width:  26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDone
                        ? const Color(0xFFFF5722)
                        : Colors.grey[300],
                  ),
                  child: Icon(
                    isDone ? Icons.check : Icons.circle,
                    size:  isDone ? 16 : 8,
                    color: Colors.white,
                  ),
                ),
                if (!isLast)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width:  2,
                    height: 36,
                    color: isDone
                        ? const Color(0xFFFF5722)
                        : Colors.grey[300],
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    OrderStatus.label(step),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isCur
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isDone ? Colors.black87 : Colors.grey,
                    ),
                  ),
                  if (isCur)
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Text(
                        '← current',
                        style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFFFF5722)),
                      ),
                    ),
                  SizedBox(height: isLast ? 0 : 22),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

// ── Rider Location Card ────────────────────────────────────────
class _RiderLocationCard extends StatelessWidget {
  final String riderId;

  const _RiderLocationCard({required this.riderId});

  @override
  Widget build(BuildContext context) {
    final firestoreService = context.read<FirestoreService>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Assigned Rider',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 8),
        StreamBuilder<DocumentSnapshot?>(
          stream: firestoreService.streamRiderLocation(riderId),
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snap.hasData || snap.data == null || !snap.data!.exists) {
              return const Text('Rider data unavailable.');
            }

            final r    = snap.data!.data()! as Map<String, dynamic>;
            final lat  = (r['lat']  ?? 0.0).toDouble();
            final lng  = (r['lng']  ?? 0.0).toDouble();

            return Card(
              child: ListTile(
                leading: const Icon(Icons.directions_bike,
                    color: Color(0xFFFF5722)),
                title: Text(r['name'] ?? 'Rider'),
                subtitle: Text(
                  'Lat: ${lat.toStringAsFixed(5)}  '
                  'Lng: ${lng.toStringAsFixed(5)}',
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
