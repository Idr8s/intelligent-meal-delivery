import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';

// --- 2. LOGIN / SIGNUP SCREEN ---
class AuthenticationGatewayScreen extends StatefulWidget {
  const AuthenticationGatewayScreen({super.key});

  @override
  State<AuthenticationGatewayScreen> createState() => _AuthenticationGatewayScreenState();
}

class _AuthenticationGatewayScreenState extends State<AuthenticationGatewayScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isSignUpMode = false;
  bool _uiLoadingState = false;

  void _submitAuthenticationForm() async {
  setState(() => _uiLoadingState = true);
  final authEngine = context.read<AuthService>();
  try {
    if (_isSignUpMode) {
      await authEngine.signUp(_emailCtrl.text.trim(), _passCtrl.text.trim(), _nameCtrl.text.trim());
    } else {
      await authEngine.login(_emailCtrl.text.trim(), _passCtrl.text.trim());
    }
    
    // Guard the success navigation gap
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/home');
    
  } catch (err) {
    // Guard the error UI handling gap
    if (!mounted) return;
    setState(() => _uiLoadingState = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Operational Fault: ${err.toString()}')),
    );
  }
}
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isSignUpMode ? 'Create Core Account' : 'Secure Authorization Entry',
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF212121)),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              if (_isSignUpMode) ...[
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Profile Reference Name', border: OutlineInputBorder())),
                const SizedBox(height: 16),
              ],
              TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Network Email Address', border: OutlineInputBorder())),
              const SizedBox(height: 16),
              TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Security Credentials Password', border: OutlineInputBorder())),
              const SizedBox(height: 24),
              _uiLoadingState
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                      onPressed: _submitAuthenticationForm,
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF5722), padding: const EdgeInsets.symmetric(vertical: 16)),
                      child: Text(_isSignUpMode ? 'REGISTER INSTANCE' : 'AUTHENTICATE SESSION', style: const TextStyle(color: Colors.white, fontSize: 16)),
                    ),
              TextButton(
                onPressed: () => setState(() => _isSignUpMode = !_isSignUpMode),
                child: Text(_isSignUpMode ? 'Switch to Existing Session Authorization' : 'Register New Node Account Context'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}