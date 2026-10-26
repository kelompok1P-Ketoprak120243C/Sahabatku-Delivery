import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'register_name_view.dart';
import 'main.dart'; 
import 'customer_register_view.dart';
import 'forgot_password_view.dart';

class CustomerLoginView extends StatefulWidget {
  const CustomerLoginView({super.key});

  @override
  State<CustomerLoginView> createState() => _CustomerLoginViewState();
}

class _CustomerLoginViewState extends State<CustomerLoginView> with SingleTickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = true;
  
  // --- BRAND COLORS ---
  final Color _brandBlue = const Color(0xFF0085FF); 
  final Color _darkText = const Color(0xFF1E293B);
  final Color _greyText = const Color(0xFF94A3B8);
  final Color _inputBg = const Color(0xFFF8FAFC);

  // --- ANIMASI CONTROLLER ---
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _logoScaleAnimation;
  bool _isSplashFinished = false;

  @override
  void initState() {
    super.initState();
    
    // Inisialisasi durasi animasi 2 detik total
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    // Animasi logo membesar dan mengecil (Bounce Effect)
    _logoScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.2).chain(CurveTween(curve: Curves.easeOutBack)), weight: 40),
      TweenSequenceItem(tween: Tween<double>(begin: 1.2, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 60),
    ]).animate(_animationController);

    // Animasi form login nge-slide dari bawah ke atas
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 1.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.5, 1.0, curve: Curves.easeOutCubic), // Mulai slide di detik ke-1
    ));

    // Animasi form login perlahan muncul (Fade In)
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.5, 1.0, curve: Curves.easeIn),
    ));

    // Jalankan animasi saat layar pertama dibuka
    _startInitialAnimation();
  }

  Future<void> _startInitialAnimation() async {
    // Tunggu 1 detik biarkan splash murni, lalu jalankan animasi transisi
    await Future.delayed(const Duration(milliseconds: 500));
    _animationController.forward().then((_) {
      setState(() {
        _isSplashFinished = true; // Tandai animasi awal kelar
      });
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ==========================================
  // 🧠 FUNGSI LOGIN GOOGLE 
  // ==========================================
  Future<void> _loginGoogle() async {
    setState(() { _isLoading = true; });
    try {
      final googleSignIn = GoogleSignIn.instance;
      await googleSignIn.initialize();
      final GoogleSignInAccount googleUser = await googleSignIn.authenticate();
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final credential = GoogleAuthProvider.credential(idToken: googleAuth.idToken);

      UserCredential userCred = await FirebaseAuth.instance.signInWithCredential(credential);
      var doc = await FirebaseFirestore.instance.collection('customers').doc(userCred.user!.uid).get();

      if (mounted) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('last_active', DateTime.now().toIso8601String());

        if (doc.exists) {
          Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) => const MainNavigationScreen()), (route) => false);
        } else {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const RegisterNameView(isGoogle: true)));
        }
      }
    } catch (e) {
      print('Login dibatalkan atau gagal: $e');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Login Google dibatalkan.'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  // ==========================================
  // 🧠 FUNGSI LOGIN EMAIL 
  // ==========================================
  Future<void> _masukEmail() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Email dan Password tidak boleh kosong!')));
      return;
    }
    
    setState(() { _isLoading = true; });
    try {
      UserCredential userCred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      var doc = await FirebaseFirestore.instance.collection('customers').doc(userCred.user!.uid).get();

      if (mounted) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('last_active', DateTime.now().toIso8601String());

        if (doc.exists) {
          Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) => const MainNavigationScreen()), (route) => false);
        } else {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const RegisterNameView(isGoogle: false)));
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal masuk: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // ==========================================
          // 1. ILUSTRASI BACKGROUND DENGAN ANIMASI FADE
          // ==========================================
          FadeTransition(
            opacity: _fadeAnimation,
            child: Positioned(
              top: 0, left: 0, right: 0,
              height: screenHeight * 0.45, 
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFE0E7FF), 
                  image: DecorationImage(
                    image: AssetImage('assets/header_login.png'), 
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),

          // ==========================================
          // 2. LOGO SPLASH SCREEN (MENGECIL LALU HILANG)
          // ==========================================
          if (!_isSplashFinished)
            Center(
              child: ScaleTransition(
                scale: _logoScaleAnimation,
                child: FadeTransition(
                  opacity: Tween<double>(begin: 1.0, end: 0.0).animate(CurvedAnimation(
                    parent: _animationController,
                    curve: const Interval(0.6, 1.0, curve: Curves.easeIn), // Hilang saat form muncul
                  )),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: _brandBlue.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Image.asset('assets/images/sahabatku.png', width: 100, height: 100),
                  ),
                ),
              ),
            ),

          // ==========================================
          // 3. KARTU PUTIH BAWAH DENGAN ANIMASI SLIDE UP
          // ==========================================
          Align(
            alignment: Alignment.bottomCenter,
            child: SlideTransition(
              position: _slideAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Container(
                  height: screenHeight * 0.65, 
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                    boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -5))],
                  ),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 32.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text('Masuk untuk Mengakses', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _darkText)),
                        Text('Sahabatku Delivery', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _brandBlue)),
                        const SizedBox(height: 32),

                        // --- INPUT EMAIL ---
                        _buildTextField(
                          controller: _emailController,
                          hintText: 'Masukkan email Anda',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 16),

                        // --- INPUT KATA SANDI ---
                        _buildTextField(
                          controller: _passwordController,
                          hintText: 'Masukkan kata sandi',
                          icon: Icons.lock_outline_rounded,
                          isPassword: true,
                          obscureText: _obscurePassword,
                          onTogglePassword: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        const SizedBox(height: 12),

                        // --- INGAT SAYA & LUPA KATA SANDI ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 24, height: 24,
                                  child: Checkbox(
                                    value: _rememberMe, activeColor: _brandBlue,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                    side: BorderSide(color: _greyText),
                                    onChanged: (value) => setState(() => _rememberMe = value ?? true),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text('Ingat saya', style: TextStyle(color: _darkText, fontSize: 13, fontWeight: FontWeight.w500)),
                              ],
                            ),
                            TextButton(
  onPressed: () {
    // 👇 Arahin ke halaman ForgotPasswordView yang baru kita buat
    Navigator.push(context, MaterialPageRoute(builder: (context) => const ForgotPasswordView()));
  },
  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
  child: Text('Lupa kata sandi?', style: TextStyle(color: _darkText, fontSize: 13, fontWeight: FontWeight.bold)),
),
                          ],
                        ),
                        const SizedBox(height: 28),

                        // --- TOMBOL MASUK UTAMA ---
                        SizedBox(
                          width: double.infinity, height: 56,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _brandBlue, foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0,
                            ),
                            onPressed: _isLoading ? null : _masukEmail, 
                            child: _isLoading 
                                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                                : const Text('Masuk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 28),

                        // --- DIVIDER (ATAU DAFTAR DENGAN) ---
                        Row(
                          children: [
                            Expanded(child: Divider(color: Colors.grey.shade200, thickness: 1.5)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text('Atau masuk dengan', style: TextStyle(color: _greyText, fontSize: 13)),
                            ),
                            Expanded(child: Divider(color: Colors.grey.shade200, thickness: 1.5)),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // --- TOMBOL GOOGLE & APPLE ---
                        Row(
                          children: [
                            Expanded(
                              child: _buildSocialButton(
                                label: 'Google',
                                iconData: Icons.g_mobiledata_rounded,
                                iconColor: Colors.red,
                                onPressed: _isLoading ? null : _loginGoogle, 
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildSocialButton(
                                label: 'Apple',
                                iconData: Icons.apple_rounded,
                                iconColor: Colors.black,
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Login Apple belum aktif cuy!')));
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),

                        // --- TEKS BUAT AKUN ---
                        GestureDetector(
  // 👇 UBAH TUJUAN NAVIGATORNYA KE CustomerRegisterView 👇
  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CustomerRegisterView())),
  child: RichText(
    text: TextSpan(
      text: 'Belum punya akun? ',
      style: TextStyle(color: _greyText, fontSize: 14),
      children: [
        TextSpan(text: 'Buat akun', style: TextStyle(color: _brandBlue, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // WIDGET KUSTOM: TEXTFIELD SQUIRCLE STYLE
  // ==========================================
  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    bool isPassword = false,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    VoidCallback? onTogglePassword,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: TextStyle(color: _darkText, fontWeight: FontWeight.w600),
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

  Widget _buildSocialButton({
    required String label,
    required IconData iconData,
    required Color iconColor,
    VoidCallback? onPressed,
  }) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        side: BorderSide(color: Colors.grey.shade200, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(iconData, color: iconColor, size: 28),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: _darkText, fontWeight: FontWeight.bold, fontSize: 14)),
        ],
      ),
    );
  }
}