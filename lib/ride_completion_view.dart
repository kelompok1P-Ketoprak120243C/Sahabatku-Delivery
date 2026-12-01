import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_view.dart';

class RideCompletionView extends StatefulWidget {
  final String orderId;

  const RideCompletionView({super.key, required this.orderId});

  @override
  State<RideCompletionView> createState() => _RideCompletionViewState();
}

class _RideCompletionViewState extends State<RideCompletionView> {
  // Palet Clean Light UI Sahabatku Delivery
  final Color brandBlue = const Color(0xFF0085FF);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _emeraldGreen = Color(0xFF16A34A);
  static const Color _softGreenBg = Color(0xFFECFDF5);
  static const Color _amberGold = Color(0xFFF59E0B);

  int _rating = 5;
  int _tipSelected = 0;
  final TextEditingController _ulasanController = TextEditingController();
  final Set<String> _selectedTags = {};

  String _namaDriver = 'Mitra Sahabatku';
  String _fotoDriver = '';
  String _platNomor = '';
  String _kendaraan = '';
  String _lokasiJemput = '-';
  String _lokasiTujuan = '-';
  String _metodeBayar = 'SahabatPay';
  int _hargaPerjalanan = 0;
  int _saldoCustomer = 0;

  bool _isLoadingData = true;
  bool _isSubmitting = false;

  final List<String> _driverQuickTags = [
    'Driver Ramah',
    'Berkendara Aman',
    'Tepat Waktu',
    'Motor Bersih & Nyaman',
    'Hafal Rute Jalan',
  ];

  @override
  void initState() {
    super.initState();
    _tarikDataDriver();
  }

  @override
  void dispose() {
    _ulasanController.dispose();
    super.dispose();
  }

  String _formatRupiah(num nominal) {
    final String str = nominal.toInt().toString();
    final RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return 'Rp ${str.replaceAllMapped(reg, (Match m) => '${m[1]}.')}';
  }

  String _ratingLabel(int r) {
    switch (r) {
      case 5:
        return '5.0 • Pelayanan Sempurna!';
      case 4:
        return '4.0 • Sangat Puas';
      case 3:
        return '3.0 • Cukup Baik';
      case 2:
        return '2.0 • Kurang Memuaskan';
      default:
        return '1.0 • Mengecewakan';
    }
  }

  Future<void> _tarikDataDriver() async {
    try {
      final String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      var doc = await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .get();

      if (doc.exists && doc.data() != null) {
        final d = doc.data()!;
        final String resolvedCustId = uid.isNotEmpty
            ? uid
            : (d['id_customer'] ?? d['customer_id'] ?? '').toString();

        int currentBalance = 0;
        if (resolvedCustId.isNotEmpty) {
          var custDoc = await FirebaseFirestore.instance
              .collection('customers')
              .doc(resolvedCustId)
              .get();
          if (custDoc.exists) {
            currentBalance =
                (custDoc.data()?['saldo'] as num?)?.toInt() ?? 0;
          }
        }

        if (mounted) {
          setState(() {
            _namaDriver =
                (d['nama_driver'] ?? 'Driver Sahabatku').toString();
            _fotoDriver = (d['foto_driver'] ?? '').toString();
            _platNomor = (d['plat_nomor'] ?? '').toString();
            _kendaraan = (d['kendaraan_driver'] ?? '').toString();
            _lokasiJemput = (d['lokasi_jemput'] ?? '-').toString();
            _lokasiTujuan = (d['lokasi_tujuan'] ?? '-').toString();
            _metodeBayar =
                (d['metode_pembayaran'] ?? 'SahabatPay').toString();
            _hargaPerjalanan = (d['harga'] as num?)?.toInt() ?? 0;
            _saldoCustomer = currentBalance;
            _isLoadingData = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingData = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _namaDriver = 'Driver Sahabatku';
          _isLoadingData = false;
        });
      }
    }
  }

  Future<void> _selesaiDanPulang() async {
    setState(() => _isSubmitting = true);

    try {
      var orderDoc = await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .get();
      final orderData = orderDoc.data() ?? {};

      String customerId = FirebaseAuth.instance.currentUser?.uid ??
          (orderData['id_customer'] ?? orderData['customer_id'] ?? '')
              .toString();
      String idDriver = (orderData['id_driver'] ?? '').toString();

      // 1. PEMOTONGAN SALDO CUSTOMER & PENAMBAHAN SALDO DRIVER JIKA ADA TIP
      if (_tipSelected > 0 && customerId.isNotEmpty) {
        var custDoc = await FirebaseFirestore.instance
            .collection('customers')
            .doc(customerId)
            .get();
        int saldoSekarang =
            (custDoc.data()?['saldo'] as num?)?.toInt() ?? 0;

        if (saldoSekarang < _tipSelected) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal mengirim tip: Saldo SahabatPay kamu (${_formatRupiah(saldoSekarang)}) tidak mencukupi!',
              ),
              backgroundColor: const Color(0xFFE11D48),
              behavior: SnackBarBehavior.floating,
            ),
          );
          setState(() => _isSubmitting = false);
          return;
        }

        // Potong Saldo SahabatPay milik Customer sesuai nominal Tip
        await FirebaseFirestore.instance
            .collection('customers')
            .doc(customerId)
            .update({
          'saldo': FieldValue.increment(-_tipSelected),
        });

        // Tambahkan 100% Tip ke Saldo Driver
        if (idDriver.isNotEmpty) {
          await FirebaseFirestore.instance
              .collection('active_drivers')
              .doc(idDriver)
              .set({
            'saldo': FieldValue.increment(_tipSelected),
          }, SetOptions(merge: true));
        }
      }

      // 2. UPDATE RATING DRIVER
      if (idDriver.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('active_drivers')
            .doc(idDriver)
            .set({
          'total_bintang': FieldValue.increment(_rating),
          'jumlah_ulasan': FieldValue.increment(1),
        }, SetOptions(merge: true));
      }

      // Gabungkan tag ulasan cepat dan teks manual
      final List<String> reviewParts = [
        ..._selectedTags,
        if (_ulasanController.text.trim().isNotEmpty)
          _ulasanController.text.trim(),
      ];
      final String ulasanFinal =
          reviewParts.isEmpty ? '-' : reviewParts.join(', ');

      // 3. SIMPAN ULASAN & NOMINAL TIP KE DOKUMEN ORDER
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .update({
        'rating_buat_driver': _rating,
        'ulasan_buat_driver': ulasanFinal,
        'tip_driver': _tipSelected,
      });

      if (mounted) {
        String pesan = _tipSelected > 0
            ? 'Tip ${_formatRupiah(_tipSelected)} berhasil dikirim dari SahabatPay! Terima kasih atas ulasannya.'
            : 'Terima kasih atas penilaian dan ulasan Anda!';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(pesan),
            backgroundColor: _emeraldGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const HomeView()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim ulasan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgSlate,
      appBar: AppBar(
        title: const Text(
          'Perjalanan Selesai',
          style: TextStyle(
            color: _textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 17,
            letterSpacing: -0.3,
          ),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderLight),
        ),
      ),
      body: _isLoadingData
          ? const _RideCompletionSkeleton()
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 1. KARTU PROFIL MITRA & BINTANG PENILAIAN (CLEAN CARD)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderLight),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _softBlueBg,
                            border: Border.all(
                              color: const Color(0xFFBAE6FD),
                              width: 2,
                            ),
                            image: _fotoDriver.isNotEmpty
                                ? DecorationImage(
                                    image: NetworkImage(_fotoDriver),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: _fotoDriver.isEmpty
                              ? Icon(
                                  Icons.person_rounded,
                                  size: 38,
                                  color: brandBlue,
                                )
                              : null,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Bagaimana perjalananmu bersama',
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _namaDriver,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                          ),
                        ),
                        if (_kendaraan.isNotEmpty ||
                            _platNomor.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (_kendaraan.isNotEmpty) _kendaraan,
                              if (_platNomor.isNotEmpty) _platNomor,
                            ].join(' • '),
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),

                        // Bintang Rating
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (index) {
                            final bool active = index < _rating;
                            return GestureDetector(
                              onTap: () => setState(() => _rating = index + 1),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                                child: Icon(
                                  active
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: active
                                      ? _amberGold
                                      : const Color(0xFFCBD5E1),
                                  size: 40,
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _softBlueBg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _ratingLabel(_rating),
                            style: TextStyle(
                              color: brandBlue,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Quick Review Chips
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: _driverQuickTags.map((tag) {
                            final bool selected = _selectedTags.contains(tag);
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  if (selected) {
                                    _selectedTags.remove(tag);
                                  } else {
                                    _selectedTags.add(tag);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: selected ? _softBlueBg : _bgSlate,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: selected ? brandBlue : _borderLight,
                                  ),
                                ),
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    color:
                                        selected ? brandBlue : _textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. KARTU TIP UNTUK DRIVER (TERINTEGRASI POTONG SALDO SAHABATPAY)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Beri Apresiasi Tip ke Driver?',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: _textPrimary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _softBlueBg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Saldo: ${_formatRupiah(_saldoCustomer)}',
                                style: TextStyle(
                                  color: brandBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '100% tip diteruskan ke mitra dan dipotong dari Saldo SahabatPay Anda.',
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            _buildTipButton(2000, 'Rp 2.000'),
                            const SizedBox(width: 8),
                            _buildTipButton(5000, 'Rp 5.000'),
                            const SizedBox(width: 8),
                            _buildTipButton(10000, 'Rp 10.000'),
                            const SizedBox(width: 8),
                            _buildTipButton(20000, 'Rp 20.000'),
                          ],
                        ),
                        if (_tipSelected > 0) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _saldoCustomer >= _tipSelected
                                  ? _softGreenBg
                                  : const Color(0xFFFFF1F2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _saldoCustomer >= _tipSelected
                                      ? Icons.account_balance_wallet_rounded
                                      : Icons.warning_amber_rounded,
                                  size: 16,
                                  color: _saldoCustomer >= _tipSelected
                                      ? _emeraldGreen
                                      : const Color(0xFFE11D48),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _saldoCustomer >= _tipSelected
                                        ? 'Saldo SahabatPay akan terpotong ${_formatRupiah(_tipSelected)} (Sisa: ${_formatRupiah(_saldoCustomer - _tipSelected)})'
                                        : 'Saldo SahabatPay Anda tidak cukup untuk tip ${_formatRupiah(_tipSelected)}',
                                    style: TextStyle(
                                      color: _saldoCustomer >= _tipSelected
                                          ? _emeraldGreen
                                          : const Color(0xFFE11D48),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3. RINGKASAN RUTE & PEMBAYARAN PERJALANAN
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Perjalanan ($_metodeBayar)',
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              _formatRupiah(_hargaPerjalanan),
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1, color: _borderLight),
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.radio_button_checked_rounded,
                              size: 14,
                              color: brandBlue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _lokasiJemput,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 14,
                              color: Color(0xFFE11D48),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _lokasiTujuan,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. KOLOM PESAN ULASAN (OPSIONAL)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderLight),
                    ),
                    child: TextField(
                      controller: _ulasanController,
                      maxLines: 3,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: _textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Tulis pesan atau masukan buat $_namaDriver (Opsional)...',
                        hintStyle: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: _bgSlate,
                        contentPadding: const EdgeInsets.all(14),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _borderLight),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: brandBlue, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // 5. TOMBOL KIRIM & SELESAI
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      onPressed: _isSubmitting ? null : _selesaiDanPulang,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : Text(
                              _tipSelected > 0
                                  ? 'Kirim Ulasan & Tip ${_formatRupiah(_tipSelected)}'
                                  : 'Kirim Ulasan & Selesai',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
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
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: isSelected ? _softBlueBg : _bgSlate,
            border: Border.all(
              color: isSelected ? brandBlue : _borderLight,
              width: isSelected ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? brandBlue : _textPrimary,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// SKELETON LOADING RIDE COMPLETION (CUSTOMER APP)
// ============================================================================
class _RideCompletionSkeleton extends StatefulWidget {
  const _RideCompletionSkeleton();

  @override
  State<_RideCompletionSkeleton> createState() =>
      _RideCompletionSkeletonState();
}

class _RideCompletionSkeletonState extends State<_RideCompletionSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _shimmerBox({
    double height = 16,
    double? width,
    double radius = 12,
  }) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 0.95).animate(_ctrl),
      child: Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              _shimmerBox(height: 76, width: 76, radius: 38),
              const SizedBox(height: 14),
              _shimmerBox(height: 14, width: 170),
              const SizedBox(height: 8),
              _shimmerBox(height: 20, width: 210),
              const SizedBox(height: 18),
              _shimmerBox(height: 36, width: 230, radius: 20),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _shimmerBox(height: 18, width: 190),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _shimmerBox(height: 40)),
                  const SizedBox(width: 8),
                  Expanded(child: _shimmerBox(height: 40)),
                  const SizedBox(width: 8),
                  Expanded(child: _shimmerBox(height: 40)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}