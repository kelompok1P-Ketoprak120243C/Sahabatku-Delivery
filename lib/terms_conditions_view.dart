import 'package:flutter/material.dart';

class TermsConditionsView extends StatelessWidget {
  const TermsConditionsView({super.key});

  final Color brandBlue = const Color(0xFF0085FF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: brandBlue,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Syarat & Ketentuan',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Image.asset(
                'assets/images/sahabatku.png', // Logo Sahabatku
                height: 60,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Syarat dan Ketentuan Sahabatku Delivery',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pembaruan Terakhir: 11 Mei 2026',
              style: TextStyle(fontSize: 14, color: Colors.black54),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Divider(thickness: 1, color: Color(0xFFE2E8F0)),
            ),
            
            // Isi S&K
            _buildSection(
              '1. Ketentuan Umum',
              'Dengan mengunduh, memasang, dan/atau menggunakan aplikasi Sahabatku Delivery, Anda setuju bahwa Anda telah membaca, memahami, menerima dan menyetujui Ketentuan Penggunaan ini. Jika Anda tidak menyetujui Ketentuan Penggunaan ini, mohon untuk tidak menggunakan aplikasi kami.',
            ),
            _buildSection(
              '2. Layanan Pengiriman',
              'Kami menyediakan layanan perantara antara Anda dan mitra pengemudi (Driver) untuk keperluan transportasi, pengiriman makanan, dan pengiriman barang. Sahabatku Delivery tidak bertanggung jawab secara langsung atas kerusakan barang selama perjalanan, namun kami akan membantu proses mediasi.',
            ),
            _buildSection(
              '3. Tarif dan Pembayaran',
              'Tarif layanan yang tertera di aplikasi adalah tarif pasti sebelum potongan promo (jika ada). Pembayaran dapat dilakukan secara tunai (Cash) maupun non-tunai melalui dompet digital SuperPay.',
            ),
            _buildSection(
              '4. Penggunaan Promo',
              'Voucher atau kode promo hanya dapat digunakan sesuai dengan syarat dan ketentuan masing-masing promo. Pihak Sahabatku Delivery berhak membatalkan promo jika terdeteksi adanya kecurangan.',
            ),
            _buildSection(
              '5. Privasi dan Keamanan',
              'Kami menjaga kerahasiaan data pribadi Anda (seperti lokasi, nomor telepon, dan riwayat pesanan) sesuai dengan kebijakan privasi kami. Kami tidak akan menjual data Anda kepada pihak ketiga.',
            ),
            
            const SizedBox(height: 20),
            Center(
              child: Text(
                'Terima kasih telah mempercayakan perjalanan\ndan kiriman Anda kepada Sahabatku Delivery.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // Widget pembantu buat bikin teksnya rapi
  Widget _buildSection(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.6),
            textAlign: TextAlign.justify,
          ),
        ],
      ),
    );
  }
}