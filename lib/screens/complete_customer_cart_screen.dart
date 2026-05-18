import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../services/delivery_state_service.dart';
import '../services/order_service.dart';
import 'order_tracking_screen.dart';

// ============================================================
// COMPLETE CUSTOMER CART SCREEN
//
// Fixes applied:
//   • Wires DeliveryStateService.updateStatus into deployOrder
//     so status messages are visible in the UI
//   • Shows a dispatch progress overlay while finding a rider
//   • Passes customer location to deployOrder (extendable to
//     use real GPS; uses demo defaults for now)
// ============================================================
class CompleteCustomerCartScreen extends StatefulWidget {
  const CompleteCustomerCartScreen({super.key});

  @override
  State<CompleteCustomerCartScreen> createState() =>
      _CompleteCustomerCartScreenState();
}

class _CompleteCustomerCartScreenState
    extends State<CompleteCustomerCartScreen> {
  bool _isPlacingOrder = false;

  Future<void> _placeOrder(BuildContext context) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return;

    final cart         = context.read<CartProvider>();
    final orderService = context.read<OrderService>();
    final stateSvc     = context.read<DeliveryStateService>();

    setState(() => _isPlacingOrder = true);
    stateSvc.startDispatching();

    try {
      final trackingId = await orderService.deployOrder(
        currentUid,
        cart.items.first.meal.restaurantId,
        cart.items,
        cart.subtotalAmount,
        // Wire status messages into DeliveryStateService
        onStatusUpdate: stateSvc.updateStatus,
        // customerLat/Lng omitted — deployOrder auto-derives a coherent
        // demo position near the restaurant until real GPS is wired in.
      );

      stateSvc.finishDispatching();
      cart.resetCartSystem();

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OrderTrackingScreen(orderId: trackingId),
        ),
      );
    } catch (e) {
      stateSvc.updateStatus('Failed to place order: $e');
      stateSvc.finishDispatching();
      setState(() => _isPlacingOrder = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Order failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Your Cart')),
      body: Stack(
        children: [
          // ── Cart content ──────────────────────────────
          cart.items.isEmpty
              ? const Center(
                  child: Text('Your cart is empty.'),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        itemCount: cart.items.length,
                        itemBuilder: (context, index) {
                          final item = cart.items[index];
                          return ListTile(
                            leading: Image.network(
                              item.meal.imageUrl,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) =>
                                  const Icon(Icons.fastfood),
                            ),
                            title: Text(
                              item.meal.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '\$${(item.meal.price * item.quantity).toStringAsFixed(2)} (Qty: ${item.quantity})',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                      Icons.remove_circle_outline,
                                      color: Colors.red),
                                  onPressed: () =>
                                      cart.removeMealFromCart(
                                          item.meal.id),
                                ),
                                IconButton(
                                  icon: const Icon(
                                      Icons.add_circle_outline,
                                      color: Colors.green),
                                  onPressed: () =>
                                      cart.appendMealToCart(item.meal),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),

                    // ── Checkout bar ────────────────────
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.2),
                            blurRadius: 10,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Total:',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              Text(
                                '\$${cart.subtotalAmount.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFFF5722),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _isPlacingOrder
                                  ? null
                                  : () => _placeOrder(context),
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    const Color(0xFFFF5722),
                                padding: const EdgeInsets.symmetric(
                                    vertical: 16),
                              ),
                              child: _isPlacingOrder
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text(
                                      'PLACE ORDER',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

          // ── Dispatch progress overlay ─────────────────
          if (_isPlacingOrder)
            Container(
              color: Colors.black45,
              child: Center(
                child: Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 32),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Consumer<DeliveryStateService>(
                      builder: (_, svc, _) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(
                            color: Color(0xFFFF5722),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Finding the best rider…',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Live status log
                          if (svc.log.isNotEmpty)
                            Container(
                              constraints:
                                  const BoxConstraints(maxHeight: 140),
                              child: ListView.builder(
                                shrinkWrap: true,
                                itemCount: svc.log.length,
                                itemBuilder: (_, i) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 2),
                                  child: Row(
                                    children: [
                                      const Icon(
                                          Icons.check_circle_outline,
                                          size: 14,
                                          color: Colors.green),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          svc.log[i],
                                          style: const TextStyle(
                                              fontSize: 13),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
