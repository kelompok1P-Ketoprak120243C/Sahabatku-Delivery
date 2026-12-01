import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'customer_login_view.dart';
import 'main.dart'; 
import 'register_name_view.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _darkText = const Color(0xFF1E293B);

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    ));

    _animationController.forward();
    _routeToNextScreen();
  }

  Future<void> _routeToNextScreen() async {
    await Future.delayed(const Duration(milliseconds: 2500));
    if (!mounted) return;

    User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const CustomerLoginView()));
    } else {
      try {
        var doc = await FirebaseFirestore.instance.collection('customers').doc(user.uid).get();
        if (!mounted) return;
        
        if (doc.exists) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const MainNavigationScreen()));
        } else {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const RegisterNameView(isGoogle: false)));
        }
      } catch (e) {
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const CustomerLoginView()));
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _brandBlue, // 👈 Background biru
      body: Stack(
        children: [
          // ==========================================
          // 1. LOGO DI TENGAH
          // ==========================================
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/sahabatku.png',
                    width: 100,
                    height: 100,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Sahabatku Delivery',
                    style: TextStyle(
                      color: _brandBlue, // 👈 Teks berubah biru
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // ==========================================
          // 2. TEKS "FROM ..." DI BAWAH (Ala Gojek)
          // ==========================================
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40.0),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'from',
                      style: TextStyle(
                        color: Colors.grey, // 👈 Teks abu-abu
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sahabatku Delivery',
                      style: TextStyle(
                        color: _darkText, // 👈 Teks gelap agar kontras
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}