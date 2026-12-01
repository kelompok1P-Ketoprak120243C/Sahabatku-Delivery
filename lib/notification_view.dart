import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import 'promo_voucher_view.dart';
import 'order_detail_view.dart';
import 'driver_found_view.dart';
import 'finding_driver_view.dart';

class NotificationView extends StatefulWidget {
  const NotificationView({super.key});

  @override
  State<NotificationView> createState() => _NotificationViewState();
}

class _NotificationViewState extends State<NotificationView> {
  // Palet Warna Clean Light Sahabatku Delivery
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _softBlueBorder = Color(0xFFBAE6FD);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _borderSlate = Color(0xFFE2E8F0);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _emeraldGreen = Color(0xFF16A34A);
  static const Color _softGreenBg = Color(0xFFECFDF5);
  static const Color _amberOrange = Color(0xFFD97706);
  static const Color _softAmberBg = Color(0xFFFEF3C7);

  String _selectedTab = 'SEMUA'; // SEMUA | TRANSAKSI | PROMO
  final Set<String> _readIds = {};
  bool _markAllAsRead = false;

  late final Stream<QuerySnapshot> _notifStream;
  late final Stream<QuerySnapshot> _orderStream;
  StreamSubscription<QuerySnapshot>? _livePushSub;
  int _initialNotifCount = -1;

  @override
  void initState() {
    super.initState();
    _notifStream =
        FirebaseFirestore.instance.collection('notifications').snapshots();
    _orderStream =
        FirebaseFirestore.instance.collection('orders').snapshots();

    // Listener Real-Time agar jika Admin mengirim Push Notification baru, muncul Pop-Up Banner di atas layar
    _livePushSub = _notifStream.listen((snap) {
      if (_initialNotifCount == -1) {
        _initialNotifCount = snap.docs.length;
        return;
      }
      if (snap.docs.length > _initialNotifCount && mounted) {
        _initialNotifCount = snap.docs.length;
        for (var change in snap.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final data = change.doc.data() as Map<String, dynamic>?;
            if (data != null) {
              _tampilkanFloatingPushBanner(data);
            }
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _livePushSub?.cancel();
    super.dispose();
  }

  void _tampilkanFloatingPushBanner(Map<String, dynamic> data) {
    final String title =
        (data['judul'] ?? data['title'] ?? 'Info Sahabatku').toString();
    final String body =
        (data['pesan'] ?? data['body'] ?? '').toString();
    final String imageUrl =
        (data['image_url'] ?? data['gambar'] ?? data['image'] ?? '').toString();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.white,
        elevation: 8,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _softBlueBorder, width: 1.5),
        ),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            if (imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  imageUrl,
                  width: 46,
                  height: 46,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 46,
                    height: 46,
                    color: _softBlueBg,
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: _brandBlue,
                    ),
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _softBlueBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: _brandBlue,
                  size: 20,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
      ),
    );
  }

  String _formatWaktu(DateTime date) {
    if (date.year <= 1970) return 'Baru saja';
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24 && now.day == date.day) {
      return DateFormat('HH:mm').format(date);
    }
    return DateFormat('dd MMM yyyy, HH:mm').format(date);
  }

  String _formatRupiah(num nominal) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(nominal);
  }

  DateTime _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  Future<void> _tandaiSudahDibaca(Map item) async {
    final String itemId = item['id'].toString();
    setState(() => _readIds.add(itemId));

    if (item['rawDocId'] != null && item['source'] == 'notifications') {
      try {
        await FirebaseFirestore.instance
            .collection('notifications')
            .doc(item['rawDocId'].toString())
            .update({'is_read': true});
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: _bgSlate,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: _textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Kotak Masuk & Promo',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () {
                setState(() => _markAllAsRead = true);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Semua notifikasi ditandai sudah dibaca.'),
                    duration: Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              icon: const Icon(
                Icons.done_all_rounded,
                size: 16,
                color: _brandBlue,
              ),
              label: const Text(
                'Baca Semua',
                style: TextStyle(
                  color: _brandBlue,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: _borderSlate)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterTab('SEMUA', 'Semua Notifikasi'),
                  const SizedBox(width: 8),
                  _buildFilterTab('PROMO', 'Info & Promo'),
                  const SizedBox(width: 8),
                  _buildFilterTab('TRANSAKSI', 'Status Pesanan'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _notifStream,
        builder: (context, notifSnap) {
          return StreamBuilder<QuerySnapshot>(
            stream: _orderStream,
            builder: (context, orderSnap) {
              if (!notifSnap.hasData &&
                  !orderSnap.hasData &&
                  notifSnap.connectionState == ConnectionState.waiting) {
                return _buildShimmerList();
              }

              final List items = [];

              // 1. Ambil Push Notification / Broadcast dari Admin (koleksi `notifications`)
              final notifDocs = notifSnap.data?.docs ?? [];
              for (var doc in notifDocs) {
                final data = doc.data() as Map<String, dynamic>;
                final String target =
                    (data['target'] ?? 'all').toString().toLowerCase().trim();
                final String targetUid =
                    (data['id_customer'] ?? data['user_id'] ?? '').toString();

                // Tampilkan jika target all, customer, customers, kosong, atau sesuai UID
                final bool forCustomer = target.isEmpty ||
                    target == 'all' ||
                    target.contains('cust') ||
                    target == 'semua' ||
                    (uid.isNotEmpty && targetUid == uid);

                if (forCustomer) {
                  final String category =
                      (data['kategori'] ?? data['type'] ?? 'PROMO')
                          .toString()
                          .toUpperCase();
                  final String imageUrl = (data['image_url'] ??
                          data['gambar'] ??
                          data['image'] ??
                          '')
                      .toString();

                  items.add({
                    'id': 'notif_${doc.id}',
                    'rawDocId': doc.id,
                    'source': 'notifications',
                    'title': (data['judul'] ??
                            data['title'] ??
                            'Informasi Sahabatku')
                        .toString(),
                    'body': (data['pesan'] ??
                            data['body'] ??
                            data['deskripsi'] ??
                            '')
                        .toString(),
                    'imageUrl': imageUrl,
                    'category':
                        category.contains('TRANSAKSI') ? 'TRANSAKSI' : 'PROMO',
                    'service': (data['layanan'] ?? 'PROMO').toString(),
                    'time': _parseTimestamp(
                      data['created_at'] ?? data['timestamp'],
                    ),
                    'isUnread': !_markAllAsRead &&
                        data['is_read'] != true &&
                        !_readIds.contains('notif_${doc.id}'),
                  });
                }
              }

              // 2. Konversi Otomatis Status Order Pelanggan menjadi Notifikasi Transaksi
              final orderDocs = orderSnap.data?.docs ?? [];
              for (var doc in orderDocs) {
                final data = doc.data() as Map<String, dynamic>;
                final String cId =
                    (data['id_customer'] ?? data['customer_id'] ?? '')
                        .toString();
                if (uid.isNotEmpty && cId != uid) continue;

                final String status =
                    (data['status'] ?? 'pending').toString().toLowerCase();
                final String layanan = (data['layanan'] ??
                        (data['tipe_layanan'] == 'send'
                            ? 'Sahabat Send'
                            : 'Sahabat Ride'))
                    .toString();
                final String tujuan = (data['lokasi_tujuan'] ??
                        data['lokasi_antar'] ??
                        'Tujuan')
                    .toString();
                final String driver =
                    (data['nama_driver'] ?? 'Mitra Pengemudi').toString();
                final int harga = (data['harga'] as num?)?.toInt() ?? 0;
                final DateTime waktu = _parseTimestamp(
                  data['waktu_selesai'] ??
                      data['waktu_pickup'] ??
                      data['waktu_pesan'] ??
                      data['timestamp'],
                );

                // Jika Sahabat Send memiliki foto bukti paket (POP/POD), tampilkan juga di notifikasi!
                final String orderPhoto =
                    (data['foto_dropoff'] ?? data['foto_pickup'] ?? '')
                        .toString();

                String title = 'Pembaruan $layanan';
                String body = 'Pesanan menuju $tujuan sedang diproses.';

                if (status == 'selesai' || status == 'completed') {
                  title = 'Pesanan $layanan Selesai';
                  body =
                      'Terima kasih telah menggunakan $layanan bersama $driver menuju $tujuan (${_formatRupiah(harga)}).';
                } else if (status == 'diterima' ||
                    status == 'menuju_jemput' ||
                    status == 'menuju_lokasi_jemput' ||
                    status == 'di_jemput' ||
                    status == 'perjalanan' ||
                    status == 'dalam_perjalanan') {
                  title = 'Mitra Sedang Menjalankan Pesananmu';
                  body =
                      '$driver sedang menangani pesanan $layanan Anda menuju $tujuan. Ketuk untuk melacak posisi driver.';
                } else if (status.contains('batal') ||
                    status.contains('cancel')) {
                  title = 'Pesanan $layanan Dibatalkan';
                  body = 'Pesanan menuju $tujuan telah dibatalkan.';
                } else if (status == 'mencari_driver') {
                  title = 'Mencari Mitra Terdekat';
                  body =
                      'Sistem sedang mencarikan mitra untuk pesanan $layanan ke $tujuan.';
                }

                items.add({
                  'id': 'ord_${doc.id}',
                  'rawDocId': doc.id,
                  'source': 'orders',
                  'orderData': data,
                  'orderStatus': status,
                  'title': title,
                  'body': body,
                  'imageUrl': orderPhoto,
                  'category': 'TRANSAKSI',
                  'service': layanan,
                  'time': waktu,
                  'isUnread': !_markAllAsRead &&
                      status != 'selesai' &&
                      !status.contains('batal') &&
                      !_readIds.contains('ord_${doc.id}'),
                });
              }

              // Tambahkan 1 info sambutan resmi jika kotak masuk baru
              if (items.isEmpty) {
                items.add({
                  'id': 'welcome_1',
                  'source': 'welcome',
                  'title': 'Selamat Datang di Sahabatku Delivery!',
                  'body':
                      'Nikmati layanan transportasi Sahabat Ride, pesan kuliner UMKM Sahabat Food, dan kurir barang Sahabat Send dengan tarif hemat & transparan.',
                  'imageUrl':
                      'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?auto=format&fit=crop&w=900&q=80',
                  'category': 'PROMO',
                  'service': 'INFO',
                  'time': DateTime.now().subtract(const Duration(minutes: 30)),
                  'isUnread': false,
                });
              }

              items.sort(
                (a, b) => (b['time'] as DateTime)
                    .compareTo(a['time'] as DateTime),
              );

              final List filtered = items.where((item) {
                if (_selectedTab == 'SEMUA') return true;
                return item['category'] == _selectedTab;
              }).toList();

              if (filtered.isEmpty) {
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
                            border: Border.all(color: _borderSlate),
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            size: 36,
                            color: _brandBlue,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Belum Ada Notifikasi di Kategori Ini',
                          style: TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Pemberitahuan status perjalanan dan promo terbaru akan langsung muncul di sini.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: _textSecondary, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.separated(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final Map item = filtered[index] as Map;
                  final bool isPromo = item['category'] == 'PROMO';
                  final bool isUnread = item['isUnread'] == true;
                  final String imageUrl =
                      (item['imageUrl'] ?? '').toString().trim();

                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      _tandaiSudahDibaca(item);
                      _showNotificationDetailSheet(item, uid);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isUnread ? _brandBlue : _borderSlate,
                          width: isUnread ? 1.5 : 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color:
                                      isPromo ? _softAmberBg : _softBlueBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isPromo
                                      ? Icons.local_offer_rounded
                                      : Icons.receipt_long_rounded,
                                  color:
                                      isPromo ? _amberOrange : _brandBlue,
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
                                            horizontal: 8,
                                            vertical: 2.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isPromo
                                                ? _softAmberBg
                                                : _softBlueBg,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            isPromo
                                                ? 'INFO & PROMO'
                                                : 'STATUS ORDER',
                                            style: TextStyle(
                                              color: isPromo
                                                  ? _amberOrange
                                                  : _brandBlue,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          _formatWaktu(
                                            item['time'] as DateTime,
                                          ),
                                          style: const TextStyle(
                                            color: _textSecondary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (isUnread) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                              color: _brandBlue,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      item['title'].toString(),
                                      style: const TextStyle(
                                        color: _textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item['body'].toString(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12.5,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // RENDER GAMBAR PUSH NOTIFICATION JIKA TERSEDIA
                          if (imageUrl.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                imageUrl,
                                height: 145,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                loadingBuilder: (ctx, child, progress) {
                                  if (progress == null) return child;
                                  return Shimmer.fromColors(
                                    baseColor: Colors.grey.shade200,
                                    highlightColor: Colors.grey.shade50,
                                    child: Container(
                                      height: 145,
                                      width: double.infinity,
                                      color: Colors.white,
                                    ),
                                  );
                                },
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFilterTab(String id, String label) {
    final bool active = _selectedTab == id;
    return InkWell(
      onTap: () => setState(() => _selectedTab = id),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? _softBlueBg : _bgSlate,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? _brandBlue : _borderSlate,
            width: active ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? _brandBlue : _textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  void _showNotificationDetailSheet(Map item, String uid) {
    final bool isPromo = item['category'] == 'PROMO';
    final String imageUrl = (item['imageUrl'] ?? '').toString().trim();
    final bool isOrder = item['source'] == 'orders';
    final String orderStatus = (item['orderStatus'] ?? '').toString();
    final bool isOngoingOrder = isOrder &&
        orderStatus != 'selesai' &&
        orderStatus != 'completed' &&
        !orderStatus.contains('batal') &&
        !orderStatus.contains('cancel');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isPromo ? _softAmberBg : _softBlueBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isPromo
                            ? 'PENGUMUMAN & PROMO'
                            : 'DETAIL STATUS PESANAN',
                        style: TextStyle(
                          color: isPromo ? _amberOrange : _brandBlue,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      _formatWaktu(item['time'] as DateTime),
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  item['title'].toString(),
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item['body'].toString(),
                  style: const TextStyle(
                    color: Color(0xFF334155),
                    fontSize: 13.5,
                    height: 1.55,
                  ),
                ),
                if (imageUrl.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.network(
                      imageUrl,
                      width: double.infinity,
                      height: 190,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textPrimary,
                            side: const BorderSide(color: _borderSlate),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text(
                            'Tutup',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (isPromo || isOrder) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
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
                              if (isPromo) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const PromoVoucherView(),
                                  ),
                                );
                              } else if (isOrder) {
                                final String ordId =
                                    item['rawDocId'].toString();
                                final Map<String, dynamic> ordData =
                                    item['orderData'] as Map<String, dynamic>;
                                if (isOngoingOrder) {
                                  if (orderStatus == 'mencari_driver') {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const FindingDriverView(),
                                      ),
                                    );
                                  } else {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => DriverFoundView(
                                          dataOrder: ordData,
                                          orderId: ordId,
                                        ),
                                      ),
                                    );
                                  }
                                } else {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => OrderDetailView(
                                        orderId: ordId,
                                        initialData: ordData,
                                        customerId: uid,
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Text(
                              isPromo
                                  ? 'Lihat Voucher Promo'
                                  : isOngoingOrder
                                      ? 'Lacak Pesanan'
                                      : 'Rincian Pesanan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShimmerList() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderSlate),
        ),
        child: Shimmer.fromColors(
          baseColor: Colors.grey.shade200,
          highlightColor: Colors.grey.shade50,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
                        Container(width: 120, height: 12, color: Colors.white),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          height: 14,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 110,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}