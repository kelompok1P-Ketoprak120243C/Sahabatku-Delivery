import 'package:flutter/material.dart';
import 'package:pinput/pinput.dart';
import 'package:cloud_functions/cloud_functions.dart'; // 👈 Wajib tambah ini
import 'create_new_password_view.dart';

class VerifyOtpView extends StatefulWidget {
  final String email;
  const VerifyOtpView({super.key, required this.email});

  @override
  State<VerifyOtpView> createState() => _VerifyOtpViewState();
}

class _VerifyOtpViewState extends State<VerifyOtpView> {
  final TextEditingController _otpController = TextEditingController();
  bool _isLoading = false; // 👈 Tambahan loading state

  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _darkText = const Color(0xFF1E293B);
  final Color _greyText = const Color(0xFF94A3B8);

  Future<void> _verifyCode() async {
    if (_otpController.text.length != 6) return;

    setState(() => _isLoading = true);

    try {
      // 👇 Nanya dulu ke server, OTP-nya bener nggak? 👇
      await FirebaseFunctions.instance.httpsCallable('verifyOtp').call({
        'email': widget.email,
        'otp': _otpController.text,
      });

      // Kalau server bilang "Aman", baru pindah halaman
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => CreateNewPasswordView(
              email: widget.email,
              otp: _otpController.text,
            ),
          ),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'Kode OTP Salah!'), backgroundColor: Colors.red));
        _otpController.clear(); // 👈 Otomatis ngosongin kotak kalau salah
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengecek OTP: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaultPinTheme = PinTheme(
      width: 48, height: 56,
      textStyle: const TextStyle(fontSize: 22, color: Colors.black87, fontWeight: FontWeight.bold),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
    );
    final focusedPinTheme = defaultPinTheme.copyDecorationWith(border: Border.all(color: _brandBlue, width: 2));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.black87), onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: Padding(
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
                  Expanded(child: Container(height: 4, decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(width: 16),
                  Text('2 dari 3', style: TextStyle(color: _greyText, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 32),
              const Icon(Icons.mark_email_read_outlined, size: 64, color: Colors.black87),
              const SizedBox(height: 24),
              Text('Periksa email Anda', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _darkText, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text('Masukkan 6 digit kode yang kami kirimkan ke\n${widget.email}', style: TextStyle(fontSize: 15, color: _greyText, height: 1.5)),
              const SizedBox(height: 40),
              
              // Tampilkan loading muter kalau lagi ngecek ke server
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else
                Center(
                  child: Pinput(
                    length: 6,
                    controller: _otpController,
                    defaultPinTheme: defaultPinTheme,
                    focusedPinTheme: focusedPinTheme,
                    showCursor: true,
                    cursor: Container(width: 2, height: 24, color: _brandBlue),
                    onCompleted: (pin) => _verifyCode(),
                  ),
                ),
                
              const Spacer(),
              Center(child: Text('Belum menerima kode? Periksa folder Spam Anda.', style: TextStyle(color: _greyText, fontWeight: FontWeight.w500))),
            ],
          ),
        ),
      ),
    );
  }
}