import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class SahabatFoodView extends StatefulWidget {
  const SahabatFoodView({super.key});

  @override
  State<SahabatFoodView> createState() => _SahabatFoodViewState();
}

class _SahabatFoodViewState extends State<SahabatFoodView> {
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _bgGrey = const Color(0xFFF7F9FC);
  final Color _textDark = const Color(0xFF1C1C1C);

  String _namaLokasi = "Mengecek Lokasi...";
  String _detailLokasi = "Mohon tunggu sebentar...";
  String _selectedRadio = ""; 

  @override
  void initState() {
    super.initState();
    _cekStatusGPS();
  }

  // FUNGSI CEK GPS DAN TARIK ALAMAT ASLI
  Future<void> _cekStatusGPS() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _tampilkanModalLokasi();
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _tampilkanModalLokasi();
        return;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      _tampilkanModalLokasi();
      return;
    }

    // JIKA GPS NYALA: Ubah tulisan jadi loading bentar
    setState(() {
      _namaLokasi = "Melacak titik...";
      _detailLokasi = "Mencari alamat...";
    });

    try {
      // 1. Tarik koordinat (Latitude & Longitude) akurasi tinggi
      Position position = await Geolocator.getCurrentPosition(
  locationSettings: const LocationSettings(
    accuracy: LocationAccuracy.high,
  ),
);

    // 2. Terjemahkan koordinat jadi alamat (Reverse Geocoding)
    List<Placemark> placemarks = await placemarkFromCoordinates(
      position.latitude,
      position.longitude,
    );

    if (placemarks.isNotEmpty) {
      Placemark place = placemarks[0];
      
      setState(() {
        // Nama Lokasi ngambil dari nama Desa/Kelurahan atau Kecamatan
        _namaLokasi = place.subLocality ?? place.locality ?? "Lokasi Saat Ini";
        
        // Detail Lokasi ngambil dari Nama Jalan + Kabupaten/Kota
        String jalan = place.street ?? "";
        String kota = place.subAdministrativeArea ?? "";
        
        _detailLokasi = "$jalan, $kota"; 
      });
    }
    } catch (e) {
      // Kalau gagal (misal sinyal jelek), balikin ke mode pop-up manual
      setState(() {
        _namaLokasi = "Gagal melacak";
        _detailLokasi = "Tap untuk pilih manual";
      });
      _tampilkanModalLokasi();
    }
  }

  void _tampilkanModalLokasi() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return StatefulBuilder( 
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
              child: Container(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40, height: 4,
                        decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text('Pilih lokasi pengantaran', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black)),
                    const SizedBox(height: 20),

                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_off_rounded, color: Colors.black54),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Aktifkan lokasi?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                const SizedBox(height: 4),
                                Text('Biar rekomendasi resto makin akurat buatmu.', style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.3)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () async {
                              Navigator.pop(context); 
                              await Geolocator.requestPermission(); 
                              _cekStatusGPS(); // Manggil fungsi pelacak lagi
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _brandBlue.withOpacity(0.1), 
                              foregroundColor: _brandBlue, 
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                            ),
                            child: const Text('Aktifkan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            title: const Text('Rumah', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            subtitle: const Text('Jl. Melati No. 123, Komplek Perumahan Indah...', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13)),
                            trailing: Radio<String>(
                              value: 'rumah',
                              groupValue: _selectedRadio,
                              activeColor: _brandBlue, 
                              onChanged: (val) => setModalState(() => _selectedRadio = val!),
                            ),
                            onTap: () => setModalState(() => _selectedRadio = 'rumah'),
                          ),
                          Divider(height: 1, color: Colors.grey.shade200),
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            title: const Text('Kantor', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            subtitle: const Text('Gedung Sudirman Tower, Lt. 5, Jl. Jendral Su...', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13)),
                            trailing: Radio<String>(
                              value: 'kantor',
                              groupValue: _selectedRadio,
                              activeColor: _brandBlue, 
                              onChanged: (val) => setModalState(() => _selectedRadio = val!),
                            ),
                            onTap: () => setModalState(() => _selectedRadio = 'kantor'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: TextField(
                        decoration: InputDecoration(
                          icon: Icon(Icons.radio_button_checked, color: _brandBlue, size: 20),
                          suffixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
                          hintText: 'Cari alamat lain...',
                          hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _selectedRadio.isEmpty ? null : () {
                          setState(() {
                            if (_selectedRadio == 'rumah') {
                              _namaLokasi = "Rumah";
                              _detailLokasi = "Jl. Melati No. 123...";
                            } else if (_selectedRadio == 'kantor') {
                              _namaLokasi = "Kantor";
                              _detailLokasi = "Gedung Sudirman Tower...";
                            }
                          });
                          Navigator.pop(context); 
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _selectedRadio.isEmpty ? Colors.grey.shade200 : _brandBlue, 
                          foregroundColor: _selectedRadio.isEmpty ? Colors.grey : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                        ),
                        child: Text('Konfirmasi', style: TextStyle(fontSize: 15, fontWeight: _selectedRadio.isEmpty ? FontWeight.normal : FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. APP BAR
          SliverAppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            pinned: true,
            floating: true,
            expandedHeight: 125,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.black87),
              onPressed: () => Navigator.pop(context),
            ),
            title: GestureDetector(
              onTap: _tampilkanModalLokasi, 
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_namaLokasi, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
                  Row(
                    children: [
                      // Pake Expanded biar kalau nama jalannya kepanjangan gak bikin error kuning-hitam di layar
                      Expanded(
                        child: Text(_detailLokasi, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: _textDark, fontWeight: FontWeight.w800)),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Colors.red),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(icon: const Icon(Icons.favorite_border_rounded, color: Colors.black87), onPressed: (){}),
              IconButton(icon: const Icon(Icons.receipt_long_rounded, color: Colors.black87), onPressed: (){}),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(65),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
                      const Expanded(child: Text('Lagi mau mamam apa?', style: TextStyle(color: Colors.grey, fontSize: 13))),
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

          // 2. KONTEN ATAS
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                _buildCategoriesGrid(),
                const SizedBox(height: 24),
                _buildFlashSaleBanner(),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Resto di sekitarmu', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textDark, letterSpacing: -0.5)),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),

          // 3. LIST RESTORAN
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('merchants').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40.0), child: Center(child: CircularProgressIndicator())));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                 return const SliverToBoxAdapter(child: Center(child: Text('Belum ada resto buka.', style: TextStyle(color: Colors.grey))));
              }
              var merchants = snapshot.data!.docs;
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    var data = merchants[index].data() as Map<String, dynamic>;
                    return _buildRestoListItem(data);
                  },
                  childCount: merchants.length,
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 100)), 
        ],
      ),
    );
  }

  Widget _buildCategoriesGrid() {
    List<Map<String, dynamic>> cats = [
      {'icon': '🍗', 'title': 'Ayam'},
      {'icon': '🍚', 'title': 'Aneka Nasi'},
      {'icon': '🥟', 'title': 'Jajanan'},
      {'icon': '🧋', 'title': 'Minuman'},
      {'icon': '🍔', 'title': 'Cepat Saji'},
      {'icon': '🍜', 'title': 'Bakso & Soto'},
      {'icon': '🔥', 'title': 'Terlaris'},
      {'icon': '⭐', 'title': 'Terdekat'},
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 0.85
      ),
      itemCount: cats.length,
      itemBuilder: (context, index) {
        return Column(
          children: [
            Container(
              height: 55, width: 55,
              decoration: BoxDecoration(color: _bgGrey, shape: BoxShape.circle, border: Border.all(color: Colors.grey.shade200)),
              child: Center(child: Text(cats[index]['icon'], style: const TextStyle(fontSize: 28))),
            ),
            const SizedBox(height: 8),
            Text(cats[index]['title'], textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black87)),
          ],
        );
      },
    );
  }

  Widget _buildFlashSaleBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      width: double.infinity,
      height: 140,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          const Positioned(
            left: 20, top: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🔥 FLASH SALE 10.10', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, fontStyle: FontStyle.italic)),
                SizedBox(height: 4),
                Text('Diskon s.d 70%, sikaaat!', style: TextStyle(color: Colors.white, fontSize: 12)),
              ],
            ),
          ),
          Positioned(
            right: 20, bottom: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100)),
              child: const Text('Cek Sekarang', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildRestoListItem(Map<String, dynamic> data) {
    String namaToko = data['nama_toko'] ?? 'Resto Sahabatku';
    bool isBuka = data['status_buka'] ?? false;
    
    return InkWell(
      onTap: () {},
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  height: 100, width: 100,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: _bgGrey,
                    image: const DecorationImage(
                      image: NetworkImage('https://images.unsplash.com/photo-1626082927389-6cd097cdc6ec?auto=format&fit=crop&w=300&q=80'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                if (!isBuka)
                  Container(
                    height: 100, width: 100,
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(16)),
                    child: const Center(child: Text('TUTUP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14))),
                  ),
                Positioned(
                  bottom: -6, left: 24,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(100), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4)]),
                    child: const Row(
                      children: [
                        Icon(Icons.star_rounded, size: 14, color: Colors.orange),
                        Text(' 4.8', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                )
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(namaToko, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: isBuka ? _textDark : Colors.grey)),
                  const SizedBox(height: 4),
                  Text('Aneka Nasi, Cepat Saji, Ayam', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.motorcycle_rounded, size: 14, color: Colors.green.shade700),
                      const SizedBox(width: 4),
                      Text('Ongkir Rp10.000', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green.shade700)),
                      Text(' • 20-30 min', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.red.shade100)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_offer_rounded, size: 12, color: Colors.red),
                        const SizedBox(width: 4),
                        const Text('Diskon 30%, maks. 15rb', style: TextStyle(fontSize: 10, color: Colors.red, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}