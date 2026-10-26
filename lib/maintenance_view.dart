import 'package:flutter/material.dart';

class MaintenanceView extends StatelessWidget {
  final String bannerUrl;

  const MaintenanceView({super.key, required this.bannerUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 🎨 Warna background gue set ke Biru Sahabatku biar nyatu sama warna ujung poster
      backgroundColor: const Color(0xFF0D84FF), 
      body: SafeArea( // 👈 Tambahin SafeArea biar gak nabrak jam/baterai di atas
        child: bannerUrl.isNotEmpty
            ? SizedBox(
                width: double.infinity,
                height: double.infinity,
                child: Image.network(
                  bannerUrl,
                  // 👇 INI OBATNYA: Pakai fitWidth biar lebarnya pas sama layar HP tanpa di-zoom!
                  fit: BoxFit.fitWidth, 
                  alignment: Alignment.center,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Icon(Icons.wifi_off, size: 80, color: Colors.white),
                  ),
                ),
              )
            : const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.build_circle, size: 100, color: Colors.white),
                    SizedBox(height: 24),
                    Text('Sistem Sedang Diperbarui 🛠️', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
      ),
    );
  }
}