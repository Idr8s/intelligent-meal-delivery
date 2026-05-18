import 'package:flutter/material.dart';
import '../models/cart_item.dart';
import '../models/meal.dart';

class CartProvider with ChangeNotifier {
  final List<CartItem> _items = [];
  String? _currentRestaurantId;

  List<CartItem> get items => _items;

 double get subtotalAmount => _items.fold(0, (total, item) => total + (item.meal.price * item.quantity));

  void appendMealToCart(Meal meal) {
    if (_items.isNotEmpty && _currentRestaurantId != meal.restaurantId) {
      _items.clear();
    }
    _currentRestaurantId = meal.restaurantId;

    int matchIndex = _items.indexWhere((element) => element.meal.id == meal.id);
    if (matchIndex >= 0) {
      _items[matchIndex].quantity++;
    } else {
      _items.add(CartItem(meal: meal));
    }
    notifyListeners();
  }

  void removeMealFromCart(String mealId) {
    int index = _items.indexWhere((element) => element.meal.id == mealId);
    if (index >= 0) {
      if (_items[index].quantity > 1) {
        _items[index].quantity--;
      } else {
        _items.removeAt(index);
      }
    }
    if (_items.isEmpty) _currentRestaurantId = null;
    notifyListeners();
  }

  void resetCartSystem() {
    _items.clear();
    _currentRestaurantId = null;
    notifyListeners();
  }
}