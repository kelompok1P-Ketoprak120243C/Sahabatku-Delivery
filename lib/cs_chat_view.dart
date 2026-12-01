import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'config/app_secrets.dart';

// Alias agar dipanggil sebagai CsChatView maupun ChatCSView dari ProfileView tetap aman
typedef ChatCSView = CsChatView;

class CsChatView extends StatefulWidget {
  final String? customerId;
  final String? driverId; // Kompatibilitas jika dipanggil dari ProfileView tadi
  final String? userName;
  final String userRole;
  final String kategori;

  const CsChatView({
    super.key,
    this.customerId,
    this.driverId,
    this.userName,
    this.userRole = 'customer',
    this.kategori = 'Bantuan Pelanggan',
  });

  @override
  State<CsChatView> createState() => _CsChatViewState();
}

class _CsChatViewState extends State<CsChatView> {
  final TextEditingController _pesanController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _textPrimary = const Color(0xFF18181B);
  final Color _textSecondary = const Color(0xFF71717A);

  bool _isUploading = false;
  bool _isAiTyping = false;

  late String _roomId;
  String _resolvedName = 'Pelanggan Sahabatku';

  final List<String> _quickQuestions = [
    'Bagaimana cara Top-Up saldo SahabatPay?',
    'Saldo SahabatPay saya belum masuk setelah bayar',
    'Bagaimana cara membatalkan pesanan?',
    'Pesanan Sahabat Food saya tidak sesuai',
  ];

  @override
  void initState() {
    super.initState();
    final currentUser = FirebaseAuth.instance.currentUser;
    _roomId = widget.customerId ??
        widget.driverId ??
        currentUser?.uid ??
        'cust_guest';
    _tarikIdentitasCustomer();
  }

  @override
  void dispose() {
    _pesanController.dispose();
    super.dispose();
  }

  // Tarik nama asli customer dari koleksi 'customers' (Bukan Juragan Budi lagi!)
  Future<void> _tarikIdentitasCustomer() async {
    if (widget.userName != null &&
        widget.userName!.isNotEmpty &&
        widget.userName != 'Pelanggan Sahabatku') {
      setState(() => _resolvedName = widget.userName!);
      return;
    }

    try {
      final docCust = await FirebaseFirestore.instance
          .collection('customers')
          .doc(_roomId)
          .get();

      if (docCust.exists && docCust.data() != null) {
        final data = docCust.data()!;
        if (mounted) {
          setState(() {
            _resolvedName =
                (data['nama'] ?? data['name'] ?? 'Pelanggan Sahabatku')
                    .toString();
          });
        }
      }
    } catch (_) {}
  }

  // ==========================================
  // 🧠 OTAK MIMIN AI KHUSUS CUSTOMER (GEMINI 2.5 FLASH)
  // ==========================================
  Future<void> _panggilAIGemini(String pesanCustomer, {File? imageFile}) async {
    const apiKey = AppSecrets.geminiApiKey;
    if (apiKey.trim().isEmpty) return;

    if (mounted) setState(() => _isAiTyping = true);

    try {
      // 1. Ambil 6 pesan terakhir untuk konteks obrolan
      final historySnap = await FirebaseFirestore.instance
          .collection('cs_chats')
          .doc(_roomId)
          .collection('messages')
          .orderBy('timestamp', descending: true)
          .limit(6)
          .get();

      String riwayatTeks = "";
      for (var doc in historySnap.docs.reversed) {
        final d = doc.data();
        final senderRaw = (d['sender'] ?? '').toString().toLowerCase();
        final pengirim =
            (senderRaw == 'customer' || senderRaw == 'driver') ? 'Pelanggan' : 'Mimin';
        final teks = (d['text'] ?? '').toString();

        if (teks.isNotEmpty &&
            teks != '📷 Mengirim lampiran gambar' &&
            !teks.contains('antrean prioritas')) {
          riwayatTeks += "$pengirim: $teks\n";
        }
      }

      // 2. System Prompt & SOP Khusus Pelanggan (Ride, Food, Send, SahabatPay)
      String promptLengkap = '''
Kamu adalah "Mimin", asisten virtual Customer Service resmi untuk pelanggan aplikasi superapp lokal "Sahabatku Delivery" di Jatibarang, Indramayu.
Gaya bahasamu ramah, sopan, hangat, dan solutif. Panggil pelanggan dengan sebutan "Kak $_resolvedName" atau "Kak".

[SOP LAYANAN PELANGGAN SAHABATKU DELIVERY]
1. CARA TOP-UP SAHABATPAY: "Untuk mengisi saldo SahabatPay, Kakak bisa buka menu SahabatPay di halaman utama, pilih nominal Top-Up, lalu selesaikan pembayaran melalui Midtrans (bisa via QRIS, Virtual Account Bank, atau E-Wallet) ya Kak."
2. SALDO SAHABATPAY BELUM MASUK / TERPOTONG GANDA: "Mohon maaf atas ketidaknyamanannya Kak. Untuk kendala saldo SahabatPay yang belum masuk atau terpotong, Mimin langsung sambungkan laporan ini ke tim keuangan pusat untuk pengecekan mutasi Midtrans ya. [ESKALASI_CS]"
3. PEMBATALAN PESANAN (RIDE/FOOD/SEND): "Pesanan hanya bisa dibatalkan selama driver belum mengambil makanan atau barang ya Kak. Jika driver sudah di jalan atau tidak bisa dihubungi, Mimin bantu teruskan ke tim operasional. [ESKALASI_CS]"
4. KENDALA SAHABAT FOOD (MAKANAN KURANG / SALAH / RUSAK): "Waduh, mohon maaf banget atas kendala pesanannya ya Kak. Silakan kirimkan foto bukti makanannya di chat ini, dan Mimin akan langsung alihkan ke Admin CS kami untuk proses kompensasi/refund. [ESKALASI_CS]"
5. BARANG TERTINGGAL ATAU PAKET SAHABAT SEND BERMASalah: "Jangan khawatir Kak, laporan barang tertinggal/kendala paket ini langsung Mimin prioritaskan ke Admin Pusat agar tim kami segera menghubungi Mitra Driver terkait ya. [ESKALASI_CS]"
6. MINTA ADMIN MANUSIA / KOMPLAIN KERAS: Jika pelanggan marah, minta bicara dengan manusia/admin, atau mengirim foto bukti transaksi/makanan: "Baik Kak, agar kendala Kakak segera ditindaklanjuti secara tuntas, Mimin alihkan percakapan ini ke Agen CS Resmi kami ya. Mohon ditunggu sebentar. [ESKALASI_CS]"

[ATURAN KETAT]
- Jawab singkat, jelas, dan sopan (maksimal 2-3 kalimat).
- WAJIB sertakan kode persis [ESKALASI_CS] di akhir kalimat HANYA JIKA masalah membutuhkan cek manual manusia (masalah uang/saldo, refund makanan, barang hilang, atau pelanggan meminta admin).
- Jika pelanggan mengirim gambar, sebutkan secara singkat apa yang terlihat di gambar dengan empati.

[RIWAYAT OBROLAN SEBELUMNYA]
$riwayatTeks

Balas pesan terbaru dari Pelanggan berikut ini:
Pelanggan: $pesanCustomer
Mimin:
''';

      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
        safetySettings: [
          SafetySetting(HarmCategory.harassment, HarmBlockThreshold.none),
          SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.none),
          SafetySetting(HarmCategory.sexuallyExplicit, HarmBlockThreshold.none),
          SafetySetting(HarmCategory.dangerousContent, HarmBlockThreshold.none),
        ],
      );

      List<Part> promptParts = [TextPart(promptLengkap)];

      if (imageFile != null) {
        final imageBytes = await imageFile.readAsBytes();
        promptParts.add(DataPart('image/jpeg', imageBytes));
      }

      final response = await model.generateContent([Content.multi(promptParts)]);
      String rawBalasan = response.text ?? '';

      bool butuhManusia =
          rawBalasan.contains('[ESKALASI_CS]') || imageFile != null;
      String balasanBersih = rawBalasan.replaceAll('[ESKALASI_CS]', '').trim();

      if (balasanBersih.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('cs_chats')
            .doc(_roomId)
            .collection('messages')
            .add({
          'sender': 'admin',
          'sender_name': 'Mimin AI (Gemini) ✨',
          'text': balasanBersih,
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': false,
        });

        await FirebaseFirestore.instance.collection('cs_chats').doc(_roomId).set({
          'user_name': _resolvedName,
          'user_role': widget.userRole,
          'kategori': widget.kategori,
          'last_message': '✨ Mimin: $balasanBersih',
          'last_updated': FieldValue.serverTimestamp(),
          'is_ai_active': !butuhManusia,
          'unread_by_admin': butuhManusia,
          'status': butuhManusia ? 'open' : 'bot_active',
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("🚨 Error Gemini AI Customer: $e");
      String pesanFallback =
          "Pesan Kakak sudah masuk ke antrean prioritas kami. Agen CS Sahabatku akan segera membalas pesan Kakak ya.";

      await FirebaseFirestore.instance
          .collection('cs_chats')
          .doc(_roomId)
          .collection('messages')
          .add({
        'sender': 'admin',
        'sender_name': 'Sistem Sahabatku',
        'text': pesanFallback,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      await FirebaseFirestore.instance.collection('cs_chats').doc(_roomId).set({
        'user_name': _resolvedName,
        'user_role': widget.userRole,
        'kategori': widget.kategori,
        'last_message': pesanFallback,
        'last_updated': FieldValue.serverTimestamp(),
        'unread_by_admin': true,
        'is_ai_active': false,
        'status': 'open',
      }, SetOptions(merge: true));
    } finally {
      if (mounted) setState(() => _isAiTyping = false);
    }
  }

  // ==========================================
  // 1. FUNGSI KIRIM PESAN TEKS
  // ==========================================
  Future<void> _kirimPesan({String? teksOtomatis}) async {
    final String teks = (teksOtomatis ?? _pesanController.text).trim();
    if (teks.isEmpty) return;

    if (teksOtomatis == null) {
      _pesanController.clear();
    }

    try {
      final DocumentSnapshot chatDoc = await FirebaseFirestore.instance
          .collection('cs_chats')
          .doc(_roomId)
          .get();

      bool isAiActive = true;
      String currentStatus = 'bot_active';

      if (chatDoc.exists && chatDoc.data() != null) {
        final data = chatDoc.data() as Map<String, dynamic>;
        if (data['status'] == 'closed') {
          isAiActive = true;
          currentStatus = 'bot_active';
        } else {
          isAiActive = data['is_ai_active'] ?? true;
          currentStatus = isAiActive ? 'bot_active' : 'in_progress';
        }
      }

      // Gunakan 'customer' huruf kecil agar sinkron dengan SupportView.jsx & ChatCSView
      await FirebaseFirestore.instance
          .collection('cs_chats')
          .doc(_roomId)
          .collection('messages')
          .add({
        'sender': 'customer',
        'sender_name': _resolvedName,
        'text': teks,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      await FirebaseFirestore.instance.collection('cs_chats').doc(_roomId).set({
        'user_name': _resolvedName,
        'user_role': widget.userRole,
        'kategori': widget.kategori,
        'last_message': teks,
        'last_updated': FieldValue.serverTimestamp(),
        'unread_by_admin': true,
        'is_ai_active': isAiActive,
        'status': currentStatus,
      }, SetOptions(merge: true));

      if (isAiActive) {
        _panggilAIGemini(teks);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengirim pesan')),
        );
      }
    }
  }

  // ==========================================
  // 2. FUNGSI KIRIM LAMPIRAN GAMBAR BUKTI
  // ==========================================
  Future<void> _kirimGambar() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (image == null) return;

    setState(() => _isUploading = true);

    try {
      final String timeStamp = DateTime.now().millisecondsSinceEpoch.toString();
      // Disimpan ke folder berkas_driver yang sudah diizinkan public write di Storage Rules
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('berkas_driver/cs_cust_${_roomId}_$timeStamp.jpg');

      await storageRef.putFile(File(image.path));
      final String imageUrl = await storageRef.getDownloadURL();

      await FirebaseFirestore.instance
          .collection('cs_chats')
          .doc(_roomId)
          .collection('messages')
          .add({
        'sender': 'customer',
        'sender_name': _resolvedName,
        'text': '📷 Mengirim lampiran gambar',
        'imageUrl': imageUrl,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      await FirebaseFirestore.instance.collection('cs_chats').doc(_roomId).set({
        'user_name': _resolvedName,
        'user_role': widget.userRole,
        'kategori': widget.kategori,
        'last_message': '📷 Lampiran Gambar Pelanggan',
        'last_updated': FieldValue.serverTimestamp(),
        'unread_by_admin': true,
        'is_ai_active': false,
        'status': 'open',
      }, SetOptions(merge: true));

      _panggilAIGemini(
        "Saya melampirkan gambar bukti kendala pesanan/pembayaran.",
        imageFile: File(image.path),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunggah gambar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  // ==========================================
  // 3. FUNGSI ESKALASI MANUAL (SESUAI GAMBAR 3.3 PROPOSAL)
  // ==========================================
  Future<void> _hubungiAdminManusia() async {
    await FirebaseFirestore.instance.collection('cs_chats').doc(_roomId).set({
      'user_name': _resolvedName,
      'user_role': widget.userRole,
      'kategori': widget.kategori,
      'is_ai_active': false,
      'unread_by_admin': true,
      'status': 'open',
      'last_updated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await FirebaseFirestore.instance
        .collection('cs_chats')
        .doc(_roomId)
        .collection('messages')
        .add({
      'sender': 'admin',
      'sender_name': 'Sistem Sahabatku',
      'text':
          '🔄 Percakapan telah dialihkan ke Agen CS Manusia. Mohon tunggu, tim kami akan segera membalas pesan Kakak.',
      'timestamp': FieldValue.serverTimestamp(),
      'isRead': false,
    });
  }

  Future<void> _aktifkanKembaliAI() async {
    await FirebaseFirestore.instance.collection('cs_chats').doc(_roomId).set({
      'is_ai_active': true,
      'status': 'bot_active',
      'last_updated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: _textPrimary, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE4E4E7), height: 0.8),
        ),
        title: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('cs_chats')
              .doc(_roomId)
              .snapshots(),
          builder: (context, snap) {
            bool isAi = true;
            if (snap.hasData && snap.data!.exists) {
              final d = snap.data!.data() as Map<String, dynamic>;
              isAi = d['is_ai_active'] ?? true;
            }
            return Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isAi
                        ? _brandBlue.withOpacity(0.1)
                        : Colors.green.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isAi ? Icons.auto_awesome_rounded : Icons.support_agent_rounded,
                    color: isAi ? _brandBlue : Colors.green.shade700,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAi ? 'Mimin AI Sahabatku' : 'Agen CS Sahabatku',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        isAi
                            ? 'Asisten Pintar 24/7 • Respon Instan'
                            : 'Ditangani Tim Pusat',
                        style: TextStyle(
                          color: isAi ? _brandBlue : Colors.green.shade700,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isAi)
                  TextButton(
                    onPressed: _hubungiAdminManusia,
                    child: Text(
                      'Hubungi Admin',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _brandBlue,
                      ),
                    ),
                  )
                else
                  TextButton(
                    onPressed: _aktifkanKembaliAI,
                    child: const Text(
                      'Gunakan AI',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.green,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      body: Column(
        children: [
          // 1. DAFTAR PESAN + EMPTY STATE DENGAN QUICK CHIPS
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('cs_chats')
                  .doc(_roomId)
                  .collection('messages')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data?.docs ?? [];

                if (docs.isEmpty) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const SizedBox(height: 24),
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: _brandBlue.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.support_agent_rounded,
                            size: 32,
                            color: _brandBlue,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Halo Kak $_resolvedName!',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: _textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Ada kendala pesanan Ride, Food, Send, atau Top-Up SahabatPay? Pilih topik di bawah atau ketik langsung keluhanmu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: _textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'PERTANYAAN POPULER',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _textSecondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ..._quickQuestions.map(
                          (q) => Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                side: const BorderSide(color: Color(0xFFE4E4E7)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () => _kirimPesan(teksOtomatis: q),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      q,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.north_east_rounded,
                                    size: 16,
                                    color: _brandBlue,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final msgData = doc.data() as Map<String, dynamic>;

                    // Kompatibel dengan data lama ('Customer') maupun baru ('customer')
                    final String senderRaw =
                        (msgData['sender'] ?? '').toString().toLowerCase();
                    final bool isMe =
                        senderRaw == 'customer' || senderRaw == 'driver';

                    final String? imageUrl = msgData['imageUrl'];
                    final String isiPesan =
                        (msgData['text'] ?? msgData['message'] ?? '')
                            .toString();
                    final String senderLabel =
                        (msgData['sender_name'] ?? '').toString();
                    final bool isRead = msgData['isRead'] ?? false;

                    if (!isMe && !isRead) {
                      doc.reference.update({'isRead': true});
                    }

                    final Timestamp? ts = msgData['timestamp'] as Timestamp?;
                    final String waktuChat = ts != null
                        ? DateFormat('HH:mm').format(ts.toDate())
                        : DateFormat('HH:mm').format(DateTime.now());

                    return Align(
                      alignment:
                          isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isMe ? _brandBlue : Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft:
                                isMe ? const Radius.circular(16) : Radius.zero,
                            bottomRight:
                                isMe ? Radius.zero : const Radius.circular(16),
                          ),
                          border: isMe
                              ? null
                              : Border.all(
                                  color: const Color(0xFFE4E4E7),
                                  width: 0.8,
                                ),
                        ),
                        child: Column(
                          crossAxisAlignment: isMe
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            if (!isMe && senderLabel.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  senderLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: _brandBlue,
                                  ),
                                ),
                              ),
                            if (imageUrl != null && imageUrl.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    imageUrl,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            if (isiPesan.isNotEmpty &&
                                isiPesan != '📷 Mengirim lampiran gambar')
                              Text(
                                isiPesan,
                                style: TextStyle(
                                  color: isMe ? Colors.white : _textPrimary,
                                  fontSize: 14,
                                  height: 1.38,
                                ),
                              ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  waktuChat,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isMe
                                        ? Colors.white70
                                        : Colors.grey.shade500,
                                  ),
                                ),
                                if (isMe) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    isRead
                                        ? Icons.done_all_rounded
                                        : Icons.check_rounded,
                                    size: 14,
                                    color: isRead
                                        ? Colors.cyanAccent
                                        : Colors.white70,
                                  ),
                                ]
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // 2. INDIKATOR UPLOAD & AI TYPING
          if (_isUploading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _brandBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "Mengunggah bukti gambar...",
                    style: TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),

          if (_isAiTyping)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _brandBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "Mimin AI sedang mengetik solusi...",
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),

          // 3. INPUT BAR
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFE4E4E7), width: 0.8),
              ),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: _brandBlue.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: Icon(Icons.image_outlined, color: _brandBlue),
                      onPressed: _isUploading ? null : _kirimGambar,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pesanController,
                      decoration: InputDecoration(
                        hintText: 'Tulis keluhan atau pertanyaan...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF4F5F7),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _kirimPesan(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: _brandBlue,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                      onPressed: () => _kirimPesan(),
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
}