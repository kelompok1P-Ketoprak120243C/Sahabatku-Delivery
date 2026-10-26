import 'package:flutter/material.dart';
// Sesuaikan import ini dengan file halaman Login lu:
import 'customer_login_view.dart'; 

class PasswordSuccessView extends StatefulWidget {
  const PasswordSuccessView({super.key});

  @override
  State<PasswordSuccessView> createState() => _PasswordSuccessViewState();
}

class _PasswordSuccessViewState extends State<PasswordSuccessView> {
  final Color _primaryBlue = const Color(0xFF0085FF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              
              // Ilustrasi Statis (Tanpa Animasi/Transisi)
              Image.asset(
                'assets/images/password_success.png',
                height: 220, 
                fit: BoxFit.contain,
              ),
              
              const SizedBox(height: 40),
              
              const Text(
                'Sandi diperbarui',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1A1D26)),
              ),
              const SizedBox(height: 16),
              
              const Text(
                'Anda sudah siap. Masuk dengan kata sandi baru Anda untuk melanjutkan.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Color(0xFF6B7280), height: 1.5),
              ),
              const Spacer(),
              
              // Tombol Kembali ke Login
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryBlue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    // Melempar user ke halaman Login dan membersihkan semua sisa riwayat halaman
                    Navigator.pushAndRemoveUntil(
                      context, 
                      MaterialPageRoute(builder: (context) => const CustomerLoginView()),
                      (route) => false
                    );
                  },
                  child: const Text(
                    'Kembali ke Login',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}