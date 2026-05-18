import 'package:cloud_firestore/cloud_firestore.dart';

// ============================================================
// ORDER STATUS CONSTANTS — Full Delivery Lifecycle
// ============================================================
class OrderStatus {
  static const String preparing = 'preparing';
  static const String accepted   = 'accepted';
  static const String dispatched = 'dispatched';
  static const String pickedUp   = 'picked_up';
  static const String enRoute    = 'en_route';
  static const String reached    = 'reached';
  static const String delivered  = 'delivered';

  static const List<String> _ordered = [
    preparing,
    accepted,
    dispatched,
    pickedUp,
    enRoute,
    reached,
    delivered,
  ];

  /// Returns -1 if status is unknown.
  static int toStep(String status) => _ordered.indexOf(status);

  static bool isAtOrPast(String current, String milestone) {
    final ci = toStep(current);
    final mi = toStep(milestone);
    return ci >= 0 && mi >= 0 && ci >= mi;
  }

  static String label(String status) {
    const labels = {
      preparing: 'Preparing',
      accepted:  'Rider Accepted',
      dispatched: 'Rider En Route to Kitchen',
      pickedUp:  'Food Picked Up',
      enRoute:   'On the Way',
      reached:   'Arrived at Your Door',
      delivered: 'Delivered',
    };
    return labels[status] ?? status.toUpperCase();
  }
}

// ============================================================
// ORDER MODEL
// ============================================================
class OrderModel {
  final String id;
  final String customerId;
  final String restaurantId;
  final List<dynamic> items;
  final double totalAmount;
  final String status;
  final String? riderId;
  final Timestamp timestamp;
  final double? restaurantLat;
  final double? restaurantLng;
  final double? customerLat;
  final double? customerLng;

  OrderModel({
    required this.id,
    required this.customerId,
    required this.restaurantId,
    required this.items,
    required this.totalAmount,
    required this.status,
    this.riderId,
    required this.timestamp,
    this.restaurantLat,
    this.restaurantLng,
    this.customerLat,
    this.customerLng,
  });

  factory OrderModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return OrderModel(
      id:            doc.id,
      customerId:    data['customerId']    ?? '',
      restaurantId:  data['restaurantId']  ?? '',
      items:         data['items']         ?? [],
      totalAmount:   (data['totalAmount']  ?? 0.0).toDouble(),
      status:        data['status']        ?? OrderStatus.preparing,
      riderId:       data['riderId'],
      timestamp:     data['timestamp']     ?? Timestamp.now(),
      restaurantLat: (data['restaurantLat'] as num?)?.toDouble(),
      restaurantLng: (data['restaurantLng'] as num?)?.toDouble(),
      customerLat:   (data['customerLat']   as num?)?.toDouble(),
      customerLng:   (data['customerLng']   as num?)?.toDouble(),
    );
  }
}
