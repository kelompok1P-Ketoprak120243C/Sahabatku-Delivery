import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import 'ride_view.dart';
import 'send_order_view.dart';
import 'sahabat_food_view.dart';

class PromoVoucherView extends StatefulWidget {
  final String? initialServiceFilter;
  final bool isPickerMode;

  const PromoVoucherView({
    super.key,
    this.initialServiceFilter,
    this.isPickerMode = false,
  });

  @override
  State<PromoVoucherView> createState() => _PromoVoucherViewState();
}

class _PromoVoucherViewState extends State<PromoVoucherView> {
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _softBlueBorder = Color(0xFFBAE6FD);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _emeraldGreen = Color(0xFF16A34A);
  static const Color _softGreenBg = Color(0xFFECFDF5);
  static const Color _amberOrange = Color(0xFFD97706);
  static const Color _softAmberBg = Color(0xFFFEF3C7);

  final TextEditingController _codeInputCtrl = TextEditingController();
  late final Stream<QuerySnapshot> _vouchersStream;
  String _selectedFilter = 'ALL';

  // Voucher default apabila Admin belum menambahkan voucher di Firestore
  final List _defaultVouchers = [
    {
      'kode': 'HEMATRIDE5K',
      'judul': 'Diskon Perjalanan Sahabat Ride Rp 5.000',
      'deskripsi':
          'Potongan langsung Rp 5.000 khusus pembayaran non-tunai SahabatPay.',
      'layanan': 'RIDE',
      'tipe_potongan': 'nominal',
      'nilai_potongan': 5000,
      'maks_potongan': 5000,
      'min_belanja': 12000,
      'khusus_sahabatpay': true,
      'kuota': 100,
      'is_active': true,
    },
    {
      'kode': 'KIRIMHEMAT',
      'judul': 'Potongan Ongkir Sahabat Send Rp 4.000',
      'deskripsi':
          'Kirim dokumen & paket dalam kota lebih hemat dengan SahabatPay.',
      'layanan': 'SEND',
      'tipe_potongan': 'nominal',
      'nilai_potongan': 4000,
      'maks_potongan': 4000,
      'min_belanja': 12000,
      'khusus_sahabatpay': true,
      'kuota': 80,
      'is_active': true,
    },
    {
      'kode': 'MAKANPUAS50',
      'judul': 'Diskon Kuliner Sahabat Food 50%',
      'deskripsi':
          'Diskon 50% (maks. Rp 10.000) untuk pesan kuliner UMKM lokal.',
      'layanan': 'FOOD',
      'tipe_potongan': 'persen',
      'nilai_potongan': 50,
      'maks_potongan': 10000,
      'min_belanja': 20000,
      'khusus_sahabatpay': true,
      'kuota': 50,
      'is_active': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialServiceFilter != null) {
      _selectedFilter = widget.initialServiceFilter!.toUpperCase();
    }
    _vouchersStream =
        FirebaseFirestore.instance.collection('vouchers').snapshots();
  }

  @override
  void dispose() {
    _codeInputCtrl.dispose();
    super.dispose();
  }

  String _formatRupiah(num number) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(number);
  }

  void _gunakanVoucher(Map item) {
    final String kode = (item['kode'] ?? '').toString();
    final String layanan = (item['layanan'] ?? 'ALL').toString().toUpperCase();

    if (widget.isPickerMode) {
      Navigator.pop(context, item);
      return;
    }

    Clipboard.setData(ClipboardData(text: kode));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Kode voucher $kode berhasil disalin! Silakan gunakan saat memesan.',
        ),
        backgroundColor: _emeraldGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );

    if (layanan == 'SEND') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const SendOrderView()),
      );
    } else if (layanan == 'FOOD') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const SahabatFoodView()),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const RideView()),
      );
    }
  }

  void _tampilkanDetailSyaratModal(Map item) {
    final String kode = (item['kode'] ?? '-').toString();
    final String judul = (item['judul'] ?? 'Promo Sahabatku').toString();
    final String deskripsi = (item['deskripsi'] ?? '').toString();
    final String layanan = (item['layanan'] ?? 'ALL').toString().toUpperCase();
    final int minBelanja = (item['min_belanja'] as num?)?.toInt() ?? 0;
    final bool khususSahabatPay = item['khusus_sahabatpay'] != false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'KODE: $kode',
                    style: const TextStyle(
                      color: _brandBlue,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  judul,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                if (deskripsi.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    deskripsi,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: _textSecondary,
                    ),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, color: _borderLight),
                ),
                const Text(
                  'Syarat & Ketentuan Penggunaan:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '• Berlaku untuk layanan: ${layanan == 'ALL' ? 'Semua Layanan Sahabatku' : 'Sahabat $layanan'}\n'
                  '• Minimal nilai transaksi: ${_formatRupiah(minBelanja)}\n'
                  '• Metode pembayaran: ${khususSahabatPay ? 'Wajib menggunakan saldo SahabatPay' : 'SahabatPay & Tunai'}\n'
                  '• Subsidi penuh Sahabatku Delivery (Tidak mengurangi pendapatan mitra pengemudi).',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: _textSecondary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _gunakanVoucher(item);
                    },
                    child: const Text(
                      'Salin Kode & Pakai Sekarang',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
        title: const Text(
          'Voucher & Promo Sahabatku',
          style: TextStyle(
            color: _textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 16.5,
            letterSpacing: -0.3,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderLight),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _vouchersStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData &&
              snapshot.connectionState == ConnectionState.waiting) {
            return _buildVoucherSkeleton();
          }

          List allVouchers = [];
          if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
            for (var d in snapshot.data!.docs) {
              final m = d.data() as Map<String, dynamic>;
              if (m['is_active'] != false && ((m['kuota'] as num?) ?? 1) > 0) {
                allVouchers.add(m);
              }
            }
          }

          if (allVouchers.isEmpty) {
            allVouchers = _defaultVouchers;
          }

          final String qCode = _codeInputCtrl.text.trim().toUpperCase();
          final List filtered = allVouchers.where((v) {
            final Map item = v as Map;
            final String srv =
                (item['layanan'] ?? 'ALL').toString().toUpperCase();
            final bool matchService = _selectedFilter == 'ALL' ||
                srv == 'ALL' ||
                srv == _selectedFilter;

            final bool matchCode = qCode.isEmpty ||
                (item['kode'] ?? '').toString().toUpperCase().contains(qCode) ||
                (item['judul'] ?? '').toString().toUpperCase().contains(qCode);
            return matchService && matchCode;
          }).toList();

          return Column(
            children: [
              // 1. BAR INPUT KODE VOUCHER & FILTER LAYANAN
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _codeInputCtrl,
                            onChanged: (_) => setState(() {}),
                            textCapitalization: TextCapitalization.characters,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: _textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Masukkan kode promo (Cth: HEMAT5RB)',
                              hintStyle: const TextStyle(
                                color: _textSecondary,
                                fontWeight: FontWeight.w500,
                                fontSize: 12.5,
                              ),
                              prefixIcon: const Icon(
                                Icons.confirmation_number_outlined,
                                color: _brandBlue,
                                size: 19,
                              ),
                              filled: true,
                              fillColor: _bgSlate,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: _borderLight),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: _borderLight),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('ALL', 'Semua Promo'),
                          const SizedBox(width: 8),
                          _buildFilterChip('RIDE', 'Sahabat Ride'),
                          const SizedBox(width: 8),
                          _buildFilterChip('SEND', 'Sahabat Send'),
                          const SizedBox(width: 8),
                          _buildFilterChip('FOOD', 'Sahabat Food'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: _borderLight),

              // 2. DAFTAR KARTU VOUCHER
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Text(
                            'Belum ada voucher yang sesuai dengan filter atau kode tersebut.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final Map item = filtered[index] as Map;
                          return _buildVoucherCard(item);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String id, String label) {
    final bool active = _selectedFilter == id;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = id),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? _softBlueBg : _bgSlate,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? _brandBlue : _borderLight,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? _brandBlue : _textSecondary,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildVoucherCard(Map item) {
    final String kode = (item['kode'] ?? 'PROMO').toString();
    final String judul = (item['judul'] ?? 'Voucher Sahabatku').toString();
    final String deskripsi = (item['deskripsi'] ?? '').toString();
    final String layanan = (item['layanan'] ?? 'ALL').toString().toUpperCase();
    final String tipe =
        (item['tipe_potongan'] ?? 'nominal').toString().toLowerCase();
    final int nilai = (item['nilai_potongan'] as num?)?.toInt() ?? 0;
    final int minBelanja = (item['min_belanja'] as num?)?.toInt() ?? 0;
    final bool khususSahabatPay = item['khusus_sahabatpay'] != false;

    final String nominalBadge =
        tipe == 'persen' ? 'Diskon $nilai%' : 'Hemat ${_formatRupiah(nilai)}';

    return InkWell(
      onTap: () => _tampilkanDetailSyaratModal(item),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bagian Atas Kartu
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _softBlueBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _softBlueBorder),
                    ),
                    child: const Icon(
                      Icons.local_offer_rounded,
                      color: _brandBlue,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _softGreenBg,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                nominalBadge,
                                style: const TextStyle(
                                  color: _emeraldGreen,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: khususSahabatPay
                                    ? _softBlueBg
                                    : _softAmberBg,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                khususSahabatPay
                                    ? 'Khusus SahabatPay'
                                    : 'Semua Pembayaran',
                                style: TextStyle(
                                  color: khususSahabatPay
                                      ? _brandBlue
                                      : _amberOrange,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          judul,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        if (deskripsi.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            deskripsi,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1, color: _borderLight),

            // Bagian Bawah Kartu: Kode, Min. Transaksi, & Tombol Pakai
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: const BoxDecoration(
                color: _bgSlate,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(17),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kode: $kode • Layanan: ${layanan == 'ALL' ? 'Semua' : layanan}',
                        style: const TextStyle(
                          color: _textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                      Text(
                        'Min. transaksi ${_formatRupiah(minBelanja)}',
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _gunakanVoucher(item),
                    child: const Text(
                      'Pakai Promo',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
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

  Widget _buildVoucherSkeleton() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade50,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          height: 145,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }
}