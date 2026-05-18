import 'package:cloud_firestore/cloud_firestore.dart';

class Restaurant {
  final String id;
  final String name;
  final String cuisine;
  final double lat;
  final double lng;
  final String imageUrl;

  Restaurant({required this.id, required this.name, required this.cuisine, required this.lat, required this.lng, this.imageUrl = ''});

  factory Restaurant.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    return Restaurant(
      id: doc.id,
      name: data['name'] ?? '',
      cuisine: data['cuisine'] ?? '',
      lat: (data['lat'] ?? 0.0).toDouble(),
      lng: (data['lng'] ?? 0.0).toDouble(),
      imageUrl: data['imageUrl'] ?? 'https://via.placeholder.com/150',
    );
  }
}