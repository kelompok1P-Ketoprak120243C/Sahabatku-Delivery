import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shimmer/shimmer.dart';

import 'location_picker_view.dart';
import 'finding_driver_view.dart';
import 'promo_voucher_view.dart';

class SendOrderView extends StatefulWidget {
  const SendOrderView({super.key});

  @override
  State<SendOrderView> createState() => _SendOrderViewState();
}

class _SendOrderViewState extends State<SendOrderView> {
  final TextEditingController _jemputController = TextEditingController();
  final TextEditingController _patokanJemputController = TextEditingController();
  final TextEditingController _antarController = TextEditingController();
  final TextEditingController _patokanAntarController = TextEditingController();
  final TextEditingController _namaPenerimaController = TextEditingController();
  final TextEditingController _hpPenerimaController = TextEditingController();
  final TextEditingController _instruksiController = TextEditingController();

  GoogleMapController? _googleMapController;
  LatLng? _pickupLatLng;
  LatLng? _dropoffLatLng;
  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};
  String _distanceKmText = '';

  static const CameraPosition _initialCameraPosition = CameraPosition(
    target: LatLng(-6.473046, 108.314056),
    zoom: 15.5,
  );

  bool _isFormConfirmationMode = false;
  bool _isInitialLoading = true;
  bool _isCalculatingRoute = false;
  bool _isLoading = false;

  String _kategoriTerpilih = 'Dokumen';
  String _beratTerpilih = 'Kecil (< 5kg)';
  String _paymentMethod = 'SahabatPay';
  int _hargaEstimasi = 15000;
  int _currentSaldo = 0;

  // State Voucher Promo Sahabat Send
  Map? _appliedVoucher;

  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _softBlueBg = const Color(0xFFF0F7FF);
  final Color _softBlueBorder = const Color(0xFFBAE6FD);
  final Color _darkText = const Color(0xFF1E293B);
  final Color _greyText = const Color(0xFF64748B);
  final Color _inputBg = const Color(0xFFF8FAFC);
  final Color _borderLight = const Color(0xFFE2E8F0);
  final Color _emeraldGreen = const Color(0xFF16A34A);

  final List<String> _kategoriList = [
    'Dokumen',
    'Makanan',
    'Pakaian',
    'Pecah Belah',
    'Lainnya',
  ];

  final List<String> _beratList = [
    'Kecil (< 5kg)',
    'Sedang (5-15kg)',
  ];

  final List<String> _quickInstructions = [
    'Titip di satpam komplek',
    'Jangan dibanting / miring',
    'Serahkan langsung ke penerima',
  ];

  final List _quickDestinations = [
    {
      'title': 'Stasiun Jatibarang',
      'subtitle': 'Jl. Mayor Sangun, Jatibarang',
      'latLng': const LatLng(-6.4728, 108.3056),
    },
    {
      'title': 'Kampus POLINDRA',
      'subtitle': 'Jl. Lohbener Lama No.08, Indramayu',
      'latLng': const LatLng(-6.4087, 108.2815),
    },
    {
      'title': 'Pasar Baru Jatibarang',
      'subtitle': 'Pusat Niaga & Toko UMKM',
      'latLng': const LatLng(-6.4754, 108.3112),
    },
    {
      'title': 'Alun-Alun Indramayu',
      'subtitle': 'Pusat Kota Indramayu',
      'latLng': const LatLng(-6.3262, 108.3228),
    },
  ];

  List _recentSendDestinations = [];

  @override
  void initState() {
    super.initState();
    _initSahabatSendData();
  }

  @override
  void dispose() {
    _jemputController.dispose();
    _patokanJemputController.dispose();
    _antarController.dispose();
    _patokanAntarController.dispose();
    _namaPenerimaController.dispose();
    _hpPenerimaController.dispose();
    _instruksiController.dispose();
    super.dispose();
  }

  int get _discountAmount {
    if (_appliedVoucher == null || _hargaEstimasi <= 0) return 0;
    final bool wajibSpay = _appliedVoucher!['khusus_sahabatpay'] != false;
    if (wajibSpay && _paymentMethod != 'SahabatPay') return 0;

    final int minBelanja =
        (_appliedVoucher!['min_belanja'] as num?)?.toInt() ?? 0;
    if (_hargaEstimasi < minBelanja) return 0;

    final String tipe = (_appliedVoucher!['tipe_potongan'] ?? 'nominal')
        .toString()
        .toLowerCase();
    final int nilai =
        (_appliedVoucher!['nilai_potongan'] as num?)?.toInt() ?? 0;
    final int maks =
        (_appliedVoucher!['maks_potongan'] as num?)?.toInt() ?? nilai;

    int potong = nilai;
    if (tipe == 'persen') {
      potong = ((_hargaEstimasi * nilai) / 100).round();
      if (maks > 0 && potong > maks) potong = maks;
    }
    if (potong > _hargaEstimasi) potong = _hargaEstimasi;
    return potong;
  }

  int get _finalOngkirToPay =>
      (_hargaEstimasi - _discountAmount).clamp(0, _hargaEstimasi);

  Future<void> _pilihVoucherSend() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const PromoVoucherView(
          initialServiceFilter: 'SEND',
          isPickerMode: true,
        ),
      ),
    );

    if (result != null && result is Map && mounted) {
      final int minBelanja = (result['min_belanja'] as num?)?.toInt() ?? 0;
      final bool khususSpay = result['khusus_sahabatpay'] != false;

      if (_hargaEstimasi < minBelanja) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Minimal transaksi untuk voucher ini adalah ${_formatRupiah(minBelanja)}',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      setState(() {
        _appliedVoucher = result;
        if (khususSpay) _paymentMethod = 'SahabatPay';
      });
    }
  }

  Future<void> _initSahabatSendData() async {
    setState(() => _isInitialLoading = true);
    await Future.wait([
      _detectCurrentPickupLocation(),
      _fetchCustomerSaldoAndHistory(),
    ]);
    if (mounted) {
      setState(() => _isInitialLoading = false);
    }
  }

  Future<void> _detectCurrentPickupLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _jemputController.text = 'Jatibarang, Indramayu';
        _pickupLatLng = _initialCameraPosition.target;
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _jemputController.text = 'Jatibarang, Indramayu';
          _pickupLatLng = _initialCameraPosition.target;
          return;
        }
      }

      Position pos = await Geolocator.getCurrentPosition();
      LatLng currentLatLng = LatLng(pos.latitude, pos.longitude);
      String addressName = 'Lokasi Anda Saat Ini';

      try {
        List<Placemark> placemarks =
            await placemarkFromCoordinates(pos.latitude, pos.longitude);
        if (placemarks.isNotEmpty) {
          Placemark p = placemarks.first;
          String street = p.street ?? '';
          String subLocality = p.subLocality ?? p.locality ?? '';
          if (street.isNotEmpty) {
            addressName =
                subLocality.isNotEmpty ? '$street, $subLocality' : street;
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _pickupLatLng = currentLatLng;
          _jemputController.text = addressName;
        });
      }
    } catch (e) {
      _jemputController.text = 'Lokasi Anda Saat Ini';
      _pickupLatLng = _initialCameraPosition.target;
    }
  }

  Future<void> _fetchCustomerSaldoAndHistory() async {
    try {
      String uid = FirebaseAuth.instance.currentUser?.uid ?? 'cust_unknown';
      var custDoc = await FirebaseFirestore.instance
          .collection('customers')
          .doc(uid)
          .get();
      if (custDoc.exists && mounted) {
        setState(() {
          _currentSaldo = (custDoc.data()?['saldo'] as num?)?.toInt() ?? 0;
        });
      }

      var snap = await FirebaseFirestore.instance
          .collection('orders')
          .where('id_customer', isEqualTo: uid)
          .limit(6)
          .get();

      final List recents = [];
      final Set<String> seen = {};

      for (var d in snap.docs) {
        final data = d.data();
        final String addr =
            (data['lokasi_antar'] ?? data['lokasi_tujuan'] ?? '').toString();
        if (addr.isNotEmpty && !seen.contains(addr)) {
          seen.add(addr);
          recents.add({
            'title': addr,
            'subtitle': data['nama_penerima'] != null
                ? 'Penerima: ${data['nama_penerima']}'
                : 'Riwayat pengiriman paket',
          });
        }
      }

      if (mounted && recents.isNotEmpty) {
        setState(() => _recentSendDestinations = recents);
      }
    } catch (_) {}
  }

  // PERBAIKAN LOGIKA: PILIH JEMPUT ATAU TUJUAN LEWAT PETA LANGSUNG BUKA HALAMAN KONFIRMASI ORDER!
  Future<void> _openLocationPicker({required bool isPickup}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerView(
          title: isPickup ? 'Titik Jemput Paket' : 'Tujuan Pengiriman Paket',
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        if (isPickup) {
          _jemputController.text = result['name'];
          _pickupLatLng = result['latLng'];
          _markers.removeWhere((m) => m.markerId.value == 'send_pickup');
          _markers.add(
            Marker(
              markerId: const MarkerId('send_pickup'),
              position: _pickupLatLng!,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueAzure,
              ),
            ),
          );
        } else {
          _antarController.text = result['name'];
          _dropoffLatLng = result['latLng'];
        }
        // Langsung tampilkan halaman Peta & Form Konfirmasi Order!
        _isFormConfirmationMode = true;
      });

      if (_pickupLatLng != null && _dropoffLatLng != null) {
        _calculateRouteAndTariff();
      } else if (_pickupLatLng != null) {
        _googleMapController?.animateCamera(
          CameraUpdate.newLatLngZoom(_pickupLatLng!, 15.8),
        );
      }
    }
  }

  void _swapLocations() {
    if (_antarController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Pilih alamat tujuan terlebih dahulu untuk menukar rute.'),
        ),
      );
      return;
    }
    setState(() {
      final tempText = _jemputController.text;
      _jemputController.text = _antarController.text;
      _antarController.text = tempText;

      final tempPatokan = _patokanJemputController.text;
      _patokanJemputController.text = _patokanAntarController.text;
      _patokanAntarController.text = tempPatokan;

      final tempLatLng = _pickupLatLng;
      _pickupLatLng = _dropoffLatLng;
      _dropoffLatLng = tempLatLng;
    });

    if (_pickupLatLng != null && _dropoffLatLng != null) {
      _calculateRouteAndTariff();
    }
  }

  Future<void> _calculateRouteAndTariff() async {
    if (_pickupLatLng == null || _dropoffLatLng == null) return;

    setState(() => _isCalculatingRoute = true);

    const String googleApiKey = "AIzaSyBz4fScPshi6uFe9-mF5_X8vLiOsQ2tBKg";
    PolylinePoints polylinePoints = PolylinePoints(apiKey: googleApiKey);

    try {
      PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
        request: PolylineRequest(
          origin:
              PointLatLng(_pickupLatLng!.latitude, _pickupLatLng!.longitude),
          destination:
              PointLatLng(_dropoffLatLng!.latitude, _dropoffLatLng!.longitude),
          mode: TravelMode.driving,
        ),
      );

      List<LatLng> routeCoords = [];
      double totalMeters = 0.0;

      if (result.points.isNotEmpty) {
        for (int i = 0; i < result.points.length; i++) {
          routeCoords.add(
            LatLng(result.points[i].latitude, result.points[i].longitude),
          );
          if (i < result.points.length - 1) {
            totalMeters += Geolocator.distanceBetween(
              result.points[i].latitude,
              result.points[i].longitude,
              result.points[i + 1].latitude,
              result.points[i + 1].longitude,
            );
          }
        }
      } else {
        totalMeters = Geolocator.distanceBetween(
          _pickupLatLng!.latitude,
          _pickupLatLng!.longitude,
          _dropoffLatLng!.latitude,
          _dropoffLatLng!.longitude,
        );
        routeCoords = [_pickupLatLng!, _dropoffLatLng!];
      }

      double totalKm = totalMeters / 1000;
      if (totalKm < 0.5) totalKm = 1.0;

      int baseTarif = 12000;
      if (totalKm > 4) {
        baseTarif += ((totalKm - 4) * 2500).round();
      }
      if (_beratTerpilih == 'Sedang (5-15kg)') {
        baseTarif += 5000;
      }
      int roundedTarif = (baseTarif / 500).round() * 500;

      if (mounted) {
        setState(() {
          _hargaEstimasi = roundedTarif;
          _distanceKmText = '${totalKm.toStringAsFixed(1)} km';

          _markers
            ..clear()
            ..add(
              Marker(
                markerId: const MarkerId('send_pickup'),
                position: _pickupLatLng!,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueAzure,
                ),
              ),
            )
            ..add(
              Marker(
                markerId: const MarkerId('send_dropoff'),
                position: _dropoffLatLng!,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueRed,
                ),
              ),
            );

          _polylines
            ..clear()
            ..add(
              Polyline(
                polylineId: const PolylineId('send_route'),
                color: _brandBlue,
                width: 5,
                points: routeCoords,
                jointType: JointType.round,
              ),
            );

          _isCalculatingRoute = false;
        });
      }

      _googleMapController?.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(
              _pickupLatLng!.latitude < _dropoffLatLng!.latitude
                  ? _pickupLatLng!.latitude
                  : _dropoffLatLng!.latitude,
              _pickupLatLng!.longitude < _dropoffLatLng!.longitude
                  ? _pickupLatLng!.longitude
                  : _dropoffLatLng!.longitude,
            ),
            northeast: LatLng(
              _pickupLatLng!.latitude > _dropoffLatLng!.latitude
                  ? _pickupLatLng!.latitude
                  : _dropoffLatLng!.latitude,
              _pickupLatLng!.longitude > _dropoffLatLng!.longitude
                  ? _pickupLatLng!.longitude
                  : _dropoffLatLng!.longitude,
            ),
          ),
          70.0,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _isCalculatingRoute = false);
    }
  }

  Future<void> _pesanSahabatSend() async {
    if (_jemputController.text.trim().isEmpty ||
        _antarController.text.trim().isEmpty ||
        _namaPenerimaController.text.trim().isEmpty ||
        _hpPenerimaController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Alamat jemput, tujuan, nama, dan nomor WA penerima wajib diisi!',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      User? user = FirebaseAuth.instance.currentUser;
      String uid = user?.uid ?? 'cust_unknown';

      int hargaNormal = _hargaEstimasi;
      int diskon = _discountAmount;
      int bayarCustomer = _finalOngkirToPay;

      String namaPengirim = 'Pelanggan';
      var custDoc = await FirebaseFirestore.instance
          .collection('customers')
          .doc(uid)
          .get();
      if (custDoc.exists) {
        namaPengirim =
            (custDoc.data()?['nama'] ?? custDoc.data()?['name'] ?? 'Pelanggan')
                .toString();

        if (_paymentMethod == 'SahabatPay') {
          int saldoSekarang = (custDoc.data()?['saldo'] as num?)?.toInt() ?? 0;
          if (saldoSekarang < bayarCustomer) {
            if (mounted) {
              setState(() => _isLoading = false);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Saldo SahabatPay belum cukup! Silakan Top-Up atau pilih metode Tunai.',
                  ),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }

          await FirebaseFirestore.instance
              .collection('customers')
              .doc(uid)
              .update({
            'saldo': FieldValue.increment(-bayarCustomer),
          });
        }
      }

      String orderId = 'SND-${DateTime.now().millisecondsSinceEpoch}';

      await FirebaseFirestore.instance.collection('orders').doc(orderId).set({
        'id_order': orderId,
        'id_customer': uid,
        'customer_id': uid,
        'nama_customer': namaPengirim,
        'tipe_layanan': 'send',
        'layanan': 'Sahabat Send',
        'status': 'mencari_driver',
        'harga': hargaNormal,
        'harga_dibayar_customer': bayarCustomer,
        'kode_voucher':
            diskon > 0 ? (_appliedVoucher?['kode'] ?? '').toString() : '',
        'diskon_voucher': diskon,
        'metode_pembayaran': _paymentMethod,
        'jarak_tempuh': _distanceKmText.isNotEmpty ? _distanceKmText : '-',
        'timestamp': FieldValue.serverTimestamp(),
        'waktu_pesan': FieldValue.serverTimestamp(),
        'nama_pengirim': namaPengirim,
        'lokasi_jemput': _jemputController.text.trim(),
        'patokan_jemput': _patokanJemputController.text.trim(),
        'titik_jemput_lat': _pickupLatLng?.latitude,
        'titik_jemput_lng': _pickupLatLng?.longitude,
        'nama_penerima': _namaPenerimaController.text.trim(),
        'hp_penerima': _hpPenerimaController.text.trim(),
        'lokasi_antar': _antarController.text.trim(),
        'lokasi_tujuan': _antarController.text.trim(),
        'patokan_tujuan': _patokanAntarController.text.trim(),
        'titik_tujuan_lat': _dropoffLatLng?.latitude,
        'titik_tujuan_lng': _dropoffLatLng?.longitude,
        'kategori_barang': _kategoriTerpilih,
        'estimasi_berat': _beratTerpilih,
        'instruksi_khusus': _instruksiController.text.trim(),
        'foto_pickup': '',
        'foto_dropoff': '',
        'penerima_aktual': '',
      });

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const FindingDriverView()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal buat pesanan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatRupiah(int number) {
    String str = number.toString();
    String res = '';
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      res = str[i] + res;
      count++;
      if (count % 3 == 0 && i > 0) res = '.$res';
    }
    return 'Rp $res';
  }

  @override
  Widget build(BuildContext context) {
    if (_isFormConfirmationMode) {
      return _buildOrderConfirmationStage();
    }
    return _buildExpressLandingStage();
  }

  Widget _buildExpressLandingStage() {
    return Scaffold(
      backgroundColor: _inputBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: _darkText, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Sahabat Send • Kurir Instan',
          style: TextStyle(
            color: _darkText,
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                onTap: _showSafetyGuideSheet,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _softBlueBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_user_outlined,
                          color: _brandBlue, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'Garansi Foto',
                        style: TextStyle(
                          color: _brandBlue,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderLight),
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: _softBlueBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _softBlueBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'KURIR INSTAN DALAM KOTA',
                                  style: TextStyle(
                                    color: _brandBlue,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Kirim paket & dokumen\ntanpa ribet keluar rumah',
                                style: TextStyle(
                                  color: _darkText,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Dijemput mitra terdekat • Mulai ${_formatRupiah(12000)}',
                                style: TextStyle(
                                  color: _greyText,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _softBlueBorder),
                          ),
                          child: Icon(
                            Icons.inventory_2_rounded,
                            color: _brandBlue,
                            size: 38,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _isInitialLoading
                      ? _buildRouteCardShimmer()
                      : Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _borderLight),
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 16, 12, 14),
                                child: Row(
                                  children: [
                                    Column(
                                      children: [
                                        Icon(Icons.radio_button_checked_rounded,
                                            color: _brandBlue, size: 18),
                                        Container(
                                          width: 2,
                                          height: 36,
                                          margin: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          color: _borderLight,
                                        ),
                                        const Icon(Icons.location_on_rounded,
                                            color: Color(0xFFE11D48), size: 18),
                                      ],
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          InkWell(
                                            onTap: () => _openLocationPicker(
                                              isPickup: true,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Titik Jemput Paket (Pengirim)',
                                                  style: TextStyle(
                                                    color: _greyText,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  _jemputController.text.isEmpty
                                                      ? 'Pilih lokasi pengambilan...'
                                                      : _jemputController.text,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: _darkText,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                            child: Divider(
                                              height: 1,
                                              color: _borderLight,
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => _openLocationPicker(
                                              isPickup: false,
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        'Tujuan Pengiriman (Penerima)',
                                                        style: TextStyle(
                                                          color: _greyText,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        _antarController
                                                                .text.isEmpty
                                                            ? 'Mau kirim paket ke mana?'
                                                            : _antarController
                                                                .text,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: _antarController
                                                                  .text.isEmpty
                                                              ? const Color(
                                                                  0xFF94A3B8)
                                                              : _darkText,
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const Icon(
                                                  Icons.search_rounded,
                                                  color: Color(0xFF94A3B8),
                                                  size: 20,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: _swapLocations,
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        padding: const EdgeInsets.all(9),
                                        decoration: BoxDecoration(
                                          color: _inputBg,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border:
                                              Border.all(color: _borderLight),
                                        ),
                                        child: Icon(
                                          Icons.swap_vert_rounded,
                                          color: _brandBlue,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              InkWell(
                                onTap: () => setState(
                                    () => _isFormConfirmationMode = true),
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(19),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _softBlueBg,
                                    borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(19),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.assignment_outlined,
                                          color: _brandBlue, size: 17),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Isi detail penerima & spesifikasi paket',
                                          style: TextStyle(
                                            color: _brandBlue,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      Icon(Icons.chevron_right_rounded,
                                          color: _brandBlue, size: 18),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _isInitialLoading
                  ? _buildQuickGridShimmer()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tujuan Kirim Cepat',
                          style: TextStyle(
                            color: _darkText,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _buildQuickSendCard(
                                _quickDestinations[0] as Map,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildQuickSendCard(
                                _quickDestinations[1] as Map,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickSendCard(Map item) {
    return InkWell(
      onTap: () {
        setState(() {
          _antarController.text = item['title'].toString();
          _dropoffLatLng =
              (item['latLng'] as LatLng?) ?? const LatLng(-6.4728, 108.3056);
          _isFormConfirmationMode = true;
        });
        _calculateRouteAndTariff();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderLight),
        ),
        child: Row(
          children: [
            Icon(Icons.location_on_outlined, color: _brandBlue, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item['title'].toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _darkText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSafetyGuideSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_user_rounded,
                      color: _brandBlue, size: 24),
                  const SizedBox(width: 10),
                  Text(
                    'Standar Keamanan Sahabat Send',
                    style: TextStyle(
                      color: _darkText,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                '1. Mitra wajib memotret paket saat pengambilan (POP) dan saat diserahkan ke penerima (POD).\n'
                '2. Pastikan barang pecah belah atau makanan dikemas rapat.\n'
                '3. Dilarang mengirimkan barang berbahaya atau terlarang.',
                style: TextStyle(
                  color: Color(0xFF475569),
                  fontSize: 13,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandBlue,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Mengerti',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOrderConfirmationStage() {
    final screenHeight = MediaQuery.of(context).size.height;
    final int discount = _discountAmount;
    final String kodeVoucher = (_appliedVoucher?['kode'] ?? '').toString();

    return Scaffold(
      backgroundColor: _inputBg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircleAvatar(
            backgroundColor: Colors.white,
            child: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.black87,
                size: 18,
              ),
              onPressed: () => setState(() => _isFormConfirmationMode = false),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _borderLight)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Baris Voucher Promo Sahabat Send
              InkWell(
                onTap: _pilihVoucherSend,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: discount > 0 ? const Color(0xFFECFDF5) : _inputBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: discount > 0
                          ? const Color(0xFFA7F3D0)
                          : _borderLight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.local_offer_rounded,
                        size: 16,
                        color: discount > 0 ? _emeraldGreen : _brandBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          discount > 0
                              ? 'Voucher $kodeVoucher Aktif • Hemat ${_formatRupiah(discount)}'
                              : 'Pakai Voucher / Kode Promo Sahabat Send',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: discount > 0
                                ? const Color(0xFF065F46)
                                : _darkText,
                          ),
                        ),
                      ),
                      if (discount > 0)
                        InkWell(
                          onTap: () => setState(() => _appliedVoucher = null),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: Color(0xFF065F46),
                          ),
                        )
                      else
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: _brandBlue,
                        ),
                    ],
                  ),
                ),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: _paymentMethod == 'Tunai'
                              ? const Color(0xFFECFDF5)
                              : _softBlueBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          _paymentMethod == 'Tunai'
                              ? Icons.payments_outlined
                              : Icons.account_balance_wallet_rounded,
                          color: _paymentMethod == 'Tunai'
                              ? _emeraldGreen
                              : _brandBlue,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _paymentMethod,
                            style: TextStyle(
                              color: _darkText,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          if (_paymentMethod == 'SahabatPay')
                            Text(
                              'Saldo: ${_formatRupiah(_currentSaldo)}',
                              style:
                                  TextStyle(color: _greyText, fontSize: 11.5),
                            ),
                        ],
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _showPaymentMethodSheet,
                    child: Text(
                      'Ubah Pembayaran',
                      style: TextStyle(
                        color: _brandBlue,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _distanceKmText.isNotEmpty
                              ? 'Total Ongkir ($_distanceKmText)'
                              : 'Estimasi Ongkir',
                          style: TextStyle(
                            color: _greyText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        _isCalculatingRoute
                            ? Shimmer.fromColors(
                                baseColor: Colors.grey.shade300,
                                highlightColor: Colors.grey.shade100,
                                child: Container(
                                  height: 24,
                                  width: 110,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              )
                            : Row(
                                children: [
                                  if (discount > 0) ...[
                                    Text(
                                      _formatRupiah(_hargaEstimasi),
                                      style: const TextStyle(
                                        color: Color(0xFF94A3B8),
                                        fontSize: 12,
                                        decoration: TextDecoration.lineThrough,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(
                                      _formatRupiah(_finalOngkirToPay),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: _darkText,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandBlue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: (_isLoading || _isCalculatingRoute)
                            ? null
                            : _pesanSahabatSend,
                        child: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'Pesan Sahabat Send',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: screenHeight * 0.34,
            child: GoogleMap(
              mapType: MapType.normal,
              initialCameraPosition: CameraPosition(
                target: _pickupLatLng ?? _initialCameraPosition.target,
                zoom: 15.0,
              ),
              markers: _markers,
              polylines: _polylines,
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              onMapCreated: (GoogleMapController controller) {
                _googleMapController = controller;
              },
            ),
          ),
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  SizedBox(height: screenHeight * 0.21),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(26)),
                      border: Border(top: BorderSide(color: _borderLight)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFCBD5E1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '1. Titik Jemput & Tujuan',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: _darkText,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _swapLocations,
                              icon: Icon(Icons.swap_vert_rounded,
                                  size: 17, color: _brandBlue),
                              label: Text(
                                'Tukar Rute',
                                style: TextStyle(
                                  color: _brandBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        _buildRouteFormBox(),
                        const SizedBox(height: 18),
                        Text(
                          '2. Informasi Penerima Paket',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: _darkText,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildTextField(
                          controller: _namaPenerimaController,
                          hintText: 'Nama Lengkap Penerima',
                          icon: Icons.person_outline_rounded,
                        ),
                        const SizedBox(height: 10),
                        _buildTextField(
                          controller: _hpPenerimaController,
                          hintText: 'Nomor WhatsApp Penerima (08...)',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          '3. Spesifikasi Barang Kiriman',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: _darkText,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Jenis Barang',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _greyText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _kategoriList
                              .map(
                                (kat) => _buildChip(
                                  label: kat,
                                  isSelected: _kategoriTerpilih == kat,
                                  onTap: () =>
                                      setState(() => _kategoriTerpilih = kat),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Ukuran & Bobot Paket',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _greyText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _beratList
                              .map(
                                (berat) => _buildChip(
                                  label: berat,
                                  isSelected: _beratTerpilih == berat,
                                  onTap: () {
                                    setState(() => _beratTerpilih = berat);
                                    _calculateRouteAndTariff();
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 14),
                        _buildTextField(
                          controller: _instruksiController,
                          hintText:
                              'Catatan kurir (Cth: Titip di satpam komplek)',
                          icon: Icons.edit_note_rounded,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _quickInstructions.map((note) {
                            return InkWell(
                              onTap: () => setState(
                                  () => _instruksiController.text = note),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: _softBlueBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '+ $note',
                                  style: TextStyle(
                                    color: _brandBlue,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.verified_user_rounded,
                                  color: _emeraldGreen, size: 20),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Dilindungi Bukti Foto Otomatis (POP & POD): Mitra memotret paket saat dijemput dan saat diterima.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF065F46),
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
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

  Widget _buildRouteFormBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _inputBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderLight),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Icon(Icons.my_location_rounded,
                    color: _brandBlue, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Lokasi Pengambilan Paket',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _greyText,
                          ),
                        ),
                        InkWell(
                          onTap: () => _openLocationPicker(isPickup: true),
                          child: Text(
                            'Pilih di Peta',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _brandBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    TextField(
                      controller: _jemputController,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _darkText,
                        fontSize: 14,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Ketik atau pilih alamat jemput...',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 4),
                      ),
                    ),
                    TextField(
                      controller: _patokanJemputController,
                      style: TextStyle(fontSize: 12, color: _darkText),
                      decoration: InputDecoration(
                        hintText: '+ Patokan jemput (Cth: Pagar hitam)',
                        hintStyle: TextStyle(
                          color: _brandBlue.withOpacity(0.75),
                          fontSize: 12,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 2),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: _borderLight),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Icon(Icons.location_on_rounded,
                    color: Color(0xFFE11D48), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Lokasi Tujuan Pengiriman',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _greyText,
                          ),
                        ),
                        InkWell(
                          onTap: () => _openLocationPicker(isPickup: false),
                          child: Text(
                            'Cari Lokasi',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _brandBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    TextField(
                      controller: _antarController,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _darkText,
                        fontSize: 14,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Cari atau ketik alamat tujuan...',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 4),
                      ),
                    ),
                    TextField(
                      controller: _patokanAntarController,
                      style: TextStyle(fontSize: 12, color: _darkText),
                      decoration: InputDecoration(
                        hintText: '+ Patokan tujuan (Cth: Blok B No. 12)',
                        hintStyle: TextStyle(
                          color: _brandBlue.withOpacity(0.75),
                          fontSize: 12,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 2),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showPaymentMethodSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pilih Metode Pembayaran Ongkir',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _darkText,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: Icon(Icons.account_balance_wallet_rounded,
                    color: _brandBlue),
                title: const Text('SahabatPay',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Saldo aktif: ${_formatRupiah(_currentSaldo)}'),
                trailing: _paymentMethod == 'SahabatPay'
                    ? Icon(Icons.check_circle_rounded, color: _brandBlue)
                    : null,
                onTap: () {
                  setState(() => _paymentMethod = 'SahabatPay');
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.payments_rounded, color: _emeraldGreen),
                title: const Text('Tunai (Bayar di Tempat)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle:
                    const Text('Bayar tunai langsung ke mitra pengemudi'),
                trailing: _paymentMethod == 'Tunai'
                    ? Icon(Icons.check_circle_rounded, color: _brandBlue)
                    : null,
                onTap: () {
                  setState(() => _paymentMethod = 'Tunai');
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRouteCardShimmer() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderLight),
      ),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade200,
        highlightColor: Colors.grey.shade50,
        child: Column(
          children: [
            Container(
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickGridShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade50,
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: TextStyle(
        color: _darkText,
        fontWeight: FontWeight.w700,
        fontSize: 13.5,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          color: _greyText,
          fontWeight: FontWeight.normal,
          fontSize: 13,
        ),
        prefixIcon: Icon(icon, color: _brandBlue, size: 20),
        filled: true,
        fillColor: _inputBg,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: _borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: _borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: _brandBlue, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? _softBlueBg : _inputBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _brandBlue : _borderLight,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? _brandBlue : _darkText,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}   