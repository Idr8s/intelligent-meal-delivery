import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/meal.dart';
import '../providers/cart_provider.dart';

// --- 4. MEAL DETAIL SCREEN ---
class MealDetailScreen extends StatelessWidget {
  final Meal meal;
  const MealDetailScreen({super.key, required this.meal});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(meal.name)),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.network(meal.imageUrl, height: 260, fit: BoxFit.cover, errorBuilder: (c, e, s) => const SizedBox(height: 260, child: Icon(Icons.fastfood, size: 100))),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Chip(label: Text(meal.category)),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber),
                          Text(' ${meal.rating}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        ],
                      )
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(meal.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('\$${meal.price.toStringAsFixed(2)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFFFF5722))),
                  const SizedBox(height: 16),
                  const Text('Product Specifications & Description', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(meal.description, style: TextStyle(color: Colors.grey[700], fontSize: 15, height: 1.4)),
                  const SizedBox(height: 40),
                  ElevatedButton.icon(
                    onPressed: () {
                      context.read<CartProvider>().appendMealToCart(meal);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Item successfully queued inside local cart allocation.')));
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF5722), padding: const EdgeInsets.symmetric(vertical: 16)),
                    icon: const Icon(Icons.add_shopping_cart, color: Colors.white),
                    label: const Text('PROVISION INTO ORDER CART', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}