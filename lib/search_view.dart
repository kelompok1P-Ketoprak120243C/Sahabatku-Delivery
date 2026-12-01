import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';

import 'ride_view.dart';
import 'send_order_view.dart';
import 'sahabat_food_view.dart';
import 'location_picker_view.dart';
import 'config/app_secrets.dart';

class SearchView extends StatefulWidget {
  const SearchView({super.key});

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  // Palet Warna Clean Light Sahabatku Delivery
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _softBlueBorder = Color(0xFFBAE6FD);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _emeraldGreen = Color(0xFF16A34A);
  static const Color _softGreenBg = Color(0xFFECFDF5);

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final String _googleApiKey = AppSecrets.googleMapsApiKey;

  String _searchQuery = "";
  bool _isLoading = false;
  List<dynamic> _searchResults = [];

  Position? _myLocation;
  Timer? _debounce;
  Timer? _hintTimer;
  final ValueNotifier<int> _hintNotifier = ValueNotifier<int>(0);

  final List<String> _animatedHints = const [
    'Ketik tujuan perjalananmu...',
    'Cari Kampus Polindra atau Stasiun...',
    'Cari alamat pengiriman paket...',
    'Cari rumah sakit, pasar, atau resto...',
  ];

  // Destinasi Populer Lokal dengan Koordinat Asli (Klik Langsung Jalan!)
  final List _popularDestinations = [
    {
      'name': 'Politeknik Negeri Indramayu (POLINDRA)',
      'address': 'Jl. Lohbener Lama No.08, Legok, Kec. Lohbener, Indramayu',
      'lat': -6.4087,
      'lng': 108.2815,
      'tag': 'Kampus',
    },
    {
      'name': 'Stasiun Jatibarang',
      'address': 'Jl. Mayor Sangun, Jatibarang, Kabupaten Indramayu',
      'lat': -6.4728,
      'lng': 108.3056,
      'tag': 'Transportasi',
    },
    {
      'name': 'Pasar Baru Jatibarang',
      'address': 'Jl. Raya Jatibarang - Karangampel, Bulak, Jatibarang',
      'lat': -6.4754,
      'lng': 108.3112,
      'tag': 'Pusat Niaga',
    },
    {
      'name': 'RS Mitra Plumbon Indramayu',
      'address': 'Jl. By Pass Raya Jatibarang, Widasari, Indramayu',
      'lat': -6.4589,
      'lng': 108.2844,
      'tag': 'Kesehatan',
    },
    {
      'name': 'Alun-Alun Indramayu',
      'address': 'Jl. Mayjen Sutoyo, Margadadi, Kec. Indramayu',
      'lat': -6.3262,
      'lng': 108.3228,
      'tag': 'Pusat Kota',
    },
  ];

  @override
  void initState() {
    super.initState();
    _getUserLocation();
    _hintTimer = Timer.periodic(const Duration(milliseconds: 3000), (_) {
      _hintNotifier.value = (_hintNotifier.value + 1) % _animatedHints.length;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _hintTimer?.cancel();
    _hintNotifier.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _getUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (mounted) {
        setState(() => _myLocation = position);
      }
    } catch (_) {}
  }

  void _onSearchChanged(String query) {
    final clean = query.trim();
    setState(() => _searchQuery = clean);

    if (clean.isEmpty) {
      setState(() {
        _searchResults = [];
        _isLoading = false;
      });
      return;
    }

    setState(() => _isLoading = true);

    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 550), () {
      _cariPakaiGoogleMaps(clean);
    });
  }

  Future<void> _cariPakaiGoogleMaps(String query) async {
    try {
      final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/place/textsearch/json?query=${Uri.encodeComponent(query)}&key=$_googleApiKey&region=id&language=id',
      );

      final response = await http.get(url);

      if (!mounted) return;

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        if (data['status'] == 'OK') {
          setState(() {
            _searchResults = data['results'] ?? [];
            _isLoading = false;
          });
        } else {
          setState(() {
            _searchResults = [];
            _isLoading = false;
          });
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _hitungJarak(double targetLat, double targetLon) {
    final double refLat = _myLocation?.latitude ?? -6.4726;
    final double refLon = _myLocation?.longitude ?? 108.3060;

    double distanceInMeters = Geolocator.distanceBetween(
      refLat,
      refLon,
      targetLat,
      targetLon,
    );

    double distanceInKm = distanceInMeters / 1000;
    return "${distanceInKm.toStringAsFixed(1)} km";
  }

  // =========================================================
  // INTEGRASI LANGSUNG KE KONFIRMASI RUTE RIDE VIEW
  // =========================================================
  void _bukaRuteKeLokasi({
    required String namaTempat,
    required double lat,
    required double lng,
  }) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => RideView(
          initialDestName: namaTempat,
          initialDestLatLng: LatLng(lat, lng),
        ),
      ),
    );
  }

  Future<void> _pilihTitikDariPeta() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const LocationPickerView(
          title: 'Pilih Tujuan di Peta',
        ),
      ),
    );

    if (result != null && mounted) {
      final String name = (result['name'] ?? 'Tujuan Terpilih').toString();
      final LatLng? latLng = result['latLng'] as LatLng?;
      if (latLng != null) {
        _bukaRuteKeLokasi(
          namaTempat: name,
          lat: latLng.latitude,
          lng: latLng.longitude,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgSlate,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: _textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Container(
          height: 44,
          margin: const EdgeInsets.only(right: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: _bgSlate,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: _searchQuery.isNotEmpty ? _brandBlue : _borderLight,
              width: _searchQuery.isNotEmpty ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: _brandBlue, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    if (_searchQuery.isEmpty)
                      IgnorePointer(
                        child: ValueListenableBuilder<int>(
                          valueListenable: _hintNotifier,
                          builder: (context, idx, _) {
                            final String h = _animatedHints[idx];
                            return AnimatedSwitcher(
                              duration: const Duration(milliseconds: 350),
                              transitionBuilder: (child, anim) {
                                return FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.5),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: child,
                                  ),
                                );
                              },
                              child: Text(
                                h,
                                key: ValueKey<String>(h),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      autofocus: true,
                      onChanged: _onSearchChanged,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ],
                ),
              ),
              if (_searchQuery.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    _searchController.clear();
                    _onSearchChanged("");
                  },
                  child: const Icon(
                    Icons.cancel_rounded,
                    color: _textSecondary,
                    size: 19,
                  ),
                ),
            ],
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderLight),
        ),
      ),
      body: _searchQuery.isEmpty
          ? _buildDiscoveryHome()
          : _isLoading
              ? _buildSearchSkeleton()
              : _buildDaftarHasil(),
    );
  }

  // =========================================================
  // TAMPILAN AWAL SAAT BELUM MENGETIK (CLEAN LIGHT DISCOVERY)
  // =========================================================
  Widget _buildDiscoveryHome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. PINTASAN PILIH LEWAT PETA & LAYANAN
          Row(
            children: [
              Expanded(
                child: _buildActionShortcut(
                  icon: Icons.map_outlined,
                  title: 'Pilih Lewat Peta',
                  subtitle: 'Geser pin lokasi',
                  accent: _brandBlue,
                  bg: _softBlueBg,
                  onTap: _pilihTitikDariPeta,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildActionShortcut(
                  icon: Icons.local_shipping_outlined,
                  title: 'Sahabat Send',
                  subtitle: 'Kirim paket instan',
                  accent: _emeraldGreen,
                  bg: _softGreenBg,
                  onTap: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SendOrderView(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 2. KATA KUNCI PENCARIAN CEPAT
          const Text(
            'Pencarian Populer',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildSearchChip('Politeknik Indramayu'),
              _buildSearchChip('Stasiun Jatibarang'),
              _buildSearchChip('Pasar Baru Jatibarang'),
              _buildSearchChip('RS Mitra Plumbon'),
              _buildSearchChip('Alun-Alun Indramayu'),
            ],
          ),
          const SizedBox(height: 24),

          // 3. DESTINASI REKOMENDASI SEKITAR (KLIK LANGSUNG HITUNG RUTE)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Destinasi Sekitar Anda',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary,
                ),
              ),
              Text(
                'Langsung Berangkat',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: _brandBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _popularDestinations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = _popularDestinations[index];
              final double lat = (item['lat'] as num).toDouble();
              final double lng = (item['lng'] as num).toDouble();
              final String jarak = _hitungJarak(lat, lng);

              return _buildLocationCard(
                namaTempat: item['name'].toString(),
                alamatLengkap: item['address'].toString(),
                tag: item['tag'].toString(),
                jarak: jarak,
                lat: lat,
                lng: lng,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionShortcut({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required Color bg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderLight),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: _textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchChip(String text) {
    return InkWell(
      onTap: () {
        _searchController.text = text;
        _searchController.selection = TextSelection.fromPosition(
          TextPosition(offset: text.length),
        );
        _onSearchChanged(text);
      },
      borderRadius: BorderRadius.circular(100),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: _borderLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.history_rounded,
              size: 15,
              color: _brandBlue,
            ),
            const SizedBox(width: 6),
            Text(
              text,
              style: const TextStyle(
                fontSize: 12.5,
                color: _textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HASIL PENCARIAN GOOGLE MAPS API
  // =========================================================
  Widget _buildDaftarHasil() {
    if (_searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _borderLight),
                ),
                child: const Icon(
                  Icons.location_off_outlined,
                  size: 36,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Lokasi "$_searchQuery" Tidak Ditemukan',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 15.5,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Coba gunakan kata kunci jalan yang lebih spesifik atau pilih titik langsung lewat peta.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _pilihTitikDariPeta,
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text(
                  'Pilih Titik di Peta',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _searchResults.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        var item = _searchResults[index];

        String namaTempat = (item['name'] ?? 'Lokasi').toString();
        String alamatLengkap = (item['formatted_address'] ?? '').toString();

        double lat =
            (item['geometry']?['location']?['lat'] as num?)?.toDouble() ??
                -6.4726;
        double lon =
            (item['geometry']?['location']?['lng'] as num?)?.toDouble() ??
                108.3060;

        String jarak = _hitungJarak(lat, lon);

        return _buildLocationCard(
          namaTempat: namaTempat,
          alamatLengkap: alamatLengkap,
          tag: 'Google Maps',
          jarak: jarak,
          lat: lat,
          lng: lon,
        );
      },
    );
  }

  Widget _buildLocationCard({
    required String namaTempat,
    required String alamatLengkap,
    required String tag,
    required String jarak,
    required double lat,
    required double lng,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _bukaRuteKeLokasi(
          namaTempat: namaTempat,
          lat: lat,
          lng: lng,
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _borderLight),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _softBlueBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _softBlueBorder),
                ),
                child: const Icon(
                  Icons.place_rounded,
                  color: _brandBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _bgSlate,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: _borderLight),
                          ),
                          child: Text(
                            tag,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: _textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '• $jarak',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _emeraldGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      namaTempat,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      alamatLengkap,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: _textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _softBlueBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Ke Sini',
                      style: TextStyle(
                        color: _brandBlue,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                    ),
                    SizedBox(width: 3),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: _brandBlue,
                      size: 13,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // SKELETON SHIMMER SAAT MENCARI LOKASI
  // =========================================================
  Widget _buildSearchSkeleton() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderLight),
        ),
        child: Shimmer.fromColors(
          baseColor: Colors.grey.shade200,
          highlightColor: Colors.grey.shade50,
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(width: 90, height: 10, color: Colors.white),
                    const SizedBox(height: 6),
                    Container(width: 160, height: 14, color: Colors.white),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      height: 11,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}