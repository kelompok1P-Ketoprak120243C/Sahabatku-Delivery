import 'package:flutter/material.dart';

class TermsOfServiceView extends StatelessWidget {
  const TermsOfServiceView({super.key});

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
          'Ketentuan Layanan',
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
          // HEADER BANNER KETENTUAN LAYANAN
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF0085FF)],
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
                        Icons.gavel_rounded,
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
                            'Ketentuan Layanan',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Berlaku efektif: Oktober 2026',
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
                  'Harap baca syarat dan ketentuan penggunaan layanan ini dengan saksama sebelum memesan layanan transportasi, kuliner, maupun pengiriman barang di Sahabatku Delivery.',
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

          // ISI PASAL KETENTUAN LAYANAN
          ..._termsSections.map((section) => _buildSectionCard(section['title']!, section['content']!)),

          const SizedBox(height: 10),
          const Center(
            child: Text(
              '© 2026 Sahabatku Group • Seluruh Hak Cipta Dilindungi',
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

  static const List<Map<String, String>> _termsSections = [
    {
      'title': '1. Ketentuan Umum & Peran Platform',
      'content':
          'Sahabatku Delivery adalah aplikasi teknologi yang mempertemukan Pelanggan dengan Mitra Pengemudi dan Mitra Usaha (UMKM Kuliner) independen. Sahabatku Delivery bertindak sebagai fasilitator sistem pemesanan dan pembayaran, bukan sebagai penyedia layanan transportasi atau produsen makanan secara langsung.'
    },
    {
      'title': '2. Pendaftaran & Keamanan Akun Pelanggan',
      'content':
          '• Pelanggan wajib mendaftar menggunakan identitas asli dan aktif melalui metode Email atau Google Sign-In.\n'
          '• Pelanggan bertanggung jawab penuh atas kerahasiaan akses akun dan seluruh aktivitas transaksi yang terjadi di dalam akun miliknya.\n'
          '• Dilarang menyalahgunakan aplikasi untuk pemesanan fiktif, tindakan penipuan, atau perbuatan yang melanggar hukum di Indonesia.'
    },
    {
      'title': '3. Aturan Layanan (Ride, Food, & Send)',
      'content':
          '• Sahabat Ride: Layanan ojek roda dua untuk maksimal 1 (satu) penumpang dengan kewajiban mengenakan helm serta mematuhi rambu lalu lintas.\n'
          '• Sahabat Food: Layanan pesan-antar kuliner dari Mitra UMKM. Kualitas produk, kehalalan, dan ketersediaan stok merupakan tanggung jawab Mitra Usaha.\n'
          '• Sahabat Send: Layanan kurir barang instan. Pelanggan dilarang keras mengirimkan barang ilegal, narkotika, senjata tajam, bahan mudah terbakar/meledak, maupun hewan hidup.'
    },
    {
      'title': '4. Tarif, Pembayaran & Dompet SahabatPay',
      'content':
          '• Tarif dihitung otomatis oleh sistem berdasarkan jarak koordinat GPS di Google Maps dan biaya jasa layanan aplikasi.\n'
          '• Pembayaran dapat dilakukan secara Tunai kepada Mitra Pengemudi atau non-tunai menggunakan saldo dompet digital SahabatPay.\n'
          '• Pengisian saldo (Top-Up) SahabatPay diproses melalui gerbang pembayaran resmi Midtrans (QRIS, Virtual Account, & E-Wallet).'
    },
    {
      'title': '5. Kebijakan Pembatalan & Pengembalian Dana',
      'content':
          '• Pelanggan tidak dapat membatalkan pesanan secara sepihak apabila Mitra Pengemudi telah berada di lokasi penjemputan atau makanan telah diproses oleh Mitra Usaha.\n'
          '• Apabila pesanan berbayar SahabatPay batal karena stok habis atau kendala sistem, dana akan dikembalikan 100% secara otomatis ke saldo SahabatPay Pelanggan.'
    },
    {
      'title': '6. Etika Pengguna & Sanksi Pemblokiran',
      'content':
          'Pelanggan dan Mitra wajib saling menjaga kesopanan. Tindakan intimidasi, pelecehan verbal/fisik, atau kecurangan transaksi akan mengakibatkan penangguhan hingga pemblokiran akun permanen. Segala keluhan dapat disampaikan melalui fitur Pusat Bantuan 24/7.'
    },
  ];
}