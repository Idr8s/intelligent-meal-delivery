import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/meal.dart';
import '../providers/cart_provider.dart';
import '../services/firestore_service.dart';
import 'meal_detail_screen.dart';  

// --- 3. HOME SCREEN ---
class BaseCustomerHomeScreen extends StatefulWidget {
  const BaseCustomerHomeScreen({super.key});

  @override
  State<BaseCustomerHomeScreen> createState() => _BaseCustomerHomeScreenState();
}

class _BaseCustomerHomeScreenState extends State<BaseCustomerHomeScreen> {
  String _selectedCategory = 'All';
  String _searchString = '';
  final List<String> _categoryOptions = ['All', 'Breakfast', 'Lunch', 'Dinner', 'Fast Food'];

  @override
  Widget build(BuildContext context) {
    final firestoreService = context.read<FirestoreService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Intelligent Dining Hub', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFFFF5722),
        actions: [
          IconButton(icon: const Icon(Icons.person, color: Colors.white), onPressed: () => Navigator.pushNamed(context, '/profile')),
        ],
      ),
      body: Column(
        children: [
          // Global Search Interface Module
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              onChanged: (val) => setState(() => _searchString = val),
              decoration: InputDecoration(
                hintText: 'Search algorithmic menu listings...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
          ),
          // Operational Category Filter Carousel
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _categoryOptions.length,
              itemBuilder: (context, i) {
                final cat = _categoryOptions[i];
                final isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6.0),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) setState(() => _selectedCategory = cat);
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          // Reactive Data Listing Component
          Expanded(
            child: StreamBuilder<List<Meal>>(
              stream: firestoreService.streamMeals(category: _selectedCategory, searchKeyword: _searchString),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('No structured inventory components found.'));
                }
                final availableMeals = snapshot.data!;
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: availableMeals.length,
                  itemBuilder: (context, index) {
                    final mealItem = availableMeals[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => MealDetailScreen(meal: mealItem)));
                        },
                        child: Row(
                          children: [
                            Image.network(mealItem.imageUrl, width: 110, height: 110, fit: BoxFit.cover, errorBuilder: (c, e, s) => const Icon(Icons.fastfood, size: 60)),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(mealItem.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    const SizedBox(height: 4),
                                    Text(mealItem.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('\$${mealItem.price.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFF5722), fontSize: 15)),
                                        Row(
                                          children: [
                                            const Icon(Icons.star, color: Colors.amber, size: 16),
                                            const SizedBox(width: 2),
                                            Text(mealItem.rating.toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            )
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, '/cart'),
        label: Consumer<CartProvider>(
          builder: (context, provider, _) => Text('VIEW CART (${provider.items.length})', style: const TextStyle(color: Colors.white)),
        ),
        icon: const Icon(Icons.shopping_cart, color: Colors.white),
        backgroundColor: const Color(0xFFFF5722),
      ),
    );
  }
}