import 'package:cloud_firestore/cloud_firestore.dart';
class AppUser {
  final String uid;
  final String email;
  final String name;
  final String role; // 'customer'

  AppUser({required this.uid, required this.email, required this.name, this.role = 'customer'});

  factory AppUser.fromFirestore(DocumentSnapshot doc) {
   final data = doc.data() as Map<String, dynamic>? ?? {};
    return AppUser(
      uid: doc.id,
      email: data['email'] ?? '',
      name: data['name'] ?? '',
      role: data['role'] ?? 'customer',
    );
  }
}