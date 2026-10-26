import 'dart:async'; // 👈 Tambahan buat Map Controller
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart'; // 👈 Wajib import Google Maps API
import 'finding_driver_view.dart';

class SendOrderView extends StatefulWidget {
  const SendOrderView({super.key});

  @override
  State<SendOrderView> createState() => _SendOrderViewState();
}

class _SendOrderViewState extends State<SendOrderView> {
  // --- KONTROLER TEKS ---
  final TextEditingController _jemputController = TextEditingController();
  final TextEditingController _patokanJemputController = TextEditingController();
  final TextEditingController _antarController = TextEditingController();
  final TextEditingController _patokanAntarController = TextEditingController();
  final TextEditingController _namaPenerimaController = TextEditingController();
  final TextEditingController _hpPenerimaController = TextEditingController();
  final TextEditingController _instruksiController = TextEditingController();

  // --- MAPS CONTROLLER ---
  final Completer<GoogleMapController> _mapController = Completer();
  
  // Titik awal kamera diarahkan ke pusat Jatibarang
  static const CameraPosition _initialCameraPosition = CameraPosition(
    target: LatLng(-6.473046, 108.314056),
    zoom: 15.5,
  );

  // --- STATE PILIHAN ---
  String _kategoriTerpilih = 'Dokumen';
  String _beratTerpilih = 'Kecil (< 5kg)';
  int _hargaEstimasi = 15000; 
  bool _isLoading = false;

  // --- BRAND COLORS ---
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _darkText = const Color(0xFF1E293B);
  final Color _greyText = const Color(0xFF94A3B8);
  final Color _inputBg = const Color(0xFFF8FAFC);

  final List<String> _kategoriList = ['Dokumen', 'Makanan', 'Pakaian', 'Pecah Belah', 'Lainnya'];
  final List<String> _beratList = ['Kecil (< 5kg)', 'Sedang (5-15kg)'];

  Future<void> _pesanSahabatSend() async {
    if (_jemputController.text.isEmpty || _antarController.text.isEmpty || 
        _namaPenerimaController.text.isEmpty || _hpPenerimaController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Alamat dan Data Penerima wajib diisi ya cuy!'), backgroundColor: Colors.red
      ));
      return;
    }

    setState(() => _isLoading = true);

    try {
      User? user = FirebaseAuth.instance.currentUser;
      String uid = user?.uid ?? 'cust_unknown';

      String namaPengirim = 'Pelanggan';
      var custDoc = await FirebaseFirestore.instance.collection('customers').doc(uid).get();
      if (custDoc.exists) namaPengirim = custDoc.data()?['nama'] ?? 'Pelanggan';

      String orderId = 'SND-${DateTime.now().millisecondsSinceEpoch}';

      await FirebaseFirestore.instance.collection('orders').doc(orderId).set({
        'id_order': orderId,
        'id_customer': uid,
        'tipe_layanan': 'send',
        'status': 'mencari_driver',
        'harga': _hargaEstimasi,
        'metode_pembayaran': 'SahabatPay', 
        'timestamp': FieldValue.serverTimestamp(),
        
        'nama_pengirim': namaPengirim,
        'lokasi_jemput': _jemputController.text.trim(),
        'patokan_jemput': _patokanJemputController.text.trim(),
        
        'nama_penerima': _namaPenerimaController.text.trim(),
        'hp_penerima': _hpPenerimaController.text.trim(),
        'lokasi_antar': _antarController.text.trim(),
        'patokan_tujuan': _patokanAntarController.text.trim(),
        
        'kategori_barang': _kategoriTerpilih,
        'estimasi_berat': _beratTerpilih,
        'instruksi_khusus': _instruksiController.text.trim(),
        
        'foto_pickup': '',
        'foto_dropoff': '',
        'penerima_aktual': '',
      });

      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const FindingDriverView()));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Gagal buat pesanan: $e'), backgroundColor: Colors.red
      ));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircleAvatar(
            backgroundColor: Colors.white,
            child: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
      ),
      
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -5))],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Pembayaran', style: TextStyle(color: _greyText, fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('Rp $_hargaEstimasi', style: TextStyle(color: _darkText, fontSize: 22, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandBlue, foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0,
                    ),
                    onPressed: _isLoading ? null : _pesanSahabatSend,
                    child: _isLoading
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                        : const Text('Pesan Sekarang', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),

      body: Stack(
        children: [
          // ==========================================
          // 1. HEADER PETA (SEKARANG LIVE GOOGLE MAPS)
          // ==========================================
          Positioned(
            top: 0, left: 0, right: 0,
            height: screenHeight * 0.40, // Tinggi dipasin biar smooth di bawah form
            child: GoogleMap(
              mapType: MapType.normal,
              initialCameraPosition: _initialCameraPosition,
              zoomControlsEnabled: false,
              myLocationButtonEnabled: false,
              compassEnabled: false,
              mapToolbarEnabled: false,
              onMapCreated: (GoogleMapController controller) {
                _mapController.complete(controller);
              },
            ),
          ),

          // 2. KARTU FORM OVERLAPPING
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  SizedBox(height: screenHeight * 0.18), 

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                              child: const Icon(Icons.local_shipping_rounded, color: Color(0xFF10B981), size: 24),
                            ),
                            const SizedBox(width: 12),
                            Text('Sahabat Send', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _darkText, letterSpacing: -0.5)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Kirim barang dengan aman dan cepat di area Jatibarang.', style: TextStyle(color: _greyText, fontSize: 14)),
                        const SizedBox(height: 32),

                        Text('Rute Pengiriman', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _darkText)),
                        const SizedBox(height: 16),
                        _buildLocationInput(
                          icon: Icons.my_location_rounded, iconColor: _brandBlue,
                          title: 'Lokasi Pengambilan', controller: _jemputController, hint: 'Contoh: Jl. Mayor Dasuki No. 12',
                          patokanController: _patokanJemputController,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 22, top: 4, bottom: 4),
                          child: Container(width: 2, height: 24, color: Colors.grey.shade300),
                        ),
                        _buildLocationInput(
                          icon: Icons.location_on_rounded, iconColor: Colors.red,
                          title: 'Lokasi Tujuan', controller: _antarController, hint: 'Cari alamat tujuan...',
                          patokanController: _patokanAntarController,
                        ),
                        
                        Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Divider(color: Colors.grey.shade100, thickness: 2)),

                        Text('Detail Penerima', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _darkText)),
                        const SizedBox(height: 16),
                        _buildTextField(controller: _namaPenerimaController, hintText: 'Nama Penerima', icon: Icons.person_outline_rounded),
                        const SizedBox(height: 12),
                        _buildTextField(controller: _hpPenerimaController, hintText: 'Nomor WhatsApp (Cth: 0812...)', icon: Icons.phone_outlined, keyboardType: TextInputType.phone),

                        Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Divider(color: Colors.grey.shade100, thickness: 2)),

                        Text('Detail Paket', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _darkText)),
                        const SizedBox(height: 16),
                        
                        Text('Kategori Barang', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _greyText)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8, runSpacing: 8,
                          children: _kategoriList.map((kat) => _buildChip(
                            label: kat, 
                            isSelected: _kategoriTerpilih == kat, 
                            onTap: () => setState(() => _kategoriTerpilih = kat)
                          )).toList(),
                        ),
                        const SizedBox(height: 20),

                        Text('Estimasi Berat', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _greyText)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8, runSpacing: 8,
                          children: _beratList.map((berat) => _buildChip(
                            label: berat, 
                            isSelected: _beratTerpilih == berat, 
                            onTap: () => setState(() => _beratTerpilih = berat)
                          )).toList(),
                        ),
                        const SizedBox(height: 20),

                        _buildTextField(
                          controller: _instruksiController, 
                          hintText: 'Instruksi khusus (Cth: Jangan dibanting)', 
                          icon: Icons.edit_note_rounded,
                        ),
                        
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.orange.shade200)),
                          child: const Row(
                            children: [
                              Icon(Icons.info_outline_rounded, color: Colors.orange),
                              SizedBox(width: 12),
                              Expanded(child: Text('Driver akan memotret barang saat dijemput & diantar untuk keamanan paket Anda.', style: TextStyle(fontSize: 12, color: Colors.orange))),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40), 
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // WIDGET KUSTOM HELPER
  // ==========================================

  Widget _buildLocationInput({
    required IconData icon, required Color iconColor, required String title, 
    required TextEditingController controller, required String hint,
    required TextEditingController patokanController,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Icon(icon, color: iconColor, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _greyText)),
              const SizedBox(height: 4),
              TextField(
                controller: controller,
                style: TextStyle(fontWeight: FontWeight.bold, color: _darkText, fontSize: 15),
                decoration: InputDecoration(
                  hintText: hint, hintStyle: TextStyle(fontWeight: FontWeight.normal, color: Colors.grey.shade400),
                  border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
              TextField(
                controller: patokanController,
                style: TextStyle(fontSize: 13, color: _darkText),
                decoration: InputDecoration(
                  hintText: '+ Tambah patokan / detail lokasi', hintStyle: TextStyle(color: _brandBlue.withOpacity(0.6), fontSize: 13),
                  border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 4),
                ),
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildTextField({required TextEditingController controller, required String hintText, required IconData icon, TextInputType keyboardType = TextInputType.text}) {
    return TextField(
      controller: controller, keyboardType: keyboardType,
      style: TextStyle(color: _darkText, fontWeight: FontWeight.w600, fontSize: 14),
      decoration: InputDecoration(
        hintText: hintText, hintStyle: TextStyle(color: _greyText, fontWeight: FontWeight.normal),
        prefixIcon: Icon(icon, color: _greyText, size: 22),
        filled: true, fillColor: _inputBg,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _brandBlue, width: 1.5)),
      ),
    );
  }

  Widget _buildChip({required String label, required bool isSelected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _brandBlue : _inputBg,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: isSelected ? _brandBlue : Colors.grey.shade200),
        ),
        child: Text(
          label,
          style: TextStyle(color: isSelected ? Colors.white : _greyText, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, fontSize: 13),
        ),
      ),
    );
  }
}