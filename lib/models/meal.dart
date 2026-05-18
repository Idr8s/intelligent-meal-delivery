import 'package:cloud_firestore/cloud_firestore.dart';
class Meal {
  final String id;
  final String restaurantId;
  final String name;
  final String description;
  final double price;
  final double rating;
  final String category; // 'Breakfast', 'Lunch', 'Dinner', 'Fast Food'
  final String imageUrl;

  Meal({
    required this.id,
    required this.restaurantId,
    required this.name,
    required this.description,
    required this.price,
    required this.rating,
    required this.category,
    this.imageUrl = '',
  });

  factory Meal.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    return Meal(
      id: doc.id,
      restaurantId: data['restaurantId'] ?? '',
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      price: (data['price'] ?? 0.0).toDouble(),
      rating: (data['rating'] ?? 5.0).toDouble(),
      category: data['category'] ?? 'Lunch',
      imageUrl: data['imageUrl'] ?? 'https://via.placeholder.com/150',
    );
  }
}