import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/meal.dart';
import '../models/order_model.dart';
import '../models/restaurant.dart';


class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<List<Restaurant>> streamRestaurants() {
    return _db.collection('restaurants').snapshots().map((snapshot) =>
        snapshot.docs.map((doc) => Restaurant.fromFirestore(doc)).toList());
  }

  Stream<List<Meal>> streamMeals({String? category, String? searchKeyword}) {
    Query query = _db.collection('meals');
    if (category != null && category != 'All') {
      query = query.where('category', isEqualTo: category);
    }
    return query.snapshots().map((snapshot) {
      List<Meal> meals = snapshot.docs.map((doc) => Meal.fromFirestore(doc)).toList();
      if (searchKeyword != null && searchKeyword.isNotEmpty) {
        meals = meals.where((meal) => meal.name.toLowerCase().contains(searchKeyword.toLowerCase())).toList();
      }
      return meals;
    });
  }

  Stream<DocumentSnapshot> streamOrderTracking(String orderId) {
    return _db.collection('orders').doc(orderId).snapshots();
  }

  Stream<DocumentSnapshot?> streamRiderLocation(String riderId) {

  if (riderId.trim().isEmpty) {
    return Stream.value(null);
  }

  return FirebaseFirestore.instance
      .collection('riders')
      .doc(riderId)
      .snapshots();
}

  Stream<List<OrderModel>> streamUserOrders(String userId) {
    return _db.collection('orders')
        .where('customerId', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((doc) => OrderModel.fromFirestore(doc)).toList());
  }
}