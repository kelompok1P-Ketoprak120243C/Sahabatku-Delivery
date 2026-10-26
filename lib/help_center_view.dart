import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HelpCenterView extends StatefulWidget {
  const HelpCenterView({super.key});

  @override
  State<HelpCenterView> createState() => _HelpCenterViewState();
}

class _HelpCenterViewState extends State<HelpCenterView> {
  final Color brandBlue = const Color(0xFF0085FF);
  
  // Penampung ketikan
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _pesanController = TextEditingController();
  
  // Pilihan jenis masalah
  String _jenisKendala = 'Aplikasi Error'; 
  final List<String> _pilihanKendala = ['Aplikasi Error', 'Barang Tertinggal', 'Driver Bermasalah', 'Masalah Pembayaran', 'Lainnya'];
  
  bool _isLoading = false;

  // Fungsi tembak ke laci 'help_tickets'
  Future<void> _kirimLaporan() async {
    if (_namaController.text.isEmpty || _pesanController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Isi nama dan pesan kendalanya dulu ya!'), backgroundColor: Colors.red));
      return;
    }

    setState(() { _isLoading = true; });

    try {
      await FirebaseFirestore.instance.collection('help_tickets').add({
        'nama_pelapor': _namaController.text,
        'jenis_kendala': _jenisKendala,
        'pesan': _pesanController.text,
        'status': 'Menunggu', // Biar masuk hitungan kotak merah di Admin
        'created_at': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Laporan terkirim! Tim CS akan segera mengecek.'), backgroundColor: Colors.green));
        Navigator.pop(context); // Balik ke halaman Profile
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal ngirim: $e'), backgroundColor: Colors.red));
    } finally {
      setState(() { _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.black87), onPressed: () => Navigator.pop(context)),
        title: const Text('Pusat Bantuan', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: brandBlue.withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Icon(Icons.support_agent, color: brandBlue, size: 40),
                  const SizedBox(width: 16),
                  const Expanded(child: Text('Ada kendala? Ceritain ke kami, tim Sahabatku siap bantu 24/7!', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600))),
                ],
              ),
            ),
            const SizedBox(height: 32),

            const Text('Nama Pelapor', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(controller: _namaController, decoration: InputDecoration(filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
            
            const SizedBox(height: 20),
            const Text('Jenis Kendala', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _jenisKendala,
                  isExpanded: true,
                  items: _pilihanKendala.map((String val) => DropdownMenuItem(value: val, child: Text(val))).toList(),
                  onChanged: (newValue) => setState(() => _jenisKendala = newValue!),
                ),
              ),
            ),

            const SizedBox(height: 20),
            const Text('Detail Pesan', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(controller: _pesanController, maxLines: 5, decoration: InputDecoration(hintText: 'Jelaskan masalahnya di sini...', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),

            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity, height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: brandBlue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: _isLoading ? null : _kirimLaporan,
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('Kirim Laporan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}