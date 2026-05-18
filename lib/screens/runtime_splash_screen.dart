import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';



// --- 1. RUNTIME SPLASH SCREEN ---
class RuntimeSplashScreen extends StatefulWidget {
  const RuntimeSplashScreen({super.key});

  @override
  State<RuntimeSplashScreen> createState() => _RuntimeSplashScreenState();
}

class _RuntimeSplashScreenState extends State<RuntimeSplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeSystemDiscovery();
  }

 void _initializeSystemDiscovery() async {
  await Future.delayed(const Duration(seconds: 2));

  if (!mounted) return;

  final currentFirebaseUser =
      context.read<AuthService>().currentUser;

  if (currentFirebaseUser != null) {
    Navigator.pushReplacementNamed(context, '/home');
  } else {
    Navigator.pushReplacementNamed(context, '/auth');
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFF5722), Color(0xFFFF7043)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.delivery_dining, size: 110, color: Colors.white),
              const SizedBox(height: 24),
              const Text(
                'INTELLIGENT MEAL\nDELIVERY',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 1.5),
              ),
              const SizedBox(height: 32),
              const CircularProgressIndicator(color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}