import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AnalyticsDashboardScreen
    extends StatelessWidget {

  const AnalyticsDashboardScreen({
    super.key,
  });

  Future<double> calculateAverageDeliveryTime() async {

    final snapshot =
        await FirebaseFirestore.instance
            .collection('orders')
            .where('status',
                isEqualTo: 'delivered')
            .get();

    if (snapshot.docs.isEmpty) {
      return 0;
    }

    double totalMinutes = 0;

    for (var doc in snapshot.docs) {

      final data = doc.data();

      final Timestamp createdAt =
          data['timestamp'];

      final Timestamp deliveredAt =
          data['deliveredAt'];

      final difference =
          deliveredAt.toDate()
              .difference(
                createdAt.toDate(),
              );

      totalMinutes +=
          difference.inMinutes;
    }

    return totalMinutes /
        snapshot.docs.length;
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Analytics Dashboard",
        ),
      ),

      body: FutureBuilder<double>(
        future:
            calculateAverageDeliveryTime(),

        builder: (context, snapshot) {

          if (!snapshot.hasData) {
            return const Center(
              child:
                  CircularProgressIndicator(),
            );
          }

          return Center(
            child: Card(
              margin:
                  const EdgeInsets.all(20),

              child: Padding(
                padding:
                    const EdgeInsets.all(24),

                child: Column(
                  mainAxisSize:
                      MainAxisSize.min,

                  children: [

                    const Icon(
                      Icons.analytics,
                      size: 60,
                      color: Colors.orange,
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    const Text(
                      "Average Delivery Time",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 12,
                    ),

                    Text(
                      "${snapshot.data!.toStringAsFixed(1)} minutes",

                      style: const TextStyle(
                        fontSize: 32,
                        color: Colors.orange,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}