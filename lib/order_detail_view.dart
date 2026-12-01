import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import 'cs_chat_view.dart';
import 'ride_view.dart';
import 'send_order_view.dart';
import 'sahabat_food_view.dart';

class OrderDetailView extends StatefulWidget {
  final String orderId;
  final Map<String, dynamic> initialData;
  final String customerId;

  const OrderDetailView({
    super.key,
    required this.orderId,
    required this.initialData,
    required this.customerId,
  });

  @override
  State<OrderDetailView> createState() => _OrderDetailViewState();
}

class _OrderDetailViewState extends State<OrderDetailView> {
  // Palet Clean Light UI Sahabatku Delivery
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _softBlueBorder = Color(0xFFBAE6FD);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _emeraldGreen = Color(0xFF16A34A);
  static const Color _softGreenBg = Color(0xFFECFDF5);
  static const Color _amberGold = Color(0xFFF59E0B);
  static const Color _roseRed = Color(0xFFE11D48);

  bool _isInitialLoading = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _isInitialLoading = false);
    });
  }

  String _formatRupiah(num number) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(number);
  }

  String _extractService(Map<String, dynamic> data) {
    final raw = (data['service_type'] ??
            data['tipe_layanan'] ??
            data['jenis_layanan'] ??
            data['layanan'] ??
            'Ride')
        .toString()
        .toLowerCase();
    if (raw.contains('food') || raw.contains('makan')) return 'Food';
    if (raw.contains('send') || raw.contains('kirim') || raw.contains('paket')) {
      return 'Send';
    }
    return 'Ride';
  }

  String _formatTimestamp(dynamic rawTs) {
    if (rawTs is Timestamp) {
      return DateFormat('dd MMM yyyy • HH:mm').format(rawTs.toDate());
    }
    return '-';
  }

  void _pesanLagi(String service) {
    if (service == 'Send') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const SendOrderView()),
      );
    } else if (service == 'Food') {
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

  void _perbesarFoto(String url, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: _textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .snapshots(),
      builder: (context, snapshot) {
        final Map<String, dynamic> data =
            (snapshot.hasData && snapshot.data!.exists)
                ? (snapshot.data!.data() as Map<String, dynamic>)
                : widget.initialData;

        final String service = _extractService(data);
        final String rawStatus = (data['status'] ?? 'selesai').toString();
        final String sLower = rawStatus.toLowerCase();
        final bool isDone = sLower.contains('selesai') ||
            sLower == 'completed' ||
            sLower == 'done';
        final bool isCanceled =
            sLower.contains('batal') || sLower.contains('cancel');

        final String waktuPesan = _formatTimestamp(
          data['waktu_pesan'] ?? data['timestamp'] ?? data['created_at'],
        );
        final String waktuSelesai = _formatTimestamp(data['waktu_selesai']);

        final String lokasiJemput =
            (data['lokasi_jemput'] ?? data['origin_name'] ?? '-').toString();
        final String patokanJemput = (data['patokan_jemput'] ?? '').toString();
        final String lokasiTujuan = (data['lokasi_tujuan'] ??
                data['lokasi_antar'] ??
                data['destination_name'] ??
                '-')
            .toString();
        final String patokanTujuan = (data['patokan_tujuan'] ?? '').toString();
        final String jarakTempuh =
            (data['jarak_tempuh'] ?? data['jarak'] ?? '-').toString();

        final String namaPengirim =
            (data['nama_pengirim'] ?? data['nama_customer'] ?? 'Pelanggan')
                .toString();
        final String namaPenerima = (data['nama_penerima'] ?? '').toString();
        final String hpPenerima = (data['hp_penerima'] ?? '').toString();
        final String kategoriBarang =
            (data['kategori_barang'] ?? '').toString();
        final String estimasiBerat = (data['estimasi_berat'] ?? '').toString();
        final String fotoPickup = (data['foto_pickup'] ?? '').toString();
        final String fotoDropoff = (data['foto_dropoff'] ?? '').toString();
        final String penerimaAktual =
            (data['penerima_aktual'] ?? '').toString();

        final String namaDriver =
            (data['nama_driver'] ?? 'Mitra Sahabatku').toString();
        final String platNomor = (data['plat_nomor'] ?? '-').toString();
        final String kendaraan =
            (data['kendaraan_driver'] ?? 'Motor Operasional').toString();
        final String fotoDriver = (data['foto_driver'] ?? '').toString();

        final int ratingKeDriver =
            (data['rating_buat_driver'] as num?)?.toInt() ?? 0;
        final String ulasanKeDriver =
            (data['ulasan_buat_driver'] ?? '').toString();

        final int hargaPokok =
            (data['harga'] ?? data['price'] ?? data['total_harga'] ?? 0 as num)
                .toInt();
        final int tipDriver = (data['tip_driver'] as num?)?.toInt() ?? 0;
        final int totalDibayar = hargaPokok + tipDriver;
        final String metodeBayar =
            (data['metode_pembayaran'] ?? 'SahabatPay').toString();

        String assetPath = 'assets/rideicon.png';
        if (service == 'Food') assetPath = 'assets/foodicon.png';
        if (service == 'Send') assetPath = 'assets/sendicon.png';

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
                size: 21,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Rincian Pesanan',
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  waktuPesan,
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDone
                          ? _softGreenBg
                          : isCanceled
                              ? const Color(0xFFFFF1F2)
                              : _softBlueBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isDone
                          ? 'Selesai'
                          : isCanceled
                              ? 'Dibatalkan'
                              : 'Dalam Proses',
                      style: TextStyle(
                        color: isDone
                            ? _emeraldGreen
                            : isCanceled
                                ? _roseRed
                                : _brandBlue,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: _borderLight),
            ),
          ),

          // TOMBOL AKSI BAWAH (BANTUAN & PESAN LAGI)
          bottomNavigationBar: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: _borderLight)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textPrimary,
                          side: const BorderSide(
                            color: Color(0xFFCBD5E1),
                            width: 1.3,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => CsChatView(
                                customerId: widget.customerId,
                                kategori: 'Bantuan Order #${widget.orderId}',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.support_agent_rounded,
                          size: 18,
                          color: _textPrimary,
                        ),
                        label: const Text(
                          'Laporkan Kendala',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _pesanLagi(service),
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: const Text(
                          'Pesan Lagi',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          body: (_isInitialLoading ||
                  snapshot.connectionState == ConnectionState.waiting)
              ? _buildFullPageSkeleton()
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. BANNER APRESIASI LAYANAN SAHABATKU
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isCanceled
                              ? const Color(0xFFFFF1F2)
                              : _softBlueBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isCanceled
                                ? const Color(0xFFFECDD3)
                                : _softBlueBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Image.asset(assetPath, fit: BoxFit.contain),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isCanceled
                                        ? 'Pesanan Sahabat $service Dibatalkan'
                                        : 'Terima kasih sudah pakai Sahabat $service!',
                                    style: const TextStyle(
                                      color: _textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    isCanceled
                                        ? (data['alasan_batal'] ??
                                                'Pesanan ini telah dibatalkan.')
                                            .toString()
                                        : 'Senang bisa menemani perjalanan dan kebutuhan harianmu lebih cepat.',
                                    style: const TextStyle(
                                      color: _textSecondary,
                                      fontSize: 12,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isCanceled
                                  ? Icons.cancel_rounded
                                  : Icons.verified_rounded,
                              color: isCanceled ? _roseRed : _brandBlue,
                              size: 26,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 2. KARTU MITRA DRIVER & PENILAIAN PERJALANAN
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _borderLight),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 23,
                                  backgroundColor: _softBlueBg,
                                  backgroundImage: fotoDriver.isNotEmpty
                                      ? NetworkImage(fotoDriver)
                                      : null,
                                  child: fotoDriver.isEmpty
                                      ? const Icon(
                                          Icons.person_rounded,
                                          color: _brandBlue,
                                          size: 24,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        namaDriver,
                                        style: const TextStyle(
                                          color: _textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$kendaraan • $platNomor',
                                        style: const TextStyle(
                                          color: _textSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _bgSlate,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _borderLight),
                                  ),
                                  child: Text(
                                    platNomor,
                                    style: const TextStyle(
                                      color: _textPrimary,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(height: 1, color: _borderLight),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Penilaian Perjalanan Anda',
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                ratingKeDriver > 0
                                    ? Row(
                                        children: [
                                          ...List.generate(5, (i) {
                                            return Icon(
                                              i < ratingKeDriver
                                                  ? Icons.star_rounded
                                                  : Icons.star_outline_rounded,
                                              color: _amberGold,
                                              size: 18,
                                            );
                                          }),
                                          const SizedBox(width: 6),
                                          Text(
                                            '$ratingKeDriver.0',
                                            style: const TextStyle(
                                              color: _textPrimary,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      )
                                    : const Text(
                                        'Belum diberi penilaian',
                                        style: TextStyle(
                                          color: _textSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ],
                            ),
                            if (ulasanKeDriver.isNotEmpty &&
                                ulasanKeDriver != '-') ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _bgSlate,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '"$ulasanKeDriver"',
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontSize: 12,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 3. KARTU DETAIL RUTE, SPESIFIKASI & ORDER ID
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  service == 'Send'
                                      ? 'Detail Pengiriman Paket'
                                      : 'Detail Rute Perjalanan',
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                if (jarakTempuh != '-')
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _softBlueBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      jarakTempuh,
                                      style: const TextStyle(
                                        color: _brandBlue,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (service == 'Send' &&
                                (kategoriBarang.isNotEmpty ||
                                    estimasiBerat.isNotEmpty)) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Instan • Motor • $kategoriBarang ($estimasiBerat)',
                                style: const TextStyle(
                                  color: _textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),

                            // Titik Jemput & Tujuan
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  children: [
                                    const SizedBox(height: 3),
                                    const Icon(
                                      Icons.radio_button_checked_rounded,
                                      color: _brandBlue,
                                      size: 18,
                                    ),
                                    Container(
                                      width: 2,
                                      height: 46,
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      color: _borderLight,
                                    ),
                                    const Icon(
                                      Icons.location_on_rounded,
                                      color: _roseRed,
                                      size: 18,
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        service == 'Send'
                                            ? 'Pengirim • $namaPengirim'
                                            : 'Lokasi Penjemputan',
                                        style: const TextStyle(
                                          color: _textSecondary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        lokasiJemput,
                                        style: const TextStyle(
                                          color: _textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (patokanJemput.isNotEmpty)
                                        Text(
                                          'Patokan: $patokanJemput',
                                          style: const TextStyle(
                                            color: _textSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      const SizedBox(height: 16),
                                      Text(
                                        service == 'Send' &&
                                                namaPenerima.isNotEmpty
                                            ? 'Penerima • $namaPenerima ($hpPenerima)'
                                            : 'Lokasi Tujuan',
                                        style: const TextStyle(
                                          color: _textSecondary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        lokasiTujuan,
                                        style: const TextStyle(
                                          color: _textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (patokanTujuan.isNotEmpty)
                                        Text(
                                          'Patokan: $patokanTujuan',
                                          style: const TextStyle(
                                            color: _textSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Divider(height: 1, color: _borderLight),
                            ),

                            // Baris Order ID + Tombol Copy
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'ID Pesanan',
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.orderId,
                                      style: const TextStyle(
                                        color: _textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                                InkWell(
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(text: widget.orderId),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'ID Pesanan berhasil disalin!',
                                        ),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _bgSlate,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: _borderLight),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(
                                          Icons.copy_rounded,
                                          size: 14,
                                          color: _brandBlue,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Salin ID',
                                          style: TextStyle(
                                            color: _brandBlue,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (waktuSelesai != '-') ...[
                              const SizedBox(height: 8),
                              Text(
                                'Diselesaikan pada: $waktuSelesai',
                                style: const TextStyle(
                                  color: _textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // 4. BUKTI FOTO KURIR (POP & POD) KHUSUS SAHABAT SEND
                      if (service == 'Send' ||
                          fotoPickup.isNotEmpty ||
                          fotoDropoff.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.camera_alt_outlined,
                                        color: _brandBlue,
                                        size: 18,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Bukti Foto Pengiriman (POP & POD)',
                                        style: TextStyle(
                                          color: _textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (penerimaAktual.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _softGreenBg,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Diterima: $penerimaAktual',
                                        style: const TextStyle(
                                          color: _emeraldGreen,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildPhotoProofBox(
                                      title: 'Foto Jemput (POP)',
                                      imageUrl: fotoPickup,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _buildPhotoProofBox(
                                      title: 'Foto Terima (POD)',
                                      imageUrl: fotoDropoff,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),

                      // 5. KARTU RINCIAN PEMBAYARAN (STRUK TRANSPARAN)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Rincian Pembayaran',
                              style: TextStyle(
                                color: _textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _buildPriceRow(
                              service == 'Send'
                                  ? 'Biaya Pengiriman Paket'
                                  : 'Biaya Perjalanan',
                              _formatRupiah(hargaPokok),
                            ),
                            const SizedBox(height: 8),
                            _buildPriceRow('Biaya Jasa Aplikasi', 'Termasuk'),
                            if (tipDriver > 0) ...[
                              const SizedBox(height: 8),
                              _buildPriceRow(
                                'Tip Apresiasi Driver',
                                _formatRupiah(tipDriver),
                                valueColor: _emeraldGreen,
                              ),
                            ],
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(height: 1, color: _borderLight),
                            ),
                            _buildPriceRow(
                              'Total Pembayaran',
                              _formatRupiah(totalDibayar),
                              isBold: true,
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: _bgSlate,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _borderLight),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        metodeBayar
                                                .toLowerCase()
                                                .contains('tunai')
                                            ? Icons.payments_outlined
                                            : Icons
                                                .account_balance_wallet_rounded,
                                        size: 18,
                                        color: _brandBlue,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Dibayar pakai $metodeBayar',
                                        style: const TextStyle(
                                          color: _textPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    _formatRupiah(totalDibayar),
                                    style: const TextStyle(
                                      color: _brandBlue,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _buildPhotoProofBox({
    required String title,
    required String imageUrl,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: imageUrl.isNotEmpty
              ? () => _perbesarFoto(imageUrl, title)
              : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: imageUrl.isNotEmpty
                ? Image.network(
                    imageUrl,
                    height: 125,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  )
                : Container(
                    height: 125,
                    width: double.infinity,
                    color: _bgSlate,
                    alignment: Alignment.center,
                    child: const Text(
                      'Belum ada foto',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(
    String label,
    String value, {
    bool isBold = false,
    Color valueColor = _textPrimary,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isBold ? _textPrimary : _textSecondary,
            fontSize: isBold ? 14 : 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: isBold ? 15.5 : 13,
            fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildFullPageSkeleton() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade50,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 82,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 125,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 230,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 170,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ],
      ),
    );
  }
}