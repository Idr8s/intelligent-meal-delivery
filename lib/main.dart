import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/cart_provider.dart';
import 'screens/analytics_dashboard_screen.dart';
import 'screens/authentication_gateway_screen.dart';
import 'screens/base_customer_home_screen.dart';
import 'screens/complete_customer_cart_screen.dart';
import 'screens/runtime_splash_screen.dart';
import 'screens/user_operational_profile_screen.dart';
import 'services/auth_service.dart';
import 'services/delivery_state_service.dart'; // FIX: new service
import 'services/firestore_service.dart';
import 'services/order_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final orderService = OrderService();
  await orderService.seedSystemMockDatabase();

  runApp(
    MultiProvider(
      providers: [
        Provider<AuthService>(create: (_) => AuthService()),
        Provider<FirestoreService>(create: (_) => FirestoreService()),
        Provider<OrderService>(create: (_) => OrderService()),
        ChangeNotifierProvider<CartProvider>(create: (_) => CartProvider()),

        // FIX: register DeliveryStateService so cart + tracking
        // screens can share real-time dispatch status messages.
        ChangeNotifierProvider<DeliveryStateService>(
          create: (_) => DeliveryStateService(),
        ),
      ],
      child: const MainDeliveryAppKernel(),
    ),
  );
}

class MainDeliveryAppKernel extends StatelessWidget {
  const MainDeliveryAppKernel({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Intelligent Meal Delivery System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF5722),
          primary:   const Color(0xFFFF5722),
          secondary: const Color(0xFF212121),
        ),
        scaffoldBackgroundColor: const Color(0xFFF9F9F9),
      ),
      initialRoute: '/',
      routes: {
        '/':         (_) => const RuntimeSplashScreen(),
        '/auth':     (_) => const AuthenticationGatewayScreen(),
        '/home':     (_) => const BaseCustomerHomeScreen(),
        '/cart':     (_) => const CompleteCustomerCartScreen(),
        '/profile':  (_) => const UserOperationalProfileScreen(),
        '/analytics':(_) => const AnalyticsDashboardScreen(),
      },
    );
  }
}
