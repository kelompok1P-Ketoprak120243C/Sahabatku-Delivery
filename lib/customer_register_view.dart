import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'register_name_view.dart'; // Arahkan ke form nama setelah daftar sukses

class CustomerRegisterView extends StatefulWidget {
  const CustomerRegisterView({super.key});

  @override
  State<CustomerRegisterView> createState() => _CustomerRegisterViewState();
}

class _CustomerRegisterViewState extends State<CustomerRegisterView> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _darkText = const Color(0xFF1E293B);
  final Color _greyText = const Color(0xFF94A3B8);
  final Color _inputBg = const Color(0xFFF8FAFC);

  Future<void> _daftarAkun() async {
    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();
    String confirmPassword = _confirmPasswordController.text.trim();

    // Validasi kosong
    if (email.isEmpty || password.isEmpty || confirmPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua kolom harus diisi!'), backgroundColor: Colors.red),
      );
      return;
    }

    // Validasi format email (sederhana)
    if (!email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Format email tidak valid!'), backgroundColor: Colors.red),
      );
      return;
    }

    // Validasi panjang password
    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password minimal 6 karakter!'), backgroundColor: Colors.red),
      );
      return;
    }

    // Validasi kecocokan password
    if (password != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konfirmasi password tidak cocok!'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Buat user di Firebase Auth
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // 2. Jika sukses, arahkan ke halaman input nama (RegisterNameView)
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const RegisterNameView(isGoogle: false)),
        );
      }
    } on FirebaseAuthException catch (e) {
      String pesanError = 'Terjadi kesalahan.';
      if (e.code == 'email-already-in-use') {
        pesanError = 'Email ini sudah terdaftar. Silakan login.';
      } else if (e.code == 'weak-password') {
        pesanError = 'Password terlalu lemah.';
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(pesanError), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mendaftar: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Daftar Akun Baru', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _darkText, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text('Bergabunglah dengan Sahabatku Delivery sekarang.', style: TextStyle(fontSize: 15, color: _greyText)),
              const SizedBox(height: 40),

              // Kolom Email
              _buildTextField(
                controller: _emailController,
                hintText: 'Masukkan email Anda',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 20),

              // Kolom Password
              _buildTextField(
                controller: _passwordController,
                hintText: 'Buat kata sandi',
                icon: Icons.lock_outline_rounded,
                isPassword: true,
                obscureText: _obscurePassword,
                onTogglePassword: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
              const SizedBox(height: 20),

              // Kolom Konfirmasi Password
              _buildTextField(
                controller: _confirmPasswordController,
                hintText: 'Ulangi kata sandi',
                icon: Icons.lock_outline_rounded,
                isPassword: true,
                obscureText: _obscureConfirmPassword,
                onTogglePassword: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
              ),
              const SizedBox(height: 48),

              // Tombol Daftar
              SizedBox(
                width: double.infinity, height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandBlue, foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0,
                  ),
                  onPressed: _isLoading ? null : _daftarAkun,
                  child: _isLoading
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : const Text('Daftar Sekarang', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 32),

              // Link ke Login
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Sudah punya akun? ', style: TextStyle(color: _greyText, fontWeight: FontWeight.w500)),
                  GestureDetector(
                    onTap: () => Navigator.pop(context), // Kembali ke layar login
                    child: Text('Masuk di sini', style: TextStyle(color: _brandBlue, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // WIDGET KUSTOM: TEXTFIELD
  Widget _buildTextField({
    required TextEditingController controller, required String hintText, required IconData icon,
    TextInputType keyboardType = TextInputType.text, bool isPassword = false,
    bool obscureText = false, VoidCallback? onTogglePassword,
  }) {
    return TextFormField(
      controller: controller, keyboardType: keyboardType, obscureText: obscureText,
      style: TextStyle(color: _darkText, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        hintText: hintText, hintStyle: TextStyle(color: _greyText, fontWeight: FontWeight.normal),
        prefixIcon: Icon(icon, color: _greyText, size: 22),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: _greyText, size: 20),
                onPressed: onTogglePassword,
              )
            : null,
        filled: true, fillColor: _inputBg,
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _brandBlue, width: 1.5)),
      ),
    );
  }
}