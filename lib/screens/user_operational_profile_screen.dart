import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/order_model.dart';
import 'order_tracking_screen.dart';

// --- 7. PROFILE SCREEN ---
class UserOperationalProfileScreen extends StatelessWidget {
  const UserOperationalProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authEngine = context.read<AuthService>();
    final dbEngine = context.read<FirestoreService>();
    final user = authEngine.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Operational Account Frame Context')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 40,
                      backgroundColor: Color(0xFFFF5722),
                      child: Icon(Icons.person, size: 40, color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user?.email ?? 'Unregistered Active Anonymous Instance',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Historic Ledger Logs',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: user == null
                  ? const Center(child: Text('Session data unavailable.'))
                  : StreamBuilder<List<OrderModel>>(
                      stream: dbEngine.streamUserOrders(user.uid),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(   child: CircularProgressIndicator(),
                          );
                        }
                        if (!snapshot.hasData || snapshot.data!.isEmpty) {
                          return const Center(
                            child: Text(
                              'No historical ledger contexts tracked.',
                            ),
                          );
                        }
                        final listings = snapshot.data!;
                        return ListView.builder(
                          itemCount: listings.length,
                          itemBuilder: (context, idx) {
                            final instance = listings[idx];
                            return ListTile(
                              title: Text(
                                'Order Record Reference #${instance.id.substring(0, 7)}',
                              ),
                              subtitle: Text(
                                'Status Flag: ${instance.status.toUpperCase()}',
                              ),
                              trailing: Text(
                                '\$${instance.totalAmount.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => OrderTrackingScreen(
                                      orderId: instance.id,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pushNamed(context, '/analytics');
              },

              icon: const Icon(Icons.analytics),

              label: const Text("Open Analytics Dashboard"),

              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                await authEngine.logout();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/auth',
                    (route) => false,
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
              child: const Text(
                'TERMINATE AND LOGOUT ACTIVE SESSION',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
