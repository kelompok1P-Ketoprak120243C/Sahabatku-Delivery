import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart'; 
import 'password_success_view.dart'; 

class CreateNewPasswordView extends StatefulWidget {
  final String email;
  final String otp;
  
  const CreateNewPasswordView({super.key, required this.email, required this.otp});

  @override
  State<CreateNewPasswordView> createState() => _CreateNewPasswordViewState();
}

class _CreateNewPasswordViewState extends State<CreateNewPasswordView> {
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _darkText = const Color(0xFF1E293B);
  final Color _greyText = const Color(0xFF94A3B8);

  // Variabel untuk indikator kekuatan password
  double _strength = 0;
  String _strengthLabel = '';
  Color _strengthColor = Colors.transparent;

  // Fungsi Pengecekan Kekuatan Password
  void _checkPasswordStrength(String value) {
    setState(() {
      if (value.isEmpty) {
        _strength = 0;
        _strengthLabel = '';
        _strengthColor = Colors.transparent;
      } else if (value.length < 8) {
        _strength = 0.25;
        _strengthLabel = 'Terlalu Pendek (Minimal 8 karakter)';
        _strengthColor = Colors.red;
      } else {
        bool hasLetters = RegExp(r'[a-zA-Z]').hasMatch(value);
        bool hasNumbers = RegExp(r'[0-9]').hasMatch(value);
        bool hasSymbols = RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(value);
        bool hasUpper = RegExp(r'[A-Z]').hasMatch(value);

        int score = 0;
        if (hasLetters) score++;
        if (hasNumbers) score++;
        if (hasSymbols) score++;
        if (hasUpper) score++;

        if (score <= 1) {
          _strength = 0.5;
          _strengthLabel = 'Lemah';
          _strengthColor = Colors.orange;
        } else if (score == 2) {
          _strength = 0.75;
          _strengthLabel = 'Sedang';
          _strengthColor = _brandBlue;
        } else {
          _strength = 1.0;
          _strengthLabel = 'Sangat Kuat';
          _strengthColor = Colors.green;
        }
      }
    });
  }

  Future<void> _resetPassword() async {
    // Validasi diubah ke minimal 8 karakter sesuai request lu
    if (_newPasswordController.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kata sandi minimal 8 karakter!'), backgroundColor: Colors.red));
      return;
    }
    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kata sandi tidak cocok!'), backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Eksekusi fungsi Cloud Functions buatan lu yang udah bener
      await FirebaseFunctions.instance.httpsCallable('resetPasswordWithOtp').call({
        'email': widget.email,
        'otp': widget.otp,
        'newPassword': _newPasswordController.text,
      });

      if (!mounted) return;
      
      // Hapus dialog lama, ganti dengan pindah ke halaman Full Page Animasi
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const PasswordSuccessView())
      );

    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'OTP Salah / Kadaluarsa'), backgroundColor: Colors.red));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mereset: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.black87), onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Container(height: 4, decoration: BoxDecoration(color: _brandBlue, borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(width: 8),
                  Expanded(child: Container(height: 4, decoration: BoxDecoration(color: _brandBlue, borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(width: 8),
                  Expanded(child: Container(height: 4, decoration: BoxDecoration(color: _brandBlue, borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(width: 16),
                  Text('3 dari 3', style: TextStyle(color: _greyText, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 32),
              const Icon(Icons.vpn_key_rounded, size: 64, color: Colors.black87),
              const SizedBox(height: 24),
              Text('Buat sandi baru', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _darkText, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text('Gunakan sandi yang belum pernah Anda pakai. Anda akan membutuhkannya saat masuk nanti.', style: TextStyle(fontSize: 15, color: _greyText, height: 1.5)),
              const SizedBox(height: 40),
              
              TextField(
                controller: _newPasswordController,
                obscureText: _obscureNew,
                onChanged: _checkPasswordStrength, // Panggil fungsi cek kekuatan saat ngetik
                decoration: InputDecoration(
                  hintText: 'Kata sandi baru',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(icon: Icon(_obscureNew ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _obscureNew = !_obscureNew)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _brandBlue, width: 2)),
                ),
              ),
              
              // UI Indikator Kekuatan Password
              if (_newPasswordController.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12, left: 4, right: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _strength,
                          backgroundColor: Colors.grey.shade200,
                          color: _strengthColor,
                          minHeight: 6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _strengthLabel,
                        style: TextStyle(color: _strengthColor, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 16),
              
              TextField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  hintText: 'Konfirmasi sandi',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _brandBlue, width: 2)),
                ),
              ),
              const SizedBox(height: 40),
              
              SizedBox(
                width: double.infinity, height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _brandBlue, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: _isLoading ? null : _resetPassword,
                  child: _isLoading ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)) : const Text('Atur Ulang Sandi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}