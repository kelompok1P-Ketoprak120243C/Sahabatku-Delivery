import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'main.dart'; // Ganti dengan path file Home/Main Navigation lu

class RegisterNameView extends StatefulWidget {
  final bool isGoogle;
  
  const RegisterNameView({super.key, this.isGoogle = false});

  @override
  State<RegisterNameView> createState() => _RegisterNameViewState();
}

class _RegisterNameViewState extends State<RegisterNameView> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscurePassword = true;

  // --- BRAND COLORS ---
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _darkText = const Color(0xFF1E293B);
  final Color _greyText = const Color(0xFF94A3B8);
  final Color _inputBg = const Color(0xFFF8FAFC);

  @override
  void initState() {
    super.initState();
    // Tarik nama dari akun Google otomatis (seperti ABIL STORE ID)
    if (widget.isGoogle) {
      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null && currentUser.displayName != null) {
        _nameController.text = currentUser.displayName!;
      }
    }
  }

  Future<void> _simpanProfil() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nama tidak boleh kosong!'), backgroundColor: Colors.red));
      return;
    }

    // Validasi tambahan khusus pengguna Google yang harus bikin password
    if (widget.isGoogle && _passwordController.text.trim().length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password minimal 6 karakter!'), backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);

    try {
      User? user = FirebaseAuth.instance.currentUser;
      
      if (user != null) {
        // 👇 LOGIKA INTI: Menempelkan Password ke Akun Google 👇
        if (widget.isGoogle) {
          await user.updatePassword(_passwordController.text.trim());
        }

        // Simpan data profil ke Firestore
        await FirebaseFirestore.instance.collection('customers').doc(user.uid).set({
          'nama': _nameController.text.trim(),
          'email': user.email,
          'foto_profil': user.photoURL ?? '',
          'saldo': 0, // Saldo awal SuperPay
          'created_at': FieldValue.serverTimestamp(),
          'login_method': widget.isGoogle ? 'google_and_password' : 'email_password',
        }, SetOptions(merge: true));

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profil berhasil disimpan!'), backgroundColor: Colors.green)
          );
          Navigator.pushAndRemoveUntil(
            context, 
            MaterialPageRoute(builder: (context) => const MainNavigationScreen()), 
            (route) => false
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan: $e'), backgroundColor: Colors.red)
      );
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
              const Text(
                'Satu langkah lagi! 🚀',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.black87, letterSpacing: -0.5),
              ),
              const SizedBox(height: 8),
              Text(
                widget.isGoogle 
                  ? 'Kasih tau nama lengkap kamu dan buat kata sandi agar bisa login manual nantinya.'
                  : 'Kasih tau nama lengkap kamu buat profil di aplikasi.',
                style: TextStyle(fontSize: 15, color: _greyText, height: 1.5),
              ),
              const SizedBox(height: 40),

              // --- KOLOM INPUT NAMA ---
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('Nama Lengkap / Username', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _darkText)),
              ),
              _buildTextField(
                controller: _nameController,
                hintText: 'Contoh: Sabbilal Rakha',
                icon: Icons.person_outline_rounded,
              ),

              // --- KOLOM INPUT PASSWORD (HANYA MUNCUL JIKA LOGIN VIA GOOGLE) ---
              if (widget.isGoogle) ...[
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text('Buat Kata Sandi Baru', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _darkText)),
                ),
                _buildTextField(
                  controller: _passwordController,
                  hintText: 'Minimal 6 karakter',
                  icon: Icons.lock_outline_rounded,
                  isPassword: true,
                  obscureText: _obscurePassword,
                  onTogglePassword: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 14, color: _brandBlue),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Sandi ini akan digunakan jika Anda ingin login manual menggunakan email Google Anda.',
                        style: TextStyle(fontSize: 11, color: _brandBlue, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 48),

              // --- TOMBOL SIMPAN ---
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  onPressed: _isLoading ? null : _simpanProfil,
                  child: _isLoading
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : const Text('Simpan & Masuk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // WIDGET KUSTOM: TEXTFIELD SQUIRCLE STYLE
  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? onTogglePassword,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      style: TextStyle(color: _darkText, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(color: _greyText, fontWeight: FontWeight.normal),
        prefixIcon: Icon(icon, color: _greyText, size: 22),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: _greyText, size: 20),
                onPressed: onTogglePassword,
              )
            : null,
        filled: true,
        fillColor: _inputBg,
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _brandBlue, width: 1.5)),
      ),
    );
  }
}