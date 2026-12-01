import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class KonfirmasiPesananView extends StatefulWidget {
  final String merchantId; // Ditambahkan agar tahu ID tokonya
  final Map<String, dynamic> merchantData;
  final String deliveryAddress;
  final Map<String, int> qtyByMenuId;
  final Map<String, Map<String, dynamic>> menuCacheById;
  final int totalHargaMenu;

  const KonfirmasiPesananView({
    super.key,
    required this.merchantId,
    required this.merchantData,
    required this.deliveryAddress,
    required this.qtyByMenuId,
    required this.menuCacheById,
    required this.totalHargaMenu,
  });

  @override
  State<KonfirmasiPesananView> createState() => _KonfirmasiPesananViewState();
}

class _KonfirmasiPesananViewState extends State<KonfirmasiPesananView> {
  // Palet Warna Clean & Modern (Tema Biru)
  static const Color _brandBlue = Color(0xFF0085FF); 
  static const Color _bgSlate = Color(0xFFF4F7FA);
  static const Color _textPrimary = Color(0xFF1C1C1C);
  static const Color _textSecondary = Color(0xFF757575);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _successGreen = Color(0xFF009F3C);
  static const Color _dangerRed = Color(0xFFE52020);

  final TextEditingController _catatanController = TextEditingController();
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  bool _isLoadingData = true;
  String _metodePembayaran = 'Cash / Tunai';
  
  double _jarakKm = 0.0;
  int _ongkosKirim = 0;
  final int _biayaLayanan = 1000;
  int _diskon = 0;
  int _saldoSahabatPay = 0;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userLat = prefs.getDouble('sahabat_food_lat') ?? 0.0;
      final userLng = prefs.getDouble('sahabat_food_lng') ?? 0.0;

      final mLat = (widget.merchantData['lat'] is num) ? (widget.merchantData['lat'] as num).toDouble() : 0.0;
      final mLng = (widget.merchantData['lng'] is num) ? (widget.merchantData['lng'] as num).toDouble() : 0.0;

      double distanceKm = 0.0;
      if (userLat != 0.0 && mLat != 0.0) {
        distanceKm = Geolocator.distanceBetween(userLat, userLng, mLat, mLng) / 1000;
      }
      
      final ongkir = _hitungOngkosKirim(distanceKm);

      int saldoUser = 0;
      if (_uid.isNotEmpty) {
        final docUser = await FirebaseFirestore.instance.collection('customers').doc(_uid).get();
        if (docUser.exists) {
          saldoUser = (docUser.data()?['saldo'] ?? 0) as int;
        }
      }

      if (mounted) {
        setState(() {
          _jarakKm = distanceKm;
          _ongkosKirim = ongkir;
          _saldoSahabatPay = saldoUser;
          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingData = false);
      }
    }
  }

  int _hitungOngkosKirim(double jarakKm) {
    if (jarakKm == 0.0) return 10000; 
    int tarifDasar = 10000;
    if (jarakKm > 4.0) {
      int sisaKm = (jarakKm - 4.0).ceil();
      tarifDasar += (sisaKm * 2000);
    }
    return tarifDasar;
  }

  int get _totalPembayaran => widget.totalHargaMenu + _ongkosKirim + _biayaLayanan - _diskon;

  String _formatRupiah(num nominal) {
    return NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0).format(nominal);
  }

  void _pilihMetodePembayaran() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        final saldoCukup = _saldoSahabatPay >= _totalPembayaran;

        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pilih Metode Pembayaran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary)),
              const SizedBox(height: 16),
              
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.money_rounded, color: _successGreen, size: 28),
                title: const Text('Cash / Tunai', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                subtitle: Text('Bayar langsung ke driver', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                trailing: _metodePembayaran == 'Cash / Tunai'
                    ? const Icon(Icons.check_circle_rounded, color: _brandBlue)
                    : const Icon(Icons.circle_outlined, color: _borderLight),
                onTap: () {
                  setState(() => _metodePembayaran = 'Cash / Tunai');
                  Navigator.pop(context);
                },
              ),
              
              const Divider(height: 16, color: _borderLight),
              
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.account_balance_wallet_rounded, color: _brandBlue, size: 28),
                title: const Text('SahabatPay', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saldo: ${_formatRupiah(_saldoSahabatPay)}',
                      style: TextStyle(
                        fontSize: 12, 
                        fontWeight: FontWeight.w600,
                        color: saldoCukup ? _textSecondary : _dangerRed,
                      ),
                    ),
                    if (!saldoCukup)
                      const Text('Saldo tidak mencukupi', style: TextStyle(fontSize: 11, color: _dangerRed)),
                  ],
                ),
                trailing: _metodePembayaran == 'SahabatPay'
                    ? const Icon(Icons.check_circle_rounded, color: _brandBlue)
                    : const Icon(Icons.circle_outlined, color: _borderLight),
                onTap: () {
                  if (saldoCukup) {
                    setState(() => _metodePembayaran = 'SahabatPay');
                    Navigator.pop(context);
                  }
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Future<void> _buatPesanan() async {
    if (_uid.isEmpty) return;

    // Tampilkan loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator(color: _brandBlue)),
    );

    try {
      final orderRef = FirebaseFirestore.instance.collection('orders').doc();
      final userRef = FirebaseFirestore.instance.collection('customers').doc(_uid);
      
      // Siapkan data item pesanan dari keranjang
      List orderItems = [];
      widget.qtyByMenuId.forEach((menuId, qty) {
        if (qty > 0) {
          final item = widget.menuCacheById[menuId];
          if (item != null) {
            orderItems.add({
              'id_menu': menuId,
              'nama': item['nama'] ?? 'Item',
              'harga': item['harga'] ?? 0,
              'qty': qty,
            });
          }
        }
      });

      // Tarik nama customer dari database agar muncul di layar Merchant
      final userSnapshot = await userRef.get();
      final namaCustomer = userSnapshot.data()?['nama'] ?? 'Pelanggan Sahabatku';

      // Eksekusi Pemesanan & Pemotongan Saldo
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        if (_metodePembayaran == 'SahabatPay') {
          DocumentSnapshot userDoc = await transaction.get(userRef);
          int saldoSekarang = (userDoc.data() as Map<String, dynamic>)['saldo'] ?? 0;
          
          if (saldoSekarang < _totalPembayaran) {
            throw Exception('Saldo SahabatPay tidak mencukupi!');
          }
          
          // Potong saldo
          transaction.update(userRef, {'saldo': saldoSekarang - _totalPembayaran});
        }

        // Simpan dokumen pesanan baru
        transaction.set(orderRef, {
          'id_customer': _uid,
          'id_merchant': widget.merchantId, // Diambil dari variabel baru
          'nama_customer': namaCustomer,
          'nama_toko': widget.merchantData['nama_toko'] ?? widget.merchantData['nama_resto'],
          'items': orderItems,
          'total_harga': _totalPembayaran,
          'harga_makanan': widget.totalHargaMenu,
          'ongkos_kirim': _ongkosKirim,
          'biaya_layanan': _biayaLayanan,
          'diskon': _diskon,
          'metode_pembayaran': _metodePembayaran,
          'catatan': _catatanController.text.trim(),
          'alamat_pengantaran': widget.deliveryAddress,
          'status': 'MENUNGGU', // Status awal masuk ke layar Merchant
          'created_at': FieldValue.serverTimestamp(),
        });
      });

      if (mounted) Navigator.pop(context); // Tutup loading

      // TODO: Navigasi ke halaman Lacak Pesanan (Order Tracking)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pesanan berhasil dibuat!'), backgroundColor: _successGreen),
        );
        // Sementara kita arahkan pop kembali ke beranda
        Navigator.popUntil(context, (route) => route.isFirst);
      }

    } catch (e) {
      if (mounted) Navigator.pop(context); // Tutup loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat pesanan: ${e.toString().replaceAll("Exception: ", "")}'), backgroundColor: _dangerRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingData) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator(color: _brandBlue)),
      );
    }

    final namaToko = (widget.merchantData['nama_toko'] ?? widget.merchantData['nama_resto'] ?? 'Restoran').toString();

    return Scaffold(
      backgroundColor: _bgSlate,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Konfirmasi Pesanan',
          style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.3),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(top: BorderSide(color: _borderLight)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, -4))
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Pembayaran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textSecondary)),
                  Text(_formatRupiah(_totalPembayaran), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary)),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _buatPesanan,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                  ),
                  child: const Text('Pesan Sekarang', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. ALAMAT PENGANTARAN
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Alamat Pengantaran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _textPrimary)),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.location_on_rounded, color: _brandBlue, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.deliveryAddress,
                          style: const TextStyle(fontSize: 14, color: _textSecondary, height: 1.4, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2. RINCIAN PESANAN
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(namaToko, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _textPrimary)),
                  const Divider(height: 24, color: _borderLight),
                  
                  // LIST ITEM
                  ...widget.qtyByMenuId.entries.map((entry) {
                    final menuId = entry.key;
                    final qty = entry.value;
                    if (qty <= 0) return const SizedBox.shrink();

                    final item = widget.menuCacheById[menuId];
                    if (item == null) return const SizedBox.shrink();

                    final namaItem = (item['nama'] ?? 'Item').toString();
                    final harga = (item['harga'] is num) ? (item['harga'] as num).toInt() : int.tryParse((item['harga'] ?? '0').toString()) ?? 0;
                    final totalItem = harga * qty;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: _bgSlate, borderRadius: BorderRadius.circular(6)),
                            child: Text('${qty}x', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: _brandBlue)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(namaItem, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textPrimary)),
                          ),
                          Text(_formatRupiah(totalItem), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textPrimary)),
                        ],
                      ),
                    );
                  }),
                  
                  // CATATAN
                  const SizedBox(height: 4),
                  TextField(
                    controller: _catatanController,
                    decoration: InputDecoration(
                      hintText: 'Cth: Nggak pakai daun bawang ya.',
                      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                      prefixIcon: const Icon(Icons.edit_note_rounded, color: _textSecondary),
                      filled: true,
                      fillColor: _bgSlate,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                ],
              ),
            ),

            // 3. PROMO
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () {},
                child: Row(
                  children: [
                    const Icon(Icons.local_offer_rounded, color: _brandBlue),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Makin hemat pakai promo', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textPrimary)),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: _textSecondary),
                  ],
                ),
              ),
            ),

            // 4. METODE PEMBAYARAN
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        _metodePembayaran == 'SahabatPay' ? Icons.account_balance_wallet_rounded : Icons.money_rounded, 
                        color: _metodePembayaran == 'SahabatPay' ? _brandBlue : _successGreen,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Metode Pembayaran', style: TextStyle(fontSize: 11, color: _textSecondary, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(_metodePembayaran, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textPrimary)),
                        ],
                      ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: _pilihMetodePembayaran,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _brandBlue,
                      side: const BorderSide(color: _brandBlue),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Ganti', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  ),
                ],
              ),
            ),

            // 5. RINGKASAN PEMBAYARAN
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ringkasan Pembayaran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _textPrimary)),
                  const SizedBox(height: 16),
                  _buildRingkasanRow('Harga Makanan', _formatRupiah(widget.totalHargaMenu)),
                  const SizedBox(height: 10),
                  _buildRingkasanRow(
                    'Ongkos Kirim (${_jarakKm > 0 ? '${_jarakKm.toStringAsFixed(1)} km' : '-'})', 
                    _formatRupiah(_ongkosKirim)
                  ),
                  const SizedBox(height: 10),
                  _buildRingkasanRow('Biaya Layanan', _formatRupiah(_biayaLayanan)),
                  
                  if (_diskon > 0) ...[
                    const SizedBox(height: 10),
                    _buildRingkasanRow('Diskon', '-${_formatRupiah(_diskon)}', isDiscount: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRingkasanRow(String label, String value, {bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: _textSecondary, fontWeight: FontWeight.w500)),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isDiscount ? FontWeight.w800 : FontWeight.w700,
            color: isDiscount ? _successGreen : _textPrimary,
          ),
        ),
      ],
    );
  }
}