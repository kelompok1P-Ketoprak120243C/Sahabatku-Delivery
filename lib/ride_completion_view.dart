import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart'; 
import 'home_view.dart'; // <-- WAJIB IMPORT HOME VIEW

class RideCompletionView extends StatefulWidget {
  final String orderId; 
  
  const RideCompletionView({super.key, required this.orderId}); 

  @override
  State<RideCompletionView> createState() => _RideCompletionViewState();
}

class _RideCompletionViewState extends State<RideCompletionView> {
  final Color brandBlue = const Color(0xFF0085FF); 

  int _rating = 5;
  int _tipSelected = 0; 
  final TextEditingController _ulasanController = TextEditingController(); 

  String _namaDriver = 'Memuat...';
  String _fotoDriver = '';
  bool _isLoadingData = true;
  bool _isSubmitting = false; 

  @override
  void initState() {
    super.initState();
    _tarikDataDriver(); 
  }

  Future<void> _tarikDataDriver() async {
    try {
      var doc = await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).get();
      if (doc.exists) {
        setState(() {
          _namaDriver = doc.data()?['nama_driver'] ?? 'Driver Sahabatku';
          _fotoDriver = doc.data()?['foto_driver'] ?? '';
          _isLoadingData = false;
        });
      }
    } catch (e) {
      setState(() {
        _namaDriver = 'Driver Sahabatku';
        _isLoadingData = false;
      });
    }
  }

  Future<void> _selesaiDanPulang() async {
    setState(() => _isSubmitting = true);

    try {
      String customerId = FirebaseAuth.instance.currentUser?.uid ?? '';
      
      var orderDoc = await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).get();
      String idDriver = orderDoc.data()?['id_driver'] ?? '';

      if (_tipSelected > 0 && customerId.isNotEmpty) {
        var custDoc = await FirebaseFirestore.instance.collection('customers').doc(customerId).get();
        int saldoSekarang = custDoc.data()?['saldo'] ?? 0;

        if (saldoSekarang < _tipSelected) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Gagal ngasih tip: Saldo SuperPay kamu tidak mencukupi!'),
            backgroundColor: Colors.red,
          ));
          setState(() => _isSubmitting = false);
          return; 
        }

        await FirebaseFirestore.instance.collection('customers').doc(customerId).update({
          'saldo': FieldValue.increment(-_tipSelected),
        });

        if (idDriver.isNotEmpty) {
          await FirebaseFirestore.instance.collection('active_drivers').doc(idDriver).set({
            'saldo': FieldValue.increment(_tipSelected),
          }, SetOptions(merge: true));
        }
      }

      if (idDriver.isNotEmpty) {
        await FirebaseFirestore.instance.collection('active_drivers').doc(idDriver).set({
          'total_bintang': FieldValue.increment(_rating),
          'jumlah_ulasan': FieldValue.increment(1),
        }, SetOptions(merge: true));
      }

      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'rating_buat_driver': _rating,
        'ulasan_buat_driver': _ulasanController.text.isEmpty ? '-' : _ulasanController.text,
        'tip_driver': _tipSelected, 
      });

      if (mounted) {
        String pesan = _tipSelected > 0 
            ? 'Tip Rp $_tipSelected berhasil dikirim! Terima kasih atas ulasannya.' 
            : 'Terima kasih atas ulasannya!';
            
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(pesan),
          backgroundColor: Colors.green, 
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
        
        // FIX BUG: Paksa buka HomeView dan hapus semua tumpukan layar yang rusak
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const HomeView()),
          (route) => false,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal ngirim ulasan: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA), 
      appBar: AppBar(
        title: const Text('Perjalanan Selesai', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFFF8F9FA),
        elevation: 0,
        foregroundColor: Colors.black87,
        automaticallyImplyLeading: false, 
        centerTitle: true,
      ),
      body: _isLoadingData 
        ? Center(child: CircularProgressIndicator(color: brandBlue))
        : SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 5))],
              ),
              child: CircleAvatar(
                radius: 45, 
                backgroundColor: Colors.grey.shade300,
                backgroundImage: _fotoDriver.isNotEmpty ? NetworkImage(_fotoDriver) : null,
                child: _fotoDriver.isEmpty ? const Icon(Icons.person, size: 45, color: Colors.white) : null,
              ),
            ),
            const SizedBox(height: 20),
            
            Text(
              'Gimana perjalanan bareng\n$_namaDriver?', 
              textAlign: TextAlign.center, 
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.black87, height: 1.3)
            ),
            const SizedBox(height: 24),
            
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  return GestureDetector(
                    onTap: () => setState(() => _rating = index + 1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: Icon(
                        index < _rating ? Icons.star_rounded : Icons.star_outline_rounded, 
                        color: const Color(0xFFFFB800), 
                        size: 45
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 32),

            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
              ),
              child: TextField(
                controller: _ulasanController,
                maxLines: 3,
                style: const TextStyle(fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Ada pesan buat $_namaDriver? (Opsional)',
                  hintStyle: const TextStyle(color: Colors.black38),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
            ),
            const SizedBox(height: 32),

            const Align(
              alignment: Alignment.centerLeft, 
              child: Text('Kasih tip buat Driver? (Opsional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87))
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTipButton(2000, 'Rp 2Rb'),
                _buildTipButton(5000, 'Rp 5Rb'),
                _buildTipButton(10000, 'Rp 10Rb'),
              ],
            ),
            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandBlue, 
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                  shadowColor: brandBlue.withOpacity(0.5),
                ),
                onPressed: _isSubmitting ? null : _selesaiDanPulang, 
                child: _isSubmitting 
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                    : const Text('Kirim & Selesai', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5)),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildTipButton(int amount, String label) {
    bool isSelected = _tipSelected == amount;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _tipSelected = isSelected ? 0 : amount; 
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 6),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? brandBlue.withOpacity(0.08) : Colors.white,
            border: Border.all(
              color: isSelected ? brandBlue : Colors.grey.shade300, 
              width: isSelected ? 2 : 1
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: isSelected ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 5)],
          ),
          child: Center(
            child: Text(
              label, 
              style: TextStyle(
                color: isSelected ? brandBlue : Colors.black54, 
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 15,
              )
            ),
          ),
        ),
      ),
    );
  }
}