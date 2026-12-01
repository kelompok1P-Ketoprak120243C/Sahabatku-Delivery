import 'package:flutter/material.dart';

class RestoTutupView extends StatelessWidget {
  final String namaToko;
  final String jamBuka;
  final String jamTutup;
  final String alasan;

  const RestoTutupView({
    super.key,
    required this.namaToko,
    required this.jamBuka,
    required this.jamTutup,
    required this.alasan,
  });

  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          namaToko,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textPrimary),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: _bgSlate,
                shape: BoxShape.circle,
                border: Border.all(color: _borderLight),
              ),
              child: const Icon(Icons.storefront_outlined, size: 44, color: _textSecondary),
            ),
            const SizedBox(height: 24),
            const Text(
              'Restoran Sedang Tutup',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              alasan,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, color: _textSecondary, height: 1.45),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: _bgSlate,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderLight),
              ),
              child: Text(
                'Jam Operasional: $jamBuka – $jamTutup WIB',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _textPrimary),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Pilih Restoran Lain', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}