import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'ride_view.dart';
import 'send_order_view.dart';
import 'finding_driver_view.dart';
import 'driver_found_view.dart';
import 'top_up_view.dart';
import 'sahabat_food_view.dart';
import 'search_view.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _bgGrey = const Color(0xFFF9FAFB); 
  final Color _textDark = const Color(0xFF1E293B);
  
  bool _isCheckingOrder = true; 

  @override
  void initState() {
    super.initState();
    _cekOrderanGantung(); 
  }

  Future<void> _cekOrderanGantung() async {
    try {
      String uid = FirebaseAuth.instance.currentUser?.uid ?? 'cust_123';
      var snapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('status', whereIn: ['mencari_driver', 'diterima', 'di_jemput', 'menuju_jemput', 'perjalanan'])
          .get()
          .timeout(const Duration(seconds: 3));

      if (!mounted) return; 

      if (snapshot.docs.isNotEmpty) {
        var doc = snapshot.docs.first;
        var data = doc.data();

        if (data['status'] == 'mencari_driver') {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const FindingDriverView()));
        } else if (data['status'] == 'diterima') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => DriverFoundView(dataOrder: data, orderId: doc.id)),
          );
        }
      } else {
        setState(() => _isCheckingOrder = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isCheckingOrder = false);
    }
  }

  String _getSapaan() {
    var hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat Pagi,';
    if (hour < 15) return 'Selamat Siang,';
    if (hour < 18) return 'Selamat Sore,';
    return 'Selamat Malam,';
  }

  @override
  Widget build(BuildContext context) {
    //if (_isCheckingOrder) {
      //return Scaffold(
        //backgroundColor: Colors.white,
        //body: Center(child: CircularProgressIndicator(color: _brandBlue)),
      //);
    //}

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 70,
        title: Row(
          children: [
            // Panggil Fungsi Avatar Real-Time di sini
            _buildRealtimeAvatar(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_getSapaan(), style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.normal)),
                  _buildRealtimeName(), 
                ],
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(color: _bgGrey, shape: BoxShape.circle),
            child: IconButton(
              icon: const Icon(Icons.notifications_none_rounded, color: Colors.black87, size: 22),
              onPressed: () {},
            ),
          )
        ],
        // ==========================================
        // SEARCH BAR DITAMBAHKAN DI BAWAH APPBAR
        // ==========================================
        // ==========================================
        // SEARCH BAR DITAMBAHKAN DI BAWAH APPBAR
        // ==========================================
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(65),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: GestureDetector( // <-- Harus pakai GestureDetector buat deteksi klik
              onTap: () {
                // MENGHUBUNGKAN KE HALAMAN SEARCH BARU
                Navigator.push(context, MaterialPageRoute(builder: (context) => const SearchView()));
              },
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: _bgGrey,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    const Icon(Icons.search, color: Colors.grey, size: 22),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Cari layanan, resto, atau tujuan...', style: TextStyle(color: Colors.grey, fontSize: 13))),
                    Container(height: 20, width: 1, color: Colors.grey.shade300),
                    const SizedBox(width: 12),
                    const Icon(Icons.mic_none_rounded, color: Colors.grey, size: 22),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: _brandBlue,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: _brandBlue.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(6)),
                            child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 14),
                          ),
                          const SizedBox(width: 8),
                          const Text('SahabatPay', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildRealtimeSaldo(),
                    ],
                  ),
                  Row(
                    children: [
                      _buildWalletAction(Icons.add_rounded, 'Top Up', () => Navigator.push(context, MaterialPageRoute(builder: (context) => const TopUpView()))),
                      const SizedBox(width: 16),
                      _buildWalletAction(Icons.history_rounded, 'Riwayat', () {}),
                    ],
                  )
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLayananItem(
                    imagePath: 'assets/rideicon.png',
                    label: 'Ride',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const RideView())),
                  ),
                  _buildLayananItem(
                    imagePath: 'assets/foodicon.png',
                    label: 'Food',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SahabatFoodView())),
                  ),
                  _buildLayananItem(
                    imagePath: 'assets/sendicon.png',
                    label: 'Send',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SendOrderView())),
                  ),
                  _buildLayananItem(
                    imagePath: 'assets/rideicon.png', 
                    label: 'Lainnya',
                    isDummy: true, 
                    onTap: () {},
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),
            Container(height: 8, color: _bgGrey), 
            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Penawaran Spesial', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textDark, letterSpacing: -0.5)),
                  Text('Lihat Semua', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _brandBlue)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildRealPromoCard(
                    'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=80',
                    'Diskon 50% Buat Makan',
                    'Klaim Sekarang',
                  ),
                  _buildRealPromoCard(
                    'https://images.unsplash.com/photo-1550547660-d9450f859349?auto=format&fit=crop&w=800&q=80',
                    'Cashback Kirim Barang',
                    'Pakai Kupon',
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 100), 
          ],
        ),
      ),
    );
  }

  // ==========================================
  // WIDGET BARU: BACA FOTO PROFIL DARI DATABASE
  // ==========================================
  Widget _buildRealtimeAvatar() {
    String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    
    // Kalau belum login, kasih icon default
    if (uid.isEmpty) return _defaultAvatar();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('customers').doc(uid).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data!.exists) {
          var data = snapshot.data!.data() as Map<String, dynamic>;
          String? profileUrl = data['profile_image']; // Tarik field profile_image

          // Kalau ada link URL gambarnya, tampilkan!
          if (profileUrl != null && profileUrl.isNotEmpty) {
            return Container(
              height: 40, width: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey.shade200),
                image: DecorationImage(
                  image: NetworkImage(profileUrl),
                  fit: BoxFit.cover, // Biar fotonya pas bulet
                ),
              ),
            );
          }
        }
        // Kalau error atau gambarnya belum diupload, tampilkan icon default
        return _defaultAvatar();
      },
    );
  }

  // Widget fallback kalau fotonya kosong
  Widget _defaultAvatar() {
    return Container(
      height: 40, width: 40,
      decoration: BoxDecoration(color: _bgGrey, shape: BoxShape.circle, border: Border.all(color: Colors.grey.shade200)),
      child: const Icon(Icons.person_rounded, color: Colors.grey, size: 24),
    );
  }

  Widget _buildRealtimeName() {
    String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return Text('Pelanggan', style: TextStyle(color: _textDark, fontSize: 16, fontWeight: FontWeight.w800));

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('customers').doc(uid).snapshots(),
      builder: (context, snapshot) {
        String namaUser = 'Memuat...';
        if (snapshot.hasData && snapshot.data!.exists) {
          namaUser = (snapshot.data!.data() as Map<String, dynamic>)['nama'] ?? 'Pelanggan'; 
        }
        return Text(namaUser, style: TextStyle(color: _textDark, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.5), maxLines: 1, overflow: TextOverflow.ellipsis);
      },
    );
  }

  Widget _buildRealtimeSaldo() {
    String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return const Text('Rp 0', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800));

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('customers').doc(uid).snapshots(),
      builder: (context, snapshot) {
        int saldo = 0;
        if (snapshot.hasData && snapshot.data!.exists) {
          saldo = (snapshot.data!.data() as Map<String, dynamic>)['saldo'] ?? 0;
        }
        String formattedSaldo = saldo.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.');
        return Text('Rp $formattedSaldo', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5));
      },
    );
  }

  Widget _buildWalletAction(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: _brandBlue, size: 20),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildLayananItem({required String imagePath, required String label, required VoidCallback onTap, bool isDummy = false}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            height: 68, width: 68, 
            decoration: BoxDecoration(
              color: isDummy ? Colors.transparent : _bgGrey, 
              borderRadius: BorderRadius.circular(20), 
              border: isDummy ? Border.all(color: Colors.grey.shade200, style: BorderStyle.solid) : null,
            ),
            child: Padding(
              padding: const EdgeInsets.all(6.0), 
              child: isDummy 
                  ? const Icon(Icons.more_horiz_rounded, color: Colors.grey, size: 28) 
                  : Image.asset(imagePath, fit: BoxFit.contain), 
            ),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: isDummy ? Colors.grey : _textDark)),
        ],
      ),
    );
  }

  Widget _buildRealPromoCard(String imageUrl, String title, String buttonText) {
    return Container(
      margin: const EdgeInsets.only(right: 16),
      width: 280, height: 140,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        image: DecorationImage(
          image: NetworkImage(imageUrl),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [Colors.black.withOpacity(0.8), Colors.transparent], 
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900, height: 1.2, letterSpacing: -0.5)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: _brandBlue, borderRadius: BorderRadius.circular(100)),
              child: Text(buttonText, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            )
          ],
        ),
      ),
    );
  }
}