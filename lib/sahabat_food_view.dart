import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'merchant_detail_menu_view.dart';
import 'riwayat_pesanan_view.dart';

class SahabatFoodView extends StatefulWidget {
  const SahabatFoodView({super.key});

  @override
  State<SahabatFoodView> createState() => _SahabatFoodViewState();
}

class _SahabatFoodViewState extends State<SahabatFoodView> {
  // --- PALET WARNA SUPERAPP ---
  static const Color _brandRed = Color(0xFFE52020);
  static const Color _bgLight = Color(0xFFFFFFFF);
  static const Color _bgSlate = Color(0xFFF5F6F8);
  static const Color _textPrimary = Color(0xFF1C1C1C);
  static const Color _textSecondary = Color(0xFF757575);
  static const Color _successGreen = Color(0xFF009F3C); 
  static const Color _promoBadge = Color(0xFFFFF0F0);
  
  static const String _prefLabelKey = 'sahabat_food_alamat_label';
  static const String _prefDetailKey = 'sahabat_food_alamat_detail';
  static const String _prefLatKey = 'sahabat_food_lat';
  static const String _prefLngKey = 'sahabat_food_lng';

  String _namaLokasi = '';
  String _detailLokasi = '';
  double _userLat = 0.0;
  double _userLng = 0.0;
  bool _alamatTerisi = false;
  
  String _selectedKategori = 'Semua';
  String _searchQuery = '';

  final List _kategoriList = const [
    {'icon': 'assets/images/kategori/ayam.png', 'title': 'Ayam'},
    {'icon': 'assets/images/kategori/aneka_nasi.png', 'title': 'Aneka Nasi'},
    {'icon': 'assets/images/kategori/jajanan.png', 'title': 'Jajanan'},
    {'icon': 'assets/images/kategori/minuman.png', 'title': 'Minuman'},
    {'icon': 'assets/images/kategori/cepat_saji.png', 'title': 'Cepat Saji'},
    {'icon': 'assets/images/kategori/bakso_soto.png', 'title': 'Bakso & Soto'},
    {'icon': 'assets/images/kategori/terlaris.png', 'title': 'Terlaris'},
    {'icon': 'assets/images/kategori/kuliner_nusantara.png', 'title': 'Nusantara'},
  ];

  @override
  void initState() {
    super.initState();
    _inisialisasiAlamat();
  }

  Future<void> _inisialisasiAlamat() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLabel = prefs.getString(_prefLabelKey)?.trim() ?? '';
    final savedDetail = prefs.getString(_prefDetailKey)?.trim() ?? '';
    final savedLat = prefs.getDouble(_prefLatKey) ?? 0.0;
    final savedLng = prefs.getDouble(_prefLngKey) ?? 0.0;

    if (savedLabel.isNotEmpty && savedDetail.isNotEmpty) {
      if (!mounted) return;
      setState(() {
        _namaLokasi = savedLabel;
        _detailLokasi = savedDetail;
        _userLat = savedLat;
        _userLng = savedLng;
        _alamatTerisi = true;
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _bukaHalamanPilihLokasi(wajibDiisi: true);
      });
    }
  }

  Future<void> _bukaHalamanPilihLokasi({bool wajibDiisi = false}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => _PilihLokasiView(
          wajibDiisi: wajibDiisi,
          currentAddress: _detailLokasi,
        ),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLabelKey, result['label']);
      await prefs.setString(_prefDetailKey, result['detail']);
      await prefs.setDouble(_prefLatKey, result['lat']);
      await prefs.setDouble(_prefLngKey, result['lng']);

      setState(() {
        _namaLokasi = result['label'];
        _detailLokasi = result['detail'];
        _userLat = result['lat'];
        _userLng = result['lng'];
        _alamatTerisi = true;
      });
    } else if (wajibDiisi && !_alamatTerisi) {
      if (mounted) Navigator.pop(context);
    }
  }

  // Menghitung jarak lurus (meter) ke kilometer
  String _hitungJarakKm(double mLat, double mLng) {
    if (_userLat == 0 || _userLng == 0 || mLat == 0 || mLng == 0) return '- km';
    final distanceInMeters = Geolocator.distanceBetween(_userLat, _userLng, mLat, mLng);
    final distanceInKm = distanceInMeters / 1000;
    return '${distanceInKm.toStringAsFixed(1)} km';
  }

  // Estimasi waktu kasar (1km = ~4 menit + 10 menit masak)
  String _estimasiWaktu(double mLat, double mLng) {
    if (_userLat == 0 || _userLng == 0 || mLat == 0 || mLng == 0) return '- mnt';
    final distanceInMeters = Geolocator.distanceBetween(_userLat, _userLng, mLat, mLng);
    final distanceInKm = distanceInMeters / 1000;
    final int estimasi = (distanceInKm * 4).round() + 10;
    return '$estimasi min';
  }

  @override
  Widget build(BuildContext context) {
    if (!_alamatTerisi) {
      return const Scaffold(backgroundColor: _bgLight);
    }

    return Scaffold(
      backgroundColor: _bgLight,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // APP BAR SUPERAPP (CURVED RED)
          SliverAppBar(
            backgroundColor: _brandRed,
            elevation: 0,
            pinned: true,
            floating: true,
            expandedHeight: 110,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
              onPressed: () => Navigator.pop(context),
            ),
            titleSpacing: 0,
            title: GestureDetector(
              onTap: () => _bukaHalamanPilihLokasi(wajibDiisi: false),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ANTAR SEKARANG',
                    style: TextStyle(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _namaLokasi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, color: Colors.white, fontWeight: FontWeight.w900),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Colors.white),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.favorite_border_rounded, color: Colors.white, size: 22),
                onPressed: () {},
              ),
              IconButton(
            icon: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 22),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RiwayatPesananView(),
                ),
              );
            },
          ),
              const SizedBox(width: 8),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(60),
              child: Stack(
                children: [
                  // Latar belakang lengkung merah menyatu putih
                  Column(
                    children: [
                      Container(height: 30, color: _brandRed),
                      Container(
                        height: 30,
                        decoration: const BoxDecoration(
                          color: _bgLight,
                          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
                        ),
                      ),
                    ],
                  ),
                  // Search Bar melayang
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 8,
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: TextField(
                        onChanged: (v) => setState(() => _searchQuery = v.trim()),
                        style: const TextStyle(fontSize: 14, color: _textPrimary, fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded, color: _brandRed, size: 22),
                          hintText: 'Cari resto atau nama makanan...',
                          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.normal),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // KONTEN
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                
                // PROMO BANNER (Slide / Deals)
                _buildPromoBanner(),
                const SizedBox(height: 24),
                
                // KATEGORI GRID (GAYA CLEAN)
                _buildCategoriesGrid(),
                const SizedBox(height: 16),
                Container(height: 8, color: _bgSlate), // Pemisah tebal abu-abu

                // HEADER SECTION RESTO
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  child: Text(
                    _selectedKategori == 'Semua' ? 'Pilihan Resto Terdekat' : 'Kategori: $_selectedKategori',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, letterSpacing: -0.5),
                  ),
                ),
              ],
            ),
          ),

          // LIST RESTO (LIVE FIRESTORE + JARAK ASLI)
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('merchants').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(
                  child: Padding(padding: EdgeInsets.all(40.0), child: Center(child: CircularProgressIndicator(color: _brandRed))),
                );
              }

              final docs = snapshot.data?.docs ?? [];
              final filteredDocs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final namaToko = (data['nama_toko'] ?? data['nama_resto'] ?? data['nama'] ?? '').toString().toLowerCase();
                final kategori = (data['kategori'] ?? '').toString();

                final matchQuery = _searchQuery.isEmpty || namaToko.contains(_searchQuery.toLowerCase());
                final matchCat = _selectedKategori == 'Semua' || kategori.toLowerCase().contains(_selectedKategori.toLowerCase());

                return matchQuery && matchCat;
              }).toList();

              if (filteredDocs.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.store_mall_directory_rounded, size: 48, color: Colors.grey.shade300),
                          const SizedBox(height: 12),
                          Text('Belum ada resto yang cocok.', style: TextStyle(color: Colors.grey.shade500, fontSize: 14, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final doc = filteredDocs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return _buildRestoListItem(doc.id, data);
                  },
                  childCount: filteredDocs.length,
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  // --- GRID KATEGORI (CLEAN & PROPORTIONAL) ---
  Widget _buildCategoriesGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 16,
        crossAxisSpacing: 12,
        childAspectRatio: 0.8,
      ),
      itemCount: _kategoriList.length,
      itemBuilder: (context, index) {
        final item = _kategoriList[index];
        final title = item['title']!;
        final active = _selectedKategori == title;

        return InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            setState(() {
              _selectedKategori = active ? 'Semua' : title;
            });
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                height: 56,
                width: 56,
                decoration: BoxDecoration(
                  color: active ? _brandRed.withOpacity(0.1) : _bgSlate,
                  shape: BoxShape.circle,
                  border: Border.all(color: active ? _brandRed : Colors.transparent, width: 1.5),
                ),
                child: Center(
                  child: Image.asset(
                    item['icon']!,
                    width: 36,
                    height: 36,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? _brandRed : _textPrimary,
                  height: 1.1,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- PROMO BANNER (GAYA DISKON KILAT) ---
  Widget _buildPromoBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      width: double.infinity,
      height: 140,
      decoration: BoxDecoration(
        color: _brandRed,
        borderRadius: BorderRadius.circular(16),
        image: const DecorationImage(
          image: NetworkImage('https://images.unsplash.com/photo-1555939594-58d7cb561ad1?q=80&w=800&auto=format&fit=crop'), // Placeholder Makanan
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Colors.black54, BlendMode.darken),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 16,
            top: 16,
            child: Row(
              children: [
                const Icon(Icons.flash_on_rounded, color: Colors.yellow, size: 20),
                const SizedBox(width: 4),
                const Text(
                  'Diskon Kilat S.d 50%',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            top: 44,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
              child: const Text('Hanya hari ini!', style: TextStyle(color: _brandRed, fontSize: 10, fontWeight: FontWeight.w800)),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100)),
              child: const Row(
                children: [
                  Text('Lihat Promo', style: TextStyle(color: _brandRed, fontWeight: FontWeight.w800, fontSize: 11)),
                  SizedBox(width: 2),
                  Icon(Icons.arrow_forward_rounded, size: 12, color: _brandRed),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- KARTU RESTO BERGAYA CLEAN & COMPACT ---
  Widget _buildRestoListItem(String merchantId, Map<String, dynamic> data) {
    final String namaToko = (data['nama_toko'] ?? data['nama_resto'] ?? data['nama'] ?? 'Resto Sahabatku').toString();
    final String kategori = (data['kategori'] ?? 'Nusantara').toString();
    final bool isBuka = data['status_buka'] == true || data['is_open'] == true;
    final String fotoUrl = (data['foto_toko'] ?? data['banner'] ?? data['image_url'] ?? '').toString();
    
    // Tarik Lat Lng Resto untuk Jarak
    final double mLat = (data['lat'] is num) ? (data['lat'] as num).toDouble() : 0.0;
    final double mLng = (data['lng'] is num) ? (data['lng'] as num).toDouble() : 0.0;

    final jarakStr = _hitungJarakKm(mLat, mLng);
    final waktuStr = _estimasiWaktu(mLat, mLng);

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MerchantDetailMenuView(
              merchantId: merchantId,
              merchantData: data,
              deliveryAddress: '$_namaLokasi • $_detailLokasi',
              initialCategoryFilter: _selectedKategori == 'Semua' ? null : _selectedKategori,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // FOTO RESTO COMPACT
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                children: [
                  fotoUrl.isNotEmpty
                      ? Image.network(
                          fotoUrl,
                          height: 84,
                          width: 84,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildRestoThumbFallback(),
                        )
                      : _buildRestoThumbFallback(),
                  if (!isBuka)
                    Container(
                      height: 84,
                      width: 84,
                      color: Colors.black.withOpacity(0.65),
                      alignment: Alignment.center,
                      child: const Text('TUTUP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                    ),
                  // PROMO BADGE OVERLAY
                  Positioned(
                    top: 0,
                    left: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: const BoxDecoration(
                        color: _brandRed,
                        borderRadius: BorderRadius.only(bottomRight: Radius.circular(8)),
                      ),
                      child: const Text('PROMO', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900)),
                    ),
                  )
                ],
              ),
            ),
            const SizedBox(width: 14),
            
            // INFORMASI RESTO
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    namaToko,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: isBuka ? _textPrimary : _textSecondary, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    kategori,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: _textSecondary, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  
                  // INFO JARAK & RATING BERSIH (TANPA MOTOR)
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 14, color: Color(0xFFFBBF24)),
                      const SizedBox(width: 2),
                      const Text('4.8', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _textPrimary)),
                      const SizedBox(width: 8),
                      Container(height: 3, width: 3, decoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Text(jarakStr, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
                      const SizedBox(width: 8),
                      Container(height: 3, width: 3, decoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Text(waktuStr, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  
                  // DISKON TEXT
                  Row(
                    children: [
                      const Icon(Icons.local_offer_rounded, size: 12, color: _brandRed),
                      const SizedBox(width: 4),
                      Text('Diskon 40%, min. transaksi 40rb', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey.shade700)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRestoThumbFallback() {
    return Container(
      height: 84,
      width: 84,
      color: _bgSlate,
      alignment: Alignment.center,
      child: const Icon(Icons.storefront_rounded, color: _textSecondary, size: 28),
    );
  }
}

// ============================================================================
// HALAMAN PENCARIAN & PEMILIHAN LOKASI (CLEAN MAP SEARCH UI)
// ============================================================================
class _PilihLokasiView extends StatefulWidget {
  final bool wajibDiisi;
  final String currentAddress;
  const _PilihLokasiView({required this.wajibDiisi, required this.currentAddress});

  @override
  State<_PilihLokasiView> createState() => _PilihLokasiViewState();
}

class _PilihLokasiViewState extends State<_PilihLokasiView> {
  static const Color _brandRed = Color(0xFFE52020);
  
  final TextEditingController _pencarianController = TextEditingController();
  final TextEditingController _detailController = TextEditingController();
  String _labelLokasi = 'Lokasi Antar';
  bool _isDetecting = false;
  double _lat = 0.0;
  double _lng = 0.0;

  @override
  void initState() {
    super.initState();
    if (widget.currentAddress.isNotEmpty) {
      _detailController.text = widget.currentAddress;
    }
  }

  Future<void> _lacakOtomatis() async {
    setState(() => _isDetecting = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw Exception('GPS Mati');

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Izin Ditolak');
      }

      final position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
      final placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final label = (place.subLocality?.trim().isNotEmpty == true ? place.subLocality! : (place.locality?.trim().isNotEmpty == true ? place.locality! : 'Titik Saat Ini')).trim();
        final detailParts = [place.street ?? '', place.subAdministrativeArea ?? ''].where((s) => s.trim().isNotEmpty).toList();
        
        setState(() {
          _labelLokasi = label;
          _lat = position.latitude;
          _lng = position.longitude;
          _pencarianController.text = label; // Auto fill search bar
          _detailController.text = detailParts.isNotEmpty ? detailParts.join(', ') : '${position.latitude}, ${position.longitude}';
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal melacak titik otomatis. Silakan ketik manual.')));
      }
    } finally {
      if (mounted) setState(() => _isDetecting = false);
    }
  }

  void _simpanDanKembali() {
    if (_pencarianController.text.trim().isNotEmpty) {
      _labelLokasi = _pencarianController.text.trim();
    }
    final detail = _detailController.text.trim();
    if (detail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Detail alamat wajib diisi.')));
      return;
    }

    Navigator.pop(context, {
      'label': _labelLokasi, 
      'detail': detail,
      'lat': _lat,
      'lng': _lng,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: widget.wajibDiisi
            ? const SizedBox() 
            : IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.black87),
                onPressed: () => Navigator.pop(context),
              ),
        title: const Text('Mau diantar ke mana?', style: TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.w800)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(70),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF5F6F8), 
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: TextField(
                controller: _pencarianController,
                autofocus: widget.wajibDiisi, // Auto focus saat halaman kebuka
                onChanged: (_) => setState((){}),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.location_on_rounded, color: _brandRed, size: 22),
                  suffixIcon: _pencarianController.text.isNotEmpty 
                      ? IconButton(
                          icon: const Icon(Icons.cancel, color: Colors.grey, size: 18),
                          onPressed: () => setState(() => _pencarianController.clear()),
                        )
                      : null,
                  hintText: 'Cari nama gedung, jalan, atau area...',
                  hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.normal),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // TOMBOL LOKASI SAAT INI (GAYA GRAB)
            InkWell(
              onTap: _isDetecting ? null : _lacakOtomatis,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.my_location_rounded, color: Color(0xFF009F3C)), // Ikon Hijau Lokasi
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        _isDetecting ? 'Sedang mencari lokasi...' : 'Gunakan lokasi saat ini',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF009F3C)),
                      ),
                    ),
                    if (_isDetecting) const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF009F3C))),
                  ],
                ),
              ),
            ),
            const Divider(height: 32, color: Color(0xFFF5F6F8), thickness: 2),
            
            const Text('Detail Alamat', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.black87)),
            const SizedBox(height: 4),
            Text('Tambahkan patokan agar driver mudah mencari.', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
            const SizedBox(height: 12),
            TextField(
              controller: _detailController,
              maxLines: 3,
              onChanged: (_) => setState((){}),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: 'Cth: Pagar hitam depan Indomaret, kos kamar no 5.',
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.normal),
                filled: true,
                fillColor: const Color(0xFFF5F6F8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _detailController.text.trim().isEmpty ? null : _simpanDanKembali,
              style: ElevatedButton.styleFrom(
                backgroundColor: _brandRed,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                elevation: 0,
              ),
              child: const Text('Simpan Lokasi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ),
    );
  }
}