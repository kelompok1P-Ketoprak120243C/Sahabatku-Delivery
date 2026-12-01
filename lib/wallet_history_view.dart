import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import 'top_up_view.dart';

class WalletHistoryView extends StatefulWidget {
  const WalletHistoryView({super.key});

  @override
  State<WalletHistoryView> createState() => _WalletHistoryViewState();
}

class _WalletHistoryViewState extends State<WalletHistoryView> {
  // Palet Warna Clean Light (Tanpa latar hitam, hitam hanya untuk teks)
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _textMuted = Color(0xFF94A3B8);
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _softBlueBorder = Color(0xFFBAE6FD);
  static const Color _bgPage = Color(0xFFF8FAFC);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _emeraldGreen = Color(0xFF16A34A);
  static const Color _softGreenBg = Color(0xFFECFDF5);
  static const Color _roseRed = Color(0xFFE11D48);
  static const Color _softRoseBg = Color(0xFFFFF1F2);

  String _filterType = 'ALL'; // ALL | IN | OUT

  String _formatRupiah(num nominal) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(nominal);
  }

  String _formatTanggal(DateTime date) {
    if (date.year <= 1970) return 'Baru saja';
    return DateFormat('dd MMM yyyy, HH:mm').format(date);
  }

  DateTime _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: _bgPage,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _textPrimary,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: const Text(
          'Mutasi SahabatPay',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const TopUpView()),
                  );
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _softBlueBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 16, color: _brandBlue),
                      SizedBox(width: 4),
                      Text(
                        'Isi Saldo',
                        style: TextStyle(
                          color: _brandBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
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
      body: StreamBuilder<DocumentSnapshot>(
        stream: uid.isNotEmpty
            ? FirebaseFirestore.instance
                .collection('customers')
                .doc(uid)
                .snapshots()
            : null,
        builder: (context, userSnap) {
          int currentSaldo = 0;
          DateTime? userUpdatedAt;

          if (userSnap.hasData &&
              userSnap.data != null &&
              userSnap.data!.exists) {
            final userData = userSnap.data!.data() as Map<String, dynamic>;
            currentSaldo = (userData['saldo'] as num?)?.toInt() ?? 0;
            if (userData['updated_at'] != null ||
                userData['last_topup_at'] != null) {
              userUpdatedAt = _parseDate(
                userData['last_topup_at'] ?? userData['updated_at'],
              );
            }
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('topups').snapshots(),
            builder: (context, topupSnap) {
              return StreamBuilder<QuerySnapshot>(
                stream:
                    FirebaseFirestore.instance.collection('orders').snapshots(),
                builder: (context, orderSnap) {
                  if (topupSnap.connectionState == ConnectionState.waiting &&
                      orderSnap.connectionState == ConnectionState.waiting) {
                    return _buildShimmerState();
                  }

                  final List mutations = [];

                  // 1. Ambil Data Uang Masuk (Top Up) dari koleksi `topups`
                  final topupDocs = topupSnap.data?.docs ?? [];
                  for (var doc in topupDocs) {
                    final d = doc.data() as Map<String, dynamic>;
                    final String cId = (d['id_customer'] ??
                            d['customer_id'] ??
                            d['user_id'] ??
                            d['uid'] ??
                            '')
                        .toString();
                    if (uid.isNotEmpty && cId != uid) continue;

                    final int nominal =
                        ((d['nominal'] ?? d['amount'] ?? d['harga'] ?? 0)
                                as num)
                            .toInt();
                    final String status =
                        (d['status'] ?? 'berhasil').toString().toLowerCase();

                    if (nominal > 0 &&
                        !status.contains('batal') &&
                        !status.contains('gagal')) {
                      final String metode = (d['metode'] ??
                              d['metode_pembayaran'] ??
                              d['payment_type'] ??
                              'Midtrans')
                          .toString();
                      mutations.add({
                        'id': doc.id,
                        'type': 'IN',
                        'title': 'Isi Saldo SahabatPay',
                        'subtitle': 'Melalui $metode',
                        'amount': nominal,
                        'status': 'Berhasil',
                        'date': _parseDate(
                          d['created_at'] ?? d['timestamp'] ?? d['waktu'],
                        ),
                        'method': metode,
                      });
                    }
                  }

                  // 2. Ambil Data Pembayaran Order (Khusus SahabatPay agar Tunai tidak memotong mutasi dompet)
                  final orderDocs = orderSnap.data?.docs ?? [];
                  for (var doc in orderDocs) {
                    final d = doc.data() as Map<String, dynamic>;
                    final String cId = (d['id_customer'] ??
                            d['customer_id'] ??
                            d['user_id'] ??
                            '')
                        .toString();
                    if (uid.isNotEmpty && cId != uid) continue;

                    final String st =
                        (d['status'] ?? 'selesai').toString().toLowerCase();
                    if (st.contains('batal') || st.contains('cancel')) continue;

                    final String metode =
                        (d['metode_pembayaran'] ?? 'SahabatPay').toString();

                    // Hanya masukkan ke mutasi dompet jika dibayar pakai SahabatPay
                    if (metode.toLowerCase().contains('tunai') ||
                        metode.toLowerCase().contains('cash')) {
                      continue;
                    }

                    final int harga = (d['harga'] as num?)?.toInt() ?? 0;
                    final String layanan = (d['layanan'] ??
                            (d['tipe_layanan'] == 'send'
                                ? 'Sahabat Send'
                                : 'Sahabat Ride'))
                        .toString();
                    final String tujuan =
                        (d['lokasi_tujuan'] ?? d['lokasi_antar'] ?? '-')
                            .toString();

                    if (harga > 0) {
                      mutations.add({
                        'id': doc.id,
                        'type': 'OUT',
                        'title': 'Pembayaran $layanan',
                        'subtitle': 'Tujuan: $tujuan',
                        'amount': harga,
                        'status': 'Selesai',
                        'date': _parseDate(d['waktu_pesan'] ?? d['timestamp']),
                        'method': 'SahabatPay',
                      });
                    }
                  }

                  // 3. Hitung total keluar & masuk yang tercatat
                  int totalOut = 0;
                  int recordedIn = 0;
                  for (var m in mutations) {
                    if (m['type'] == 'IN') {
                      recordedIn += m['amount'] as int;
                    } else {
                      totalOut += m['amount'] as int;
                    }
                  }

                  // 4. REKONSILIASI OTOMATIS:
                  // Jika TopUpView hanya menambah field `saldo` di koleksi `customers`
                  // tanpa membuat dokumen di `topups`, otomatis tampilkan selisihnya sebagai Riwayat Top Up Masuk!
                  final int expectedMinimumIn = currentSaldo + totalOut;
                  if (expectedMinimumIn > recordedIn) {
                    final int unrecordedTopUp = expectedMinimumIn - recordedIn;
                    mutations.add({
                      'id': 'TOPUP-${uid.isNotEmpty ? uid.substring(0, 6) : "AUTO"}',
                      'type': 'IN',
                      'title': 'Isi Saldo SahabatPay',
                      'subtitle': 'Top Up Saldo Berhasil',
                      'amount': unrecordedTopUp,
                      'status': 'Berhasil',
                      'date': userUpdatedAt ?? DateTime.now(),
                      'method': 'SahabatPay Top Up',
                    });
                    recordedIn += unrecordedTopUp;
                  }

                  // Urutkan dari transaksi terbaru ke terlama
                  mutations.sort(
                    (a, b) =>
                        (b['date'] as DateTime).compareTo(a['date'] as DateTime),
                  );

                  final List filtered = mutations.where((m) {
                    if (_filterType == 'ALL') return true;
                    return m['type'] == _filterType;
                  }).toList();

                  return CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      // 1. HEADER SALDO CLEAN (PUTIH & BIRU MUDA LEMBUT)
                      SliverToBoxAdapter(
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Saldo SahabatPay Aktif',
                                    style: TextStyle(
                                      color: _textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _softGreenBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Aktif',
                                      style: TextStyle(
                                        color: _emeraldGreen,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _formatRupiah(currentSaldo),
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Divider(height: 1, color: _borderLight),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: _softGreenBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Icon(
                                            Icons.arrow_downward_rounded,
                                            color: _emeraldGreen,
                                            size: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Uang Masuk',
                                                style: TextStyle(
                                                  color: _textSecondary,
                                                  fontSize: 11,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatRupiah(recordedIn),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: _emeraldGreen,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 30,
                                    color: _borderLight,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                  ),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: _softRoseBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Icon(
                                            Icons.arrow_upward_rounded,
                                            color: _roseRed,
                                            size: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Uang Keluar',
                                                style: TextStyle(
                                                  color: _textSecondary,
                                                  fontSize: 11,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatRupiah(totalOut),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: _textPrimary,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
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
                            ],
                          ),
                        ),
                      ),

                      // 2. TAB FILTER BEBAS OVERFLOW (TANPA WARNA HITAM)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _borderLight),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildSegmentTab('ALL', 'Semua'),
                                ),
                                Expanded(
                                  child: _buildSegmentTab('IN', 'Uang Masuk'),
                                ),
                                Expanded(
                                  child: _buildSegmentTab('OUT', 'Uang Keluar'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // 3. DAFTAR MUTASI CLEAN
                      if (filtered.isEmpty)
                        SliverToBoxAdapter(
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 24,
                            ),
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _borderLight),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: const BoxDecoration(
                                    color: _softBlueBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.receipt_long_outlined,
                                    size: 28,
                                    color: _brandBlue,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Belum Ada Catatan Mutasi',
                                  style: TextStyle(
                                    color: _textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Riwayat isi saldo dan pembayaran menggunakan SahabatPay akan tercatat otomatis di sini.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        SliverToBoxAdapter(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _borderLight),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const Divider(
                                height: 1,
                                indent: 64,
                                color: _borderLight,
                              ),
                              itemBuilder: (context, index) {
                                final tx = filtered[index] as Map;
                                final bool isIn = tx['type'] == 'IN';

                                return InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => _showReceiptSheet(tx),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: isIn
                                                ? _softGreenBg
                                                : _softBlueBg,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            isIn
                                                ? Icons.add_card_rounded
                                                : Icons.shopping_bag_outlined,
                                            color: isIn
                                                ? _emeraldGreen
                                                : _brandBlue,
                                            size: 19,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                tx['title'].toString(),
                                                style: const TextStyle(
                                                  color: _textPrimary,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                tx['subtitle'].toString(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: _textSecondary,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatTanggal(
                                                  tx['date'] as DateTime,
                                                ),
                                                style: const TextStyle(
                                                  color: _textMuted,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${isIn ? '+' : '-'} ${_formatRupiah(tx['amount'] as num)}',
                                              style: TextStyle(
                                                color: isIn
                                                    ? _emeraldGreen
                                                    : _textPrimary,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              isIn ? 'Uang Masuk' : 'SahabatPay',
                                              style: TextStyle(
                                                color: isIn
                                                    ? _emeraldGreen
                                                    : _textSecondary,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),

                      const SliverToBoxAdapter(child: SizedBox(height: 32)),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSegmentTab(String id, String label) {
    final bool selected = _filterType == id;
    return InkWell(
      onTap: () => setState(() => _filterType = id),
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _softBlueBg : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? _brandBlue : _textSecondary,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  void _showReceiptSheet(Map tx) {
    final bool isIn = tx['type'] == 'IN';
    final String rawId = tx['id'].toString();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Rincian Mutasi SahabatPay',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '#${rawId.substring(0, rawId.length > 10 ? 10 : rawId.length)}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const Divider(height: 28, color: _borderLight),
              _buildRow('Jenis Transaksi', tx['title'].toString()),
              const SizedBox(height: 10),
              _buildRow('Keterangan', tx['subtitle'].toString()),
              const SizedBox(height: 10),
              _buildRow('Metode', tx['method'].toString()),
              const SizedBox(height: 10),
              _buildRow(
                'Waktu Transaksi',
                _formatTanggal(tx['date'] as DateTime),
              ),
              const Divider(height: 28, color: _borderLight),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Nominal',
                    style: TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '${isIn ? '+' : '-'} ${_formatRupiah(tx['amount'] as num)}',
                    style: TextStyle(
                      color: isIn ? _emeraldGreen : _textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Tutup',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: _textSecondary, fontSize: 13),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: _textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerState() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Shimmer.fromColors(
          baseColor: Colors.grey.shade200,
          highlightColor: Colors.grey.shade50,
          child: Container(
            height: 140,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(
          4,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Shimmer.fromColors(
              baseColor: Colors.grey.shade200,
              highlightColor: Colors.grey.shade50,
              child: Container(
                height: 70,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}