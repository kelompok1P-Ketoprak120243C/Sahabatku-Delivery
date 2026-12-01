import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import 'cs_chat_view.dart';
import 'chat_driver_view.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key});

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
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

  late final Stream<QuerySnapshot> _ordersStream;

  @override
  void initState() {
    super.initState();
    _ordersStream = FirebaseFirestore.instance.collection('orders').snapshots();
  }

  bool _isOrderFinished(String rawStatus) {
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

  DateTime _extractDateTime(Map<String, dynamic> data) {
    final dynamic rawTs = data['waktu_selesai'] ??
        data['waktu_pickup'] ??
        data['waktu_pesan'] ??
        data['timestamp'];
    if (rawTs is Timestamp) return rawTs.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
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

  @override
  Widget build(BuildContext context) {
    final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return DefaultTabController(
      length: 2,
      initialIndex: 0,
      child: Scaffold(
        backgroundColor: _bgSlate,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          automaticallyImplyLeading: false,
          titleSpacing: 20,
          title: const Text(
            'Pesan & Bantuan',
            style: TextStyle(
              color: _textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 22,
              letterSpacing: -0.5,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(46),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: _borderLight)),
              ),
              child: const TabBar(
                indicatorColor: _brandBlue,
                indicatorWeight: 3,
                labelColor: _brandBlue,
                unselectedLabelColor: _textSecondary,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
                unselectedLabelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
                tabs: [
                  Tab(text: 'Chat Aktif (Order Berjalan)'),
                  Tab(text: 'Riwayat Chat Selesai'),
                ],
              ),
            ),
          ),
        ),
        body: Column(
          children: [
            // ==========================================
            // 1. KARTU PUSAT BANTUAN CS (AKTIF & BISA DIKLIK)
            // ==========================================
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CsChatView(
                          customerId: currentUid.isEmpty
                              ? 'guest_customer'
                              : currentUid,
                          kategori: 'Pusat Bantuan Pelanggan',
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _softBlueBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: _softBlueBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.support_agent_rounded,
                            color: _brandBlue,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pusat Bantuan CS Sahabatku',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: _textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Ada kendala perjalanan atau saldo? Chat Admin CS 24/7',
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _brandBlue,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Hubungi',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ==========================================
            // 2. DAFTAR CHAT AKTIF VS RIWAYAT CHAT SELESAI
            // ==========================================
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _ordersStream,
                builder: (context, snapshot) {
                  if (!snapshot.hasData &&
                      snapshot.connectionState == ConnectionState.waiting) {
                    return _buildChatListSkeleton();
                  }

                  final allDocs = snapshot.data?.docs ?? [];

                  // Filter pesanan milik customer yang sudah memiliki driver
                  final myOrderDocs = allDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final String cId = (data['customer_id'] ??
                            data['id_customer'] ??
                            data['user_id'] ??
                            '')
                        .toString();
                    final String status =
                        (data['status'] ?? '').toString().toLowerCase().trim();
                    final bool hasDriver = (data['id_driver'] ?? '')
                            .toString()
                            .isNotEmpty ||
                        (data['nama_driver'] ?? '').toString().isNotEmpty ||
                        status != 'mencari_driver';
                    return currentUid.isNotEmpty &&
                        cId == currentUid &&
                        hasDriver;
                  }).toList();

                  myOrderDocs.sort((a, b) {
                    final tA =
                        _extractDateTime(a.data() as Map<String, dynamic>);
                    final tB =
                        _extractDateTime(b.data() as Map<String, dynamic>);
                    return tB.compareTo(tA);
                  });

                  final activeChats = myOrderDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final String st = (data['status'] ?? '').toString();
                    return !_isOrderFinished(st) &&
                        st.toLowerCase() != 'mencari_driver';
                  }).toList();

                  final historyChats = myOrderDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final String st = (data['status'] ?? '').toString();
                    return _isOrderFinished(st);
                  }).toList();

                  return TabBarView(
                    children: [
                      // TAB 1: SESI ORDER MASIH BERJALAN (BISA KIRIM CHAT & GAMBAR)
                      _buildSessionChatList(
                        docs: activeChats,
                        isHistoryMode: false,
                      ),

                      // TAB 2: SESI ORDER SUDAH SELESAI (HANYA LIHAT RIWAYAT CHAT)
                      _buildSessionChatList(
                        docs: historyChats,
                        isHistoryMode: true,
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionChatList({
    required List<QueryDocumentSnapshot> docs,
    required bool isHistoryMode,
  }) {
    if (docs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _borderLight),
                ),
                child: Icon(
                  isHistoryMode
                      ? Icons.history_rounded
                      : Icons.chat_bubble_outline_rounded,
                  size: 38,
                  color: _brandBlue,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isHistoryMode
                    ? 'Belum Ada Riwayat Percakapan'
                    : 'Tidak Ada Sesi Chat Driver Aktif',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isHistoryMode
                    ? 'Riwayat percakapan dengan driver dari pesanan yang sudah selesai akan tersimpan di sini.'
                    : 'Saat pesanan Sahabat Ride, Send, atau Food kamu diterima driver, kamu bisa langsung chat driver di sini.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      itemCount: docs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final doc = docs[index];
        final data = doc.data() as Map<String, dynamic>;
        final String orderId = doc.id;
        final String service = _extractService(data);
        final String driverName =
            (data['nama_driver'] ?? 'Mitra Sahabatku').toString();
        final String platNomor = (data['plat_nomor'] ?? '-').toString();
        final String fotoDriver = (data['foto_driver'] ?? '').toString();
        final String tujuan = (data['lokasi_tujuan'] ??
                data['lokasi_antar'] ??
                data['destination_name'] ??
                'Tujuan')
            .toString();
        final DateTime dt = _extractDateTime(data);
        final String timeLabel = dt.year > 1971
            ? DateFormat('dd MMM, HH:mm').format(dt)
            : 'Baru saja';

        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              if (!isHistoryMode) {
                // SESI MASIH BERJALAN -> BUKA RUANG CHAT AKTIF DENGAN DRIVER
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatDriverView(
                      orderId: orderId,
                      driverName: driverName,
                    ),
                  ),
                );
              } else {
                // SESI SUDAH SELESAI -> BUKA RIWAYAT CHAT READ-ONLY
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => _ReadOnlyChatHistoryPage(
                      orderId: orderId,
                      driverName: driverName,
                      platNomor: platNomor,
                      serviceName: 'Sahabat $service',
                      destination: tujuan,
                      timeLabel: timeLabel,
                    ),
                  ),
                );
              }
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isHistoryMode ? _borderLight : _softBlueBorder,
                  width: isHistoryMode ? 1.0 : 1.4,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: _softBlueBg,
                    backgroundImage: fotoDriver.isNotEmpty
                        ? NetworkImage(fotoDriver)
                        : null,
                    child: fotoDriver.isEmpty
                        ? const Icon(
                            Icons.two_wheeler_rounded,
                            color: _brandBlue,
                            size: 24,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                driverName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: isHistoryMode
                                    ? _bgSlate
                                    : _softGreenBg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isHistoryMode ? 'SELESAI' : 'AKTIF',
                                style: TextStyle(
                                  color: isHistoryMode
                                      ? _textSecondary
                                      : _emeraldGreen,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 9.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Sahabat $service • $platNomor • $tujuan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isHistoryMode
                                  ? 'Ketuk untuk lihat riwayat chat'
                                  : 'Ketuk untuk kirim pesan ke driver',
                              style: TextStyle(
                                color: isHistoryMode
                                    ? _textSecondary
                                    : _brandBlue,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              timeLabel,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: isHistoryMode ? _textSecondary : _brandBlue,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildChatListSkeleton() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderLight),
        ),
        child: Shimmer.fromColors(
          baseColor: Colors.grey.shade200,
          highlightColor: Colors.grey.shade50,
          child: Row(
            children: [
              const CircleAvatar(radius: 25, backgroundColor: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(width: 130, height: 14, color: Colors.white),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      height: 12,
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

// ============================================================================
// HALAMAN RIWAYAT PERCAKAPAN SELESAI (MODE HANYA BACA / READ-ONLY)
// ============================================================================
class _ReadOnlyChatHistoryPage extends StatelessWidget {
  final String orderId;
  final String driverName;
  final String platNomor;
  final String serviceName;
  final String destination;
  final String timeLabel;

  const _ReadOnlyChatHistoryPage({
    required this.orderId,
    required this.driverName,
    required this.platNomor,
    required this.serviceName,
    required this.destination,
    required this.timeLabel,
  });

  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _borderLight = Color(0xFFE2E8F0);

  String _formatJamPesan(dynamic rawTs) {
    if (rawTs is Timestamp) {
      return DateFormat('HH:mm').format(rawTs.toDate());
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              driverName,
              style: const TextStyle(
                color: _textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15.5,
              ),
            ),
            Text(
              '$serviceName • $platNomor • $timeLabel',
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderLight),
        ),
      ),

      // FOOTER TERKUNCI KARENA SESI ORDER SUDAH SELESAI
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _borderLight)),
        ),
        child: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _bgSlate,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _borderLight),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 17,
                  color: _textSecondary,
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Sesi pesanan telah selesai. Anda hanya dapat melihat riwayat percakapan ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),

      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .doc(orderId)
            .collection('messages')
            .snapshots(),
        builder: (context, subSnap) {
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('messages')
                .where('orderId', isEqualTo: orderId)
                .snapshots(),
            builder: (context, rootSnap) {
              if (subSnap.connectionState == ConnectionState.waiting &&
                  rootSnap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: _brandBlue),
                );
              }

              final Map<String, Map<String, dynamic>> mergedMap = {};
              for (var d in (subSnap.data?.docs ?? [])) {
                mergedMap[d.id] = d.data() as Map<String, dynamic>;
              }
              for (var d in (rootSnap.data?.docs ?? [])) {
                mergedMap[d.id] = d.data() as Map<String, dynamic>;
              }

              final List messages = mergedMap.values.toList();
              messages.sort((a, b) {
                final Timestamp? tA =
                    (a['timestamp'] ?? a['created_at'] ?? a['waktu'])
                        as Timestamp?;
                final Timestamp? tB =
                    (b['timestamp'] ?? b['created_at'] ?? b['waktu'])
                        as Timestamp?;
                final int msA = tA?.millisecondsSinceEpoch ?? 0;
                final int msB = tB?.millisecondsSinceEpoch ?? 0;
                return msA.compareTo(msB);
              });

              if (messages.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: _borderLight),
                          ),
                          child: const Icon(
                            Icons.speaker_notes_off_outlined,
                            color: _textSecondary,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Tidak Ada Riwayat Pesan di Order Ini',
                          style: TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Perjalanan menuju $destination selesai tanpa percakapan teks.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final Map msg = messages[index] as Map;
                  final String senderRole = (msg['senderRole'] ??
                          msg['role'] ??
                          msg['pengirim'] ??
                          msg['sender'] ??
                          '')
                      .toString()
                      .toLowerCase();
                  final String senderId = (msg['senderId'] ?? '').toString();

                  final bool isMeCustomer = senderRole.contains('cust') ||
                      senderRole.contains('pelanggan') ||
                      (currentUid.isNotEmpty && senderId == currentUid);

                  final String textMsg =
                      (msg['text'] ?? msg['message'] ?? msg['pesan'] ?? '')
                          .toString();
                  final String imageUrl = (msg['imageUrl'] ??
                          msg['image_url'] ??
                          msg['foto'] ??
                          '')
                      .toString();
                  final String jam = _formatJamPesan(
                    msg['timestamp'] ?? msg['created_at'] ?? msg['waktu'],
                  );

                  return Align(
                    alignment: isMeCustomer
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.76,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isMeCustomer ? _brandBlue : Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(16),
                          topRight: const Radius.circular(16),
                          bottomLeft: Radius.circular(isMeCustomer ? 16 : 4),
                          bottomRight: Radius.circular(isMeCustomer ? 4 : 16),
                        ),
                        border: isMeCustomer
                            ? null
                            : Border.all(color: _borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: isMeCustomer
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMeCustomer ? 'Anda' : driverName,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isMeCustomer
                                  ? Colors.white.withOpacity(0.8)
                                  : _brandBlue,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (imageUrl.isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(
                                imageUrl,
                                height: 150,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                            if (textMsg.isNotEmpty) const SizedBox(height: 6),
                          ],
                          if (textMsg.isNotEmpty)
                            Text(
                              textMsg,
                              style: TextStyle(
                                color:
                                    isMeCustomer ? Colors.white : _textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (jam.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              jam,
                              style: TextStyle(
                                fontSize: 10,
                                color: isMeCustomer
                                    ? Colors.white70
                                    : _textSecondary,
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
}