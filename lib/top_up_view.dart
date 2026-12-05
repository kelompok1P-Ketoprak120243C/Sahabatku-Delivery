import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'midtrans_webview.dart';
import 'top_up_success_view.dart';

class TopUpView extends StatefulWidget {
  const TopUpView({super.key});

  @override
  State<TopUpView> createState() => _TopUpViewState();
}

class _TopUpViewState extends State<TopUpView> {
  final Color brandBlue = const Color(0xFF0085FF);
  final TextEditingController _nominalController = TextEditingController();

  int _selectedNominal = 0;
  bool _isLoading = false;

  final List<int> _presetNominals = [
    10000,
    20000,
    50000,
    100000,
    200000,
    500000
  ];

  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.');
  }

  void _onPresetTapped(int nominal) {
    setState(() {
      _selectedNominal = nominal;
      _nominalController.text = _formatNumber(nominal);
    });
  }

  void _onTextChanged(String value) {
    String cleanValue = value.replaceAll('.', '');
    int parsed = int.tryParse(cleanValue) ?? 0;

    setState(() {
      _selectedNominal = parsed;
    });
  }

  bool get _isValidNominal =>
      _selectedNominal >= 10000 && _selectedNominal <= 500000;

  // FUNGSI PROSES TOP UP YANG SUDAH DILENGKAPI PENCATATAN HISTORI & NOTIFIKASI
  Future<void> _prosesTopUp(int nominal) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harap login terlebih dahulu!')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final HttpsCallable callable = FirebaseFunctions.instanceFor(
        region: 'us-central1',
      ).httpsCallable('createTopUpToken');

      final response = await callable.call(<String, dynamic>{
        'nominal': nominal,
        'uid': user.uid,
        'email': user.email ?? 'user@sahabatkudelivery.com',
      });

      final String redirectUrl = response.data['redirect_url'];

      if (mounted) {
        final result = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (context) => MidtransWebView(url: redirectUrl),
          ),
        );

        if (result == true && mounted) {
          try {
            // 1. Simpan riwayat mutasi
            await FirebaseFirestore.instance.collection('topups').add({
              'id_customer': user.uid,
              'nominal': nominal,
              'metode': 'Midtrans Payment Gateway',
              'status': 'berhasil',
              'created_at': FieldValue.serverTimestamp(),
            });

            // 2. Simpan ke koleksi notifications (akan memicu push notif via Cloud Function)
            final String formattedNominal = nominal.toString().replaceAllMapped(
                  RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                  (Match m) => '${m[1]}.',
                );
            await FirebaseFirestore.instance.collection('notifications').add({
              'id_customer': user.uid,
              'judul': 'Top Up Berhasil',
              'pesan':
                  'Hore! Saldo SahabatPay kamu telah diisi sebesar Rp $formattedNominal melalui Midtrans.',
              'kategori': 'TRANSAKSI',
              'target': 'customers',
              'is_read': false,
              'created_at': FieldValue.serverTimestamp(),
            });

            // 3. Pindah ke halaman sukses dengan nominal asli
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => TopUpSuccessView(nominal: nominal),
                ),
              );
            }
          } catch (dbError) {
            debugPrint("Gagal menyimpan riwayat topup ke Firestore: $dbError");
          }
        }
      }
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
          "FirebaseFunctionsException: ${e.code} | ${e.message} | ${e.details}");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error [${e.code}]: ${e.message ?? 'Sistem sedang sibuk'}',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal Top Up: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal Top Up: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Top Up SahabatPay',
          style: TextStyle(
              color: Colors.black87, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mau isi saldo berapa?',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Pilih nominal instan atau ketik sendiri di bawah.',
                      style: TextStyle(fontSize: 14, color: Colors.black54),
                    ),
                    const SizedBox(height: 32),

                    // Grid Pilihan Nominal
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _presetNominals.map((nominal) {
                        bool isSelected = _selectedNominal == nominal;
                        return GestureDetector(
                          onTap: () => _onPresetTapped(nominal),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: (MediaQuery.of(context).size.width - 60) / 2,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? brandBlue.withOpacity(0.1)
                                  : Colors.grey[50],
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? brandBlue
                                    : Colors.grey[200]!,
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Rp ${_formatNumber(nominal)}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? brandBlue
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 32),
                    const Text('Atau masukkan nominal lainnya',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),

                    // TextField Input Manual
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: Row(
                        children: [
                          const Text('Rp',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _nominalController,
                              onChanged: _onTextChanged,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              style: const TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.w800),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                hintText: '0',
                                hintStyle: TextStyle(color: Colors.black26),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Validasi Text Merah/Hijau
                    Row(
                      children: [
                        Icon(
                          _isValidNominal
                              ? Icons.check_circle
                              : Icons.info_outline,
                          size: 16,
                          color: _isValidNominal ? Colors.green : Colors.black45,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Min. Rp 10.000 - Maks. Rp 500.000',
                          style: TextStyle(
                            fontSize: 12,
                            color:
                                _isValidNominal ? Colors.green : Colors.black45,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Tombol Lanjutkan di paling bawah
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 20,
                      offset: const Offset(0, -5)),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: (_isValidNominal && !_isLoading)
                      ? () => _prosesTopUp(_selectedNominal)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: brandBlue,
                    disabledBackgroundColor: Colors.grey[300],
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 3),
                        )
                      : const Text(
                          'Lanjutkan Pembayaran',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}