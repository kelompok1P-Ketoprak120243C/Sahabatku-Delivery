import 'package:flutter/material.dart';

class PrivacyPolicyView extends StatelessWidget {
  const PrivacyPolicyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF0F172A), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Kebijakan Privasi',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // HEADER BANNER KEBIJAKAN PRIVASI
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kebijakan Privasi Data',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Sesuai Standar UU Pelindungan Data Pribadi',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Sahabatku Delivery berkomitmen penuh untuk melindungi privasi dan keamanan data pribadi Anda selama menggunakan ekosistem layanan kami.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ISI PASAL KEBIJAKAN PRIVASI
          ..._privacySections.map((section) => _buildSectionCard(section['title']!, section['content']!)),

          const SizedBox(height: 10),
          const Center(
            child: Text(
              '© 2026 Sahabatku Group • Keamanan & Privasi Terenkripsi',
              style: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSectionCard(String title, String content) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontSize: 13.5,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  static const List<Map<String, String>> _privacySections = [
    {
      'title': '1. Pengumpulan Data Pribadi Pelanggan',
      'content':
          'Kami mengumpulkan data yang Anda berikan secara langsung maupun otomatis saat menggunakan aplikasi:\n'
          '• Data Profil: Nama lengkap, alamat email, nomor telepon, dan foto profil.\n'
          '• Data Lokasi (GPS): Titik koordinat penjemputan, tujuan pengantaran, dan rute perjalanan secara real-time.\n'
          '• Data Transaksi: Riwayat pemesanan layanan, mutasi pengisian saldo (Top-Up), dan penggunaan SahabatPay.\n'
          '• Data Komunikasi: Riwayat chat dengan pengemudi serta pesan dan foto bukti kendala pada layanan Customer Service.'
    },
    {
      'title': '2. Penggunaan & Pemrosesan Data',
      'content':
          'Data pribadi yang dikumpulkan digunakan secara terbatas untuk:\n'
          '• Menghubungkan pesanan Anda dengan Mitra Pengemudi terdekat dan menyajikan akurasi perhitungan tarif.\n'
          '• Memverifikasi status pembayaran Top-Up SahabatPay secara otomatis.\n'
          '• Mengirimkan pemberitahuan (Push Notification) terkait status pesanan.\n'
          '• Menganalisis dan memberikan solusi cepat atas kendala pelanggan melalui dukungan Asisten AI (Gemini) dan Admin Pusat.'
    },
    {
      'title': '3. Pertukaran Data dengan Mitra & Pihak Ketiga',
      'content':
          'Sahabatku Delivery menjamin tidak akan menjual atau menyewakan data pribadi Anda kepada pihak mana pun. Data hanya dibagikan seperlunya kepada:\n'
          '• Mitra Pengemudi & UMKM: Informasi nama, titik lokasi antar/jemput, dan detail pesanan untuk menyelesaikan order.\n'
          '• Mitra Infrastruktur Resmi: Layanan pemetaan Google Maps API, gerbang pembayaran Midtrans, basis data Google Firebase, serta layanan kecerdasan buatan Google Gemini API.'
    },
    {
      'title': '4. Keamanan Penyimpanan & Biometrik Ekosistem',
      'content':
          'Seluruh data pelanggan disimpan dalam basis data awan terenkripsi dengan aturan keamanan berlapis. Selain itu, demi menjaga keselamatan pelanggan di lapangan, setiap Mitra Pengemudi kami wajib melewati verifikasi dokumen resmi dan pencocokan wajah biometrik sebelum diizinkan menerima pesanan.'
    },
    {
      'title': '5. Hak Kendali Pengguna Atas Data',
      'content':
          'Sebagai pemilik data, Anda memiliki hak penuh untuk:\n'
          '• Mengubah dan memperbarui nama serta foto profil kapan saja melalui menu Profil.\n'
          '• Mencabut izin akses lokasi GPS, kamera, dan notifikasi melalui pengaturan sistem operasi ponsel Anda.\n'
          '• Meminta penghapusan akun beserta data pribadi di dalamnya melalui layanan Pusat Bantuan.'
    },
  ];
}