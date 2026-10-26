import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'cs_chat_view.dart';

class OrdersView extends StatefulWidget {
  final String? userId;
  final bool isDriverApp;

  const OrdersView({
    super.key,
    this.userId,
    this.isDriverApp = false,
  });

  @override
  State<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<OrdersView> {
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _textPrimary = const Color(0xFF18181B);
  final Color _textSecondary = const Color(0xFF71717A);
  final Color _borderLight = const Color(0xFFE4E4E7);

  String _selectedServiceFilter = 'Semua'; // Semua, Ride, Food, Send

  String get _effectiveUserId {
    if (widget.userId != null && widget.userId!.trim().isNotEmpty) {
      return widget.userId!.trim();
    }
    return FirebaseAuth.instance.currentUser?.uid ?? '';
  }

  String _formatRupiah(num number) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    ).format(number);
  }

  // Normalisasi status agar cocok dengan format Inggris maupun Indonesia (ERD Proposal)
  bool _isCompletedOrCanceled(String rawStatus) {
    final s = rawStatus.toLowerCase().trim();
    return s == 'completed' ||
        s == 'selesai' ||
        s == 'pesanan selesai' ||
        s == 'finished' ||
        s == 'done' ||
        s == 'canceled' ||
        s == 'cancelled' ||
        s == 'batal' ||
        s == 'dibatalkan';
  }

  bool _isCanceled(String rawStatus) {
    final s = rawStatus.toLowerCase().trim();
    return s == 'canceled' ||
        s == 'cancelled' ||
        s == 'batal' ||
        s == 'dibatalkan';
  }

  // Ambil waktu dari berbagai kemungkinan nama field timestamp di Firestore
  DateTime _extractDateTime(Map<String, dynamic> data) {
    final dynamic rawTs =
        data['timestamp'] ?? data['waktu_pesan'] ?? data['created_at'];
    if (rawTs is Timestamp) return rawTs.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  // Ambil jenis layanan (Ride / Food / Send)
  String _extractService(Map<String, dynamic> data) {
    final raw = (data['service_type'] ??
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

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: 0, // Default buka tab 'Riwayat' persis referensi Gojek
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          automaticallyImplyLeading: false,
          titleSpacing: 20,
          title: Text(
            'Aktivitas',
            style: TextStyle(
              color: _textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 24,
              letterSpacing: -0.5,
            ),
          ),
          actions: [
            // Tombol Pintasan CS (?) ala Gojek
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CsChatView(
                        customerId: _effectiveUserId,
                        kategori: 'Kendala Pesanan',
                      ),
                    ),
                  );
                },
                icon: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3F3F46),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.question_mark_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                ),
              ),
            ),
            // Tombol Ringkasan / Ekspor Transaksi ala Grab & Gojek
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: GestureDetector(
                onTap: () => _tampilkanRingkasanTransaksi(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.download_rounded,
                        size: 16,
                        color: _brandBlue,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Rekap transaksi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(46),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  indicatorColor: _brandBlue,
                  indicatorWeight: 3,
                  dividerColor: _borderLight,
                  labelColor: _textPrimary,
                  unselectedLabelColor: _textSecondary,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                  tabs: const [
                    Tab(text: 'Riwayat'),
                    Tab(text: 'Dalam proses'),
                    Tab(text: 'Terjadwal'),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: RIWAYAT (Selesai / Batal)
            _buildOrdersTab(tabMode: 'history'),

            // TAB 2: DALAM PROSES (Mencari Driver / Diproses / OTW)
            _buildOrdersTab(tabMode: 'ongoing'),

            // TAB 3: TERJADWAL
            _buildScheduledEmptyState(),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STREAM & FILTER PESANAN (ANTI BLOKIR INDEX)
  // ==========================================
  Widget _buildOrdersTab({required String tabMode}) {
    final String uid = _effectiveUserId;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('orders').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: _brandBlue,
            ),
          );
        }

        final allDocs = snapshot.data?.docs ?? [];

        // Filter milik user yang sedang login (mendukung customer_id maupun id_customer)
        final userDocs = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          if (widget.isDriverApp) {
            final dId =
                (data['driver_id'] ?? data['id_driver'] ?? '').toString();
            return uid.isNotEmpty && dId == uid;
          } else {
            final cId = (data['customer_id'] ??
                    data['id_customer'] ??
                    data['user_id'] ??
                    data['uid'] ??
                    '')
                .toString();
            return uid.isNotEmpty && cId == uid;
          }
        }).toList();

        // Filter berdasarkan Tab (Riwayat vs Dalam Proses)
        final tabFilteredDocs = userDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final status = (data['status'] ?? 'pending').toString();
          final isHistory = _isCompletedOrCanceled(status);
          return tabMode == 'history' ? isHistory : !isHistory;
        }).toList();

        // Filter berdasarkan Chip Layanan (Semua / Ride / Food / Send)
        final serviceFilteredDocs = tabFilteredDocs.where((doc) {
          if (_selectedServiceFilter == 'Semua') return true;
          final data = doc.data() as Map<String, dynamic>;
          return _extractService(data) == _selectedServiceFilter;
        }).toList();

        // Urutkan dari yang paling baru di sisi client
        serviceFilteredDocs.sort((a, b) {
          final timeA = _extractDateTime(a.data() as Map<String, dynamic>);
          final timeB = _extractDateTime(b.data() as Map<String, dynamic>);
          return timeB.compareTo(timeA);
        });

        return Column(
          children: [
            // Baris Chip Filter Layanan (Muncul jika user punya riwayat pesanan)
            if (tabFilteredDocs.isNotEmpty) _buildServiceFilterBar(),

            Expanded(
              child: serviceFilteredDocs.isEmpty
                  ? _buildEmptyState(isHistory: tabMode == 'history')
                  : ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      itemCount: serviceFilteredDocs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final doc = serviceFilteredDocs[index];
                        final data = doc.data() as Map<String, dynamic>;
                        return _buildEnterpriseOrderCard(doc.id, data);
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // CHIP FILTER LAYANAN (RIDE / FOOD / SEND)
  // ==========================================
  Widget _buildServiceFilterBar() {
    final filters = [
      {'id': 'Semua', 'label': 'Semua'},
      {'id': 'Ride', 'label': 'Sahabat Ride'},
      {'id': 'Food', 'label': 'Sahabat Food'},
      {'id': 'Send', 'label': 'Sahabat Send'},
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      color: Colors.white,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final bool isSelected = _selectedServiceFilter == f['id'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () {
                  setState(() => _selectedServiceFilter = f['id']!);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _brandBlue.withOpacity(0.1)
                        : const Color(0xFFF4F5F7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? _brandBlue : Colors.transparent,
                      width: 1.2,
                    ),
                  ),
                  child: Text(
                    f['label']!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected ? _brandBlue : _textSecondary,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // KARTU PESANAN CLEAN ENTERPRISE (GOJEK/GRAB STYLE)
  // ==========================================
  Widget _buildEnterpriseOrderCard(String orderId, Map<String, dynamic> data) {
    final String service = _extractService(data);
    final String rawStatus = (data['status'] ?? 'pending').toString();

    final String origin = (data['origin_name'] ??
            data['lokasi_jemput'] ??
            data['jemput'] ??
            'Titik Penjemputan')
        .toString();

    final String destination = (data['destination_name'] ??
            data['lokasi_tujuan'] ??
            data['tujuan'] ??
            data['nama_toko'] ??
            'Lokasi Tujuan')
        .toString();

    final num price = (data['price'] ??
        data['harga'] ??
        data['total_harga'] ??
        data['tarif'] ??
        0) as num;

    final String paymentMethod =
        (data['metode_pembayaran'] ?? data['payment_method'] ?? 'Tunai')
            .toString();

    final DateTime dt = _extractDateTime(data);
    final String timeStr = dt.year > 1971
        ? DateFormat('dd MMM yyyy, HH:mm').format(dt)
        : 'Baru saja';

    // Konfigurasi visual layanan menggunakan aset gambar lokal
    String assetPath = 'assets/rideicon.png';
    Color serviceAccent = _brandBlue;
    
    if (service == 'Food') {
      assetPath = 'assets/foodicon.png';
      serviceAccent = const Color(0xFFEA580C);
    } else if (service == 'Send') {
      assetPath = 'assets/sendicon.png';
      serviceAccent = const Color(0xFF0D9488);
    }

    // Konfigurasi status
    final bool isDone =
        _isCompletedOrCanceled(rawStatus) && !_isCanceled(rawStatus);
    final bool isBatal = _isCanceled(rawStatus);

    String statusLabel = 'Dalam Proses';
    Color statusBg = const Color(0xFFE0F2FE);
    Color statusText = _brandBlue;

    if (isDone) {
      statusLabel = 'Selesai';
      statusBg = const Color(0xFFDCFCE7);
      statusText = const Color(0xFF15803D);
    } else if (isBatal) {
      statusLabel = 'Dibatalkan';
      statusBg = const Color(0xFFFEE2E2);
      statusText = const Color(0xFFB91C1C);
    } else if (rawStatus.toLowerCase().contains('cari') ||
        rawStatus.toLowerCase() == 'pending') {
      statusLabel = 'Mencari Driver';
      statusBg = const Color(0xFFFEF3C7);
      statusText = const Color(0xFFB45309);
    }

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _bukaDetailPesanan(orderId, data),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderLight, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Baris Atas: Ikon Layanan, Nama Layanan, Waktu, dan Harga
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: serviceAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(2), // Padding agar gambar tidak mentok ke sisi kotak
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Sahabat $service',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: _textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusText,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        timeStr,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatRupiah(price),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      paymentMethod,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: Color(0xFFF1F5F9)),
            ),

            // Baris Tengah: Rute Titik Jemput -> Tujuan
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Column(
                    children: [
                      Icon(
                        Icons.trip_origin_rounded,
                        color: _brandBlue,
                        size: 13,
                      ),
                      Container(
                        height: 16,
                        width: 1.2,
                        color: Colors.grey.shade300,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                      ),
                      const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFEF4444),
                        size: 15,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        origin,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        destination,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Baris Bawah: Tombol Aksi Cepat ala Gojek (Pesan Lagi / Bantuan / Batalkan)
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!_isCompletedOrCanceled(rawStatus)) ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () => _konfirmasiBatalkanPesanan(orderId),
                    child: const Text(
                      'Batalkan',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _textPrimary,
                    side: BorderSide(color: _borderLight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: () => _bukaDetailPesanan(orderId, data),
                  child: const Text(
                    'Lihat detail',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // EMPTY STATE ALA GRAB & GOJEK (TANPA AI SLOP)
  // ==========================================
  Widget _buildEmptyState({required bool isHistory}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Ilustrasi Dokumen Bertumpuk Bersih ala Grab
            SizedBox(
              width: 140,
              height: 110,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.rotate(
                    angle: -0.12,
                    child: Container(
                      width: 96,
                      height: 76,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  Transform.rotate(
                    angle: 0.06,
                    child: Container(
                      width: 100,
                      height: 80,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFCBD5E1),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Container(
                            height: 4,
                            width: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFF94A3B8),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Container(
                            height: 4,
                            width: 68,
                            decoration: BoxDecoration(
                              color: const Color(0xFFCBD5E1),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Container(
                            height: 4,
                            width: 54,
                            decoration: BoxDecoration(
                              color: const Color(0xFFCBD5E1),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isHistory
                  ? 'Belum pernah pakai Sahabatku?'
                  : 'Lagi nggak ada pesanan aktif, nih',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isHistory
                  ? 'Kamu bisa bepergian dengan Sahabat Ride, pesan makan, atau kirim barang. Cobain, yuk!'
                  : 'Di sini kamu bisa pantau perjalanan atau pesanan layanan yang sedang berlangsung.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: _textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduledEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFF4F5F7),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                Icons.calendar_today_outlined,
                color: _textSecondary,
                size: 28,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Belum ada pesanan terjadwal',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Jadwal penjemputan Sahabat Ride atau pengiriman Sahabat Send yang kamu atur akan tampil di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: _textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BOTTOM SHEET RINCIAN STRUK PESANAN
  // ==========================================
  void _bukaDetailPesanan(String orderId, Map<String, dynamic> data) {
    final String service = _extractService(data);
    final String status = (data['status'] ?? 'Diproses').toString();
    final String origin =
        (data['origin_name'] ?? data['lokasi_jemput'] ?? '-').toString();
    final String dest =
        (data['destination_name'] ?? data['lokasi_tujuan'] ?? '-').toString();
    final String driverName =
        (data['nama_driver'] ?? data['driver_name'] ?? 'Menunggu Mitra Driver')
            .toString();
    final String vehicle =
        (data['kendaraan_driver'] ?? data['plat'] ?? '-').toString();
    final String payment =
        (data['metode_pembayaran'] ?? data['payment_method'] ?? 'Tunai')
            .toString();
    final num price = (data['price'] ?? data['harga'] ?? 0) as num;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ringkasan Pesanan',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                  Text(
                    '#${orderId.length > 8 ? orderId.substring(0, 8).toUpperCase() : orderId.toUpperCase()}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _borderLight),
                ),
                child: Column(
                  children: [
                    _buildDetailRow('Layanan', 'Sahabat $service'),
                    const SizedBox(height: 8),
                    _buildDetailRow('Status', status.toUpperCase()),
                    const SizedBox(height: 8),
                    _buildDetailRow('Mitra Pengemudi', driverName),
                    if (vehicle != '-') ...[
                      const SizedBox(height: 8),
                      _buildDetailRow('Kendaraan', vehicle),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    _buildDetailRow('Penjemputan', origin),
                    const SizedBox(height: 8),
                    _buildDetailRow('Tujuan', dest),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    _buildDetailRow('Metode Bayar', payment),
                    const SizedBox(height: 8),
                    _buildDetailRow(
                      'Total Biaya',
                      _formatRupiah(price),
                      isBold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textPrimary,
                        side: BorderSide(color: _borderLight),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CsChatView(
                              customerId: _effectiveUserId,
                              kategori:
                                  'Bantuan Order #${orderId.length > 6 ? orderId.substring(0, 6) : orderId}',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.help_outline_rounded, size: 18),
                      label: const Text(
                        'Laporkan Kendala',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: _textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              color: _textPrimary,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // KONFIRMASI PEMBATALAN PESANAN AKTIF
  // ==========================================
  void _konfirmasiBatalkanPesanan(String orderId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Batalkan Pesanan?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Apakah kamu yakin ingin membatalkan pesanan yang sedang berlangsung ini?',
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Kembali',
              style: TextStyle(
                color: Colors.black54,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance
                  .collection('orders')
                  .doc(orderId)
                  .update({
                'status': 'canceled',
                'alasan_batal': 'Dibatalkan oleh pelanggan',
              });
            },
            child: const Text(
              'Ya, Batalkan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MODAL REKAP TRANSAKSI (TOMBOL KANAN ATAS ALA GRAB)
  // ==========================================
  void _tampilkanRingkasanTransaksi(BuildContext context) async {
    final String uid = _effectiveUserId;
    final snap = await FirebaseFirestore.instance.collection('orders').get();

    int totalOrderSelesai = 0;
    num totalPengeluaran = 0;

    for (var doc in snap.docs) {
      final data = doc.data();
      final cId = (data['customer_id'] ??
              data['id_customer'] ??
              data['user_id'] ??
              '')
          .toString();
      final status = (data['status'] ?? '').toString();
      if (uid.isNotEmpty &&
          cId == uid &&
          _isCompletedOrCanceled(status) &&
          !_isCanceled(status)) {
        totalOrderSelesai++;
        totalPengeluaran +=
            (data['price'] ?? data['harga'] ?? 0) as num;
      }
    }

    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rekap Aktivitas Transaksi',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ringkasan seluruh perjalanan dan pesanan selesai di akunmu.',
              style: TextStyle(fontSize: 13, color: _textSecondary),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pesanan Selesai',
                          style: TextStyle(
                            fontSize: 12,
                            color: _textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$totalOrderSelesai Transaksi',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Transaksi',
                          style: TextStyle(
                            fontSize: 12,
                            color: _textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatRupiah(totalPengeluaran),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _brandBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}