import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

// Sesuaikan nama file import ini dengan struktur project kamu
import 'cs_chat_view.dart';
import 'customer_login_view.dart';
import 'orders_view.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _textPrimary = const Color(0xFF18181B);
  final Color _textSecondary = const Color(0xFF71717A);
  final Color _bgCanvas = const Color(0xFFF4F5F7);
  final Color _iconDark = const Color(0xFF27272A);

  bool _isUploading = false;

  // Format Rupiah untuk kartu SahabatPay ala Grab OVO Card
  String _formatRupiah(num number) {
    final formatCurrency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );
    return formatCurrency.format(number);
  }

  // ==========================================
  // FUNGSI GANTI FOTO PROFIL
  // ==========================================
  Future<void> _gantiFotoProfil() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
    );

    if (image == null) return;

    setState(() => _isUploading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('customer_profiles/${user.uid}.jpg');
      await storageRef.putFile(File(image.path));

      String imageUrl = await storageRef.getDownloadURL();

      await FirebaseFirestore.instance
          .collection('customers')
          .doc(user.uid)
          .set({'profile_image': imageUrl}, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto profil berhasil diperbarui'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunggah foto: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  // ==========================================
  // BOTTOM SHEET EDIT PROFIL (NAMA & NO HP)
  // ==========================================
  void _bukaModalEditProfil(String currentName, String currentPhone) {
    final nameCtrl = TextEditingController(text: currentName);
    final phoneCtrl = TextEditingController(text: currentPhone == '-' ? '' : currentPhone);
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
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
                  Text(
                    'Ubah Data Profil',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Nama Lengkap',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      hintText: 'Masukkan nama lengkap',
                      filled: true,
                      fillColor: _bgCanvas,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Nomor HP / WhatsApp',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: 'Contoh: 081234567890',
                      filled: true,
                      fillColor: _bgCanvas,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _brandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: saving
                          ? null
                          : () async {
                              if (nameCtrl.text.trim().isEmpty) return;
                              setModalState(() => saving = true);
                              final uid = FirebaseAuth.instance.currentUser?.uid;
                              if (uid != null) {
                                await FirebaseFirestore.instance
                                    .collection('customers')
                                    .doc(uid)
                                    .set({
                                  'nama': nameCtrl.text.trim(),
                                  'phone': phoneCtrl.text.trim(),
                                }, SetOptions(merge: true));
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                      child: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Simpan Perubahan',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: _bgCanvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 20,
        title: Text(
          'Profilku',
          style: TextStyle(
            color: _textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE4E4E7), height: 0.8),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('customers')
            .doc(user?.uid)
            .snapshots(),
        builder: (context, snapshot) {
          String nama = 'Pelanggan Sahabatku';
          String email = user?.email ?? 'Belum ada email';
          String nomorHp = user?.phoneNumber ?? '-';
          String profileImageUrl = '';
          num saldo = 0;

          if (snapshot.hasData && snapshot.data!.exists) {
            var data = snapshot.data!.data() as Map<String, dynamic>;
            nama = (data['nama'] ?? data['name'] ?? nama).toString();
            if (data['email'] != null && data['email'].toString().isNotEmpty) {
              email = data['email'].toString();
            }
            if (data['phone'] != null && data['phone'].toString().isNotEmpty) {
              nomorHp = data['phone'].toString();
            } else if (data['no_hp'] != null && data['no_hp'].toString().isNotEmpty) {
              nomorHp = data['no_hp'].toString();
            }
            profileImageUrl = (data['profile_image'] ?? '').toString();
            saldo = (data['saldo'] ?? 0) as num;
          }

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),

                // ==========================================
                // 1. KARTU IDENTITAS + LOYALTY BAR (GOJEK STYLE)
                // ==========================================
                _buildGojekProfileCard(
                  nama: nama,
                  email: email,
                  nomorHp: nomorHp,
                  profileImageUrl: profileImageUrl,
                ),

                const SizedBox(height: 12),

                // ==========================================
                // 2. KARTU FINANSIAL SAHABATPAY (GRAB STYLE)
                // ==========================================
                _buildGrabWalletCards(saldo: saldo),

                const SizedBox(height: 22),

                // ==========================================
                // 3. SEKSI MENU PREFERENSI & AKUN
                // ==========================================
                _buildSectionGroup(
                  sectionTitle: 'Preferensi',
                  items: [
                    _ProfileMenuItem(
                      icon: Icons.verified_user_outlined,
                      title: 'Keamanan akun',
                      onTap: () => _infoFitur('Keamanan akun'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Metode Pembayaran',
                      badgeText: 'SahabatPay',
                      badgeColor: const Color(0xFFE0F2FE),
                      badgeTextColor: _brandBlue,
                      onTap: () => _infoFitur('Metode Pembayaran'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.bookmark_border_rounded,
                      title: 'Alamat tersimpan',
                      onTap: () => _infoFitur('Alamat tersimpan'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.group_outlined,
                      title: 'Akun Keluarga',
                      badgeText: 'Baru',
                      badgeColor: const Color(0xFF15803D),
                      badgeTextColor: Colors.white,
                      onTap: () => _infoFitur('Akun Keluarga'),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 4. SEKSI AKTIVITAS & PENGATURAN
                // ==========================================
                _buildSectionGroup(
                  sectionTitle: 'Aktivitas & Pengaturan',
                  items: [
                    _ProfileMenuItem(
                      icon: Icons.receipt_long_outlined,
                      title: 'Aktivitas & riwayat pesanan',
                      onTap: () {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => OrdersView(userId: user?.uid),
    ),
  );
},
                    ),
                    _ProfileMenuItem(
                      icon: Icons.confirmation_number_outlined,
                      title: 'Promo & voucher',
                      badgeText: 'Promo terbatas',
                      badgeColor: const Color(0xFF15803D),
                      badgeTextColor: Colors.white,
                      onTap: () => _infoFitur('Promo & voucher'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.notifications_none_rounded,
                      title: 'Notifikasi',
                      onTap: () => _infoFitur('Pengaturan notifikasi'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.language_rounded,
                      title: 'Bahasa',
                      trailingText: 'Indonesia',
                      onTap: () => _infoFitur('Pengaturan bahasa'),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 5. SEKSI BANTUAN & LAINNYA (TERHUBUNG KE CS AI)
                // ==========================================
                _buildSectionGroup(
                  sectionTitle: 'Lainnya',
                  items: [
                    _ProfileMenuItem(
                      icon: Icons.help_outline_rounded,
                      title: 'Bantuan & laporan (CS)',
                      onTap: () {
                        final uid = user?.uid ?? 'guest_customer';
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatCSView(
                              driverId: uid,
                              userName: nama,
                              userRole: 'customer',
                              kategori: 'Bantuan Pelanggan',
                            ),
                          ),
                        );
                      },
                    ),
                    _ProfileMenuItem(
                      icon: Icons.description_outlined,
                      title: 'Ketentuan layanan',
                      onTap: () => _infoFitur('Ketentuan layanan'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Kebijakan privasi',
                      onTap: () => _infoFitur('Kebijakan privasi'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.star_border_rounded,
                      title: 'Beri rating aplikasi',
                      onTap: () => _infoFitur('Beri rating'),
                    ),
                    _ProfileMenuItem(
                      icon: Icons.logout_rounded,
                      title: 'Keluar akun',
                      isDestructive: true,
                      onTap: () => _konfirmasiKeluar(context),
                    ),
                  ],
                ),

                const SizedBox(height: 24),
                Center(
                  child: Text(
                    'Sahabatku Delivery v1.0.0 • Jatibarang',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 36),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // WIDGET 1: KARTU PROFIL + STRIP LOYALTY ALA GOJEK
  // ==========================================
  Widget _buildGojekProfileCard({
    required String nama,
    required String email,
    required String nomorHp,
    required String profileImageUrl,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE4E4E7), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Avatar dengan indikator ubah foto
                GestureDetector(
                  onTap: _isUploading ? null : _gantiFotoProfil,
                  child: Stack(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFEFF6FF),
                          border: Border.all(
                            color: const Color(0xFFDBEAFE),
                            width: 1.5,
                          ),
                        ),
                        child: ClipOval(
                          child: profileImageUrl.isNotEmpty
                              ? Image.network(
                                  profileImageUrl,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (ctx, child, progress) =>
                                      progress == null
                                          ? child
                                          : const Center(
                                              child: SizedBox(
                                                width: 18,
                                                height: 18,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              ),
                                            ),
                                )
                              : Center(
                                  child: Text(
                                    nama.isNotEmpty ? nama[0].toUpperCase() : 'S',
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: _brandBlue,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: _textPrimary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: _isUploading
                              ? const Padding(
                                  padding: EdgeInsets.all(3),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 10,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // Nama, Email, dan Nomor HP
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: _textSecondary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        nomorHp,
                        style: TextStyle(
                          fontSize: 13,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),

                // Tombol Pensil Edit ala Gojek
                IconButton(
                  onPressed: () => _bukaModalEditProfil(nama, nomorHp),
                  icon: Icon(
                    Icons.edit_rounded,
                    size: 20,
                    color: _iconDark,
                  ),
                ),
              ],
            ),
          ),

          // Banner Bawah menyatu ala "Join GoStar" di Gojek
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFFEF3C7), // Amber lembut
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(15)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.stars_rounded,
                  color: Color(0xFFB45309),
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Sahabat Club • Warga Lokal Jatibarang',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF78350F),
                    ),
                  ),
                ),
                const Text(
                  'Lihat benefit',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Color(0xFF78350F),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 11,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // WIDGET 2: KARTU DOMPET MINI ALA GRAB (OVO / SUPERBANK)
  // ==========================================
  Widget _buildGrabWalletCards({required num saldo}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Kartu SahabatPay
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE4E4E7), width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: _brandBlue.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 15,
                          color: _brandBlue,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F4F5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Utama',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'SahabatPay',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatRupiah(saldo),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Kartu Voucher & Promo Aktif
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0085FF), Color(0xFF0055B3)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.local_offer_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Hemat',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Paket Langganan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Gratis ongkir UMKM',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.85),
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
  // WIDGET 3: GRUP MENU BERSIH MONOKROM ALA GOJEK
  // ==========================================
  Widget _buildSectionGroup({
    required String sectionTitle,
    required List<_ProfileMenuItem> items,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              sectionTitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _textSecondary,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE4E4E7), width: 0.8),
            ),
            child: Column(
              children: items.asMap().entries.map((entry) {
                int idx = entry.key;
                _ProfileMenuItem item = entry.value;
                bool isLast = idx == items.length - 1;

                Color itemColor =
                    item.isDestructive ? const Color(0xFFDC2626) : _iconDark;

                return Column(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.vertical(
                        top: idx == 0 ? const Radius.circular(16) : Radius.zero,
                        bottom: isLast ? const Radius.circular(16) : Radius.zero,
                      ),
                      onTap: item.onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Icon(item.icon, size: 22, color: itemColor),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      item.title,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: item.isDestructive
                                            ? const Color(0xFFDC2626)
                                            : _textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (item.badgeText != null) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: item.badgeColor,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        item.badgeText!,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: item.badgeTextColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (item.trailingText != null) ...[
                              Text(
                                item.trailingText!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: Colors.grey.shade500,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!isLast)
                      const Divider(
                        height: 1,
                        thickness: 0.7,
                        indent: 52,
                        endIndent: 16,
                        color: Color(0xFFF1F5F9),
                      ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  void _infoFitur(String namaFitur) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Menu $namaFitur segera hadir'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _konfirmasiKeluar(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Keluar dari Akun?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Kamu harus masuk kembali untuk memesan layanan Sahabatku Delivery.',
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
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
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CustomerLoginView(),
                  ),
                  (route) => false,
                );
              }
            },
            child: const Text(
              'Ya, Keluar',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuItem {
  final IconData icon;
  final String title;
  final String? badgeText;
  final Color? badgeColor;
  final Color? badgeTextColor;
  final String? trailingText;
  final bool isDestructive;
  final VoidCallback onTap;

  _ProfileMenuItem({
    required this.icon,
    required this.title,
    this.badgeText,
    this.badgeColor,
    this.badgeTextColor,
    this.trailingText,
    this.isDestructive = false,
    required this.onTap,
  });
}