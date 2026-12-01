import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shimmer/shimmer.dart';

import 'location_picker_view.dart';
import 'finding_driver_view.dart';
import 'driver_found_view.dart';
import 'promo_voucher_view.dart';
import 'config/app_secrets.dart';

class RideView extends StatefulWidget {
  final String? initialDestName;
  final LatLng? initialDestLatLng;

  const RideView({
    super.key,
    this.initialDestName,
    this.initialDestLatLng,
  });

  @override
  State<RideView> createState() => _RideViewState();
}

class _RideViewState extends State<RideView> {
  GoogleMapController? _confirmMapController;
  GoogleMapController? _miniMapController;

  bool _isMapConfirmationMode = false;
  bool _isInitialLoading = true;
  bool _isCalculatingRoute = false;

  int _selectedRide = 0;
  String _pickupLocation = 'Mendeteksi titik jemput...';
  String _destinationLocation = 'Pilih tujuan...';
  String _paymentMethod = 'SahabatPay';
  String _customerName = 'Pelanggan';

  int _priceMotor = 0;
  int _persentaseKomisi = 10;
  String _distanceText = '';
  String _durationText = '';
  int _currentSaldo = 0;

  // State Voucher Promo (Sesuai SRS)
  Map? _appliedVoucher;

  LatLng? _pickupLatLng;
  LatLng? _destLatLng;

  final Set<Polyline> _polylines = {};
  final Set<Marker> _markers = {};

  final Color brandBlue = const Color(0xFF0085FF);
  final Color brandNavy = const Color(0xFF0F172A);
  final Color brandTeal = const Color(0xFF0D9488);

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(-6.4726, 108.3060),
    zoom: 15.0,
  );

  final List _suggestedPlaces = [
    {
      'name': 'Stasiun Jatibarang',
      'address': 'Jl. Mayor Sangun, Jatibarang, Indramayu',
      'latLng': const LatLng(-6.4728, 108.3056),
      'category': 'Transportasi Umum',
    },
    {
      'name': 'Politeknik Negeri Indramayu (POLINDRA)',
      'address': 'Jl. Lohbener Lama No.08, Legok, Lohbener, Indramayu',
      'latLng': const LatLng(-6.4087, 108.2815),
      'category': 'Area Kampus',
    },
    {
      'name': 'Pasar Baru Jatibarang',
      'address': 'Jl. Raya Jatibarang - Karangampel, Bulak, Jatibarang',
      'latLng': const LatLng(-6.4754, 108.3112),
      'category': 'Pusat Niaga',
    },
    {
      'name': 'RS Mitra Plumbon Indramayu',
      'address': 'Jl. By Pass Raya Jatibarang, Widasari, Indramayu',
      'latLng': const LatLng(-6.4589, 108.2844),
      'category': 'Layanan Kesehatan',
    },
    {
      'name': 'Alun-Alun Indramayu',
      'address': 'Jl. Mayjen Sutoyo, Margadadi, Kec. Indramayu',
      'latLng': const LatLng(-6.3262, 108.3228),
      'category': 'Pusat Kota',
    },
  ];

  List _recentPlaces = [];

  @override
  void initState() {
    super.initState();
    _initLandingData();
  }

  // Hitung potongan voucher secara otomatis
  int get _discountAmount {
    if (_appliedVoucher == null || _priceMotor <= 0) return 0;
    final bool wajibSahabatPay = _appliedVoucher!['khusus_sahabatpay'] != false;
    if (wajibSahabatPay && _paymentMethod != 'SahabatPay') return 0;

    final int minBelanja =
        (_appliedVoucher!['min_belanja'] as num?)?.toInt() ?? 0;
    if (_priceMotor < minBelanja) return 0;

    final String tipe = (_appliedVoucher!['tipe_potongan'] ?? 'nominal')
        .toString()
        .toLowerCase();
    final int nilai =
        (_appliedVoucher!['nilai_potongan'] as num?)?.toInt() ?? 0;
    final int maks =
        (_appliedVoucher!['maks_potongan'] as num?)?.toInt() ?? nilai;

    int potong = nilai;
    if (tipe == 'persen') {
      potong = ((_priceMotor * nilai) / 100).round();
      if (maks > 0 && potong > maks) potong = maks;
    }
    if (potong > _priceMotor) potong = _priceMotor;
    return potong;
  }

  int get _finalPriceToPay =>
      (_priceMotor - _discountAmount).clamp(0, _priceMotor);

  Future<void> _pilihVoucherPromo() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const PromoVoucherView(
          initialServiceFilter: 'RIDE',
          isPickerMode: true,
        ),
      ),
    );

    if (result != null && result is Map && mounted) {
      final int minBelanja = (result['min_belanja'] as num?)?.toInt() ?? 0;
      final bool khususSpay = result['khusus_sahabatpay'] != false;

      if (_priceMotor > 0 && _priceMotor < minBelanja) {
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

  Future<void> _initLandingData() async {
    setState(() => _isInitialLoading = true);

    await Future.wait([
      _fetchCustomerDataAndHistory(),
      _getUserCurrentLocation(),
    ]);

    if (!mounted) return;

    // Jika dibuka dari SearchView dengan tujuan yang sudah dipilih, langsung gambar rute & buka Konfirmasi Order!
    if (widget.initialDestName != null && widget.initialDestLatLng != null) {
      setState(() {
        _pickupLatLng ??= _initialPosition.target;
        _destinationLocation = widget.initialDestName!;
        _destLatLng = widget.initialDestLatLng!;
        _isInitialLoading = false;
        _isMapConfirmationMode = true;
      });
      _drawRouteOnMap();
    } else {
      setState(() => _isInitialLoading = false);
    }
  }

  Future<void> _fetchCustomerDataAndHistory() async {
    String userId = FirebaseAuth.instance.currentUser?.uid ?? 'cust_123';
    try {
      var doc = await FirebaseFirestore.instance
          .collection('customers')
          .doc(userId)
          .get();
      if (doc.exists && mounted) {
        setState(() {
          _currentSaldo = (doc.data()?['saldo'] as num?)?.toInt() ?? 0;
          _customerName = (doc.data()?['nama'] ?? 'Pelanggan').toString();
        });
      }

      var ordersSnap = await FirebaseFirestore.instance
          .collection('orders')
          .where('id_customer', isEqualTo: userId)
          .limit(5)
          .get();

      final List loadedRecents = [];
      final Set<String> seenNames = {};

      for (var d in ordersSnap.docs) {
        final data = d.data();
        final String destName = (data['lokasi_tujuan'] ?? '').toString();
        final double? lat = (data['titik_tujuan_lat'] as num?)?.toDouble();
        final double? lng = (data['titik_tujuan_lng'] as num?)?.toDouble();

        if (destName.isNotEmpty &&
            lat != null &&
            lng != null &&
            !seenNames.contains(destName)) {
          seenNames.add(destName);
          loadedRecents.add({
            'name': destName,
            'address': 'Riwayat perjalanan Anda sebelumnya',
            'latLng': LatLng(lat, lng),
            'category': 'Riwayat Terakhir',
          });
        }
      }

      if (mounted) {
        setState(() => _recentPlaces = loadedRecents);
      }
    } catch (e) {
      debugPrint("Gagal tarik data customer: $e");
    }
  }

  Future<void> _getUserCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          setState(() {
            _pickupLatLng = _initialPosition.target;
            _pickupLocation = 'Jatibarang, Indramayu';
          });
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            setState(() {
              _pickupLatLng = _initialPosition.target;
              _pickupLocation = 'Jatibarang, Indramayu';
            });
          }
          return;
        }
      }

      Position position = await Geolocator.getCurrentPosition();
      LatLng currentLatLng = LatLng(position.latitude, position.longitude);

      String readableAddress = 'Titik GPS Anda Saat Ini';
      try {
        List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty) {
          Placemark p = placemarks.first;
          String street = p.street ?? '';
          String subLocality = p.subLocality ?? p.locality ?? '';
          if (street.isNotEmpty) {
            readableAddress =
                subLocality.isNotEmpty ? '$street, $subLocality' : street;
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _pickupLatLng = currentLatLng;
          _pickupLocation = readableAddress;
        });
      }

      _miniMapController?.animateCamera(
        CameraUpdate.newLatLngZoom(currentLatLng, 15.5),
      );
      _confirmMapController?.animateCamera(
        CameraUpdate.newLatLngZoom(currentLatLng, 16.0),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _pickupLatLng ??= _initialPosition.target;
          _pickupLocation = 'Lokasi GPS Saat Ini';
        });
      }
    }
  }

  // Pilih Titik Jemput atau Tujuan Langsung dari Peta
  Future<void> _pickLocationDirectlyFromMap({required bool isPickup}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerView(
          title: isPickup ? 'Titik Penjemputan' : 'Tujuan Perjalanan',
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        if (isPickup) {
          _pickupLocation = result['name'];
          _pickupLatLng = result['latLng'];
        } else {
          _pickupLatLng ??= _initialPosition.target;
          _destinationLocation = result['name'];
          _destLatLng = result['latLng'];
        }

        // Jika titik jemput & tujuan sudah sama-sama terisi, langsung tampilkan Konfirmasi Order!
        if (_pickupLatLng != null &&
            _destLatLng != null &&
            _destinationLocation != 'Pilih tujuan...') {
          _isMapConfirmationMode = true;
        }
      });

      if (_pickupLatLng != null &&
          _destLatLng != null &&
          _destinationLocation != 'Pilih tujuan...') {
        _drawRouteOnMap();
      } else if (isPickup) {
        // Jika tujuan belum dipilih, buka halaman pemilihan tujuan dengan titik jemput yang baru dipilih
        _openDualInputSearchPage();
      }
    }
  }

  Future<void> _openDualInputSearchPage({String? initialKeyword}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _RoutePlannerSearchPage(
          initialPickupName: _pickupLocation,
          initialPickupLatLng: _pickupLatLng ?? _initialPosition.target,
          initialDestName: _destinationLocation == 'Pilih tujuan...'
              ? ''
              : _destinationLocation,
          initialDestLatLng: _destLatLng,
          suggestedPlaces: _suggestedPlaces,
          recentPlaces: _recentPlaces,
          brandBlue: brandBlue,
          brandNavy: brandNavy,
          initialKeyword: initialKeyword,
        ),
      ),
    );

    if (result != null && result is Map && mounted) {
      setState(() {
        _pickupLocation = result['pickupName'];
        _pickupLatLng = result['pickupLatLng'];
        _destinationLocation = result['destName'];
        _destLatLng = result['destLatLng'];
        _isMapConfirmationMode = true;
      });
      _drawRouteOnMap();
    }
  }

  void _selectQuickDestination(Map place) {
    setState(() {
      _pickupLatLng ??= _initialPosition.target;
      if (_pickupLocation.isEmpty ||
          _pickupLocation == 'Mendeteksi titik jemput...') {
        _pickupLocation = 'Lokasi GPS Saat Ini';
      }
      _destinationLocation = place['name'].toString();
      _destLatLng = place['latLng'] as LatLng;
      _isMapConfirmationMode = true;
    });
    _drawRouteOnMap();
  }

  void _drawRouteOnMap() async {
    if (_pickupLatLng != null && _destLatLng != null) {
      setState(() => _isCalculatingRoute = true);

      const String googleApiKey = AppSecrets.googleMapsApiKey;
      PolylinePoints polylinePoints = PolylinePoints(apiKey: googleApiKey);

      try {
        PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
          request: PolylineRequest(
            origin:
                PointLatLng(_pickupLatLng!.latitude, _pickupLatLng!.longitude),
            destination:
                PointLatLng(_destLatLng!.latitude, _destLatLng!.longitude),
            mode: TravelMode.driving,
          ),
        );

        List<LatLng> polylineCoordinates = [];
        double totalDistanceMeters = 0.0;

        if (result.points.isNotEmpty) {
          for (int i = 0; i < result.points.length; i++) {
            polylineCoordinates.add(
              LatLng(result.points[i].latitude, result.points[i].longitude),
            );

            if (i < result.points.length - 1) {
              totalDistanceMeters += Geolocator.distanceBetween(
                result.points[i].latitude,
                result.points[i].longitude,
                result.points[i + 1].latitude,
                result.points[i + 1].longitude,
              );
            }
          }
        } else {
          totalDistanceMeters = Geolocator.distanceBetween(
            _pickupLatLng!.latitude,
            _pickupLatLng!.longitude,
            _destLatLng!.latitude,
            _destLatLng!.longitude,
          );
          polylineCoordinates = [_pickupLatLng!, _destLatLng!];
        }

        double totalKm = totalDistanceMeters / 1000;
        if (totalKm < 0.2) totalKm = 1.0;

        int tarifMinimal = 10000;
        int batasJarakMinimal = 3;
        int tarifPerKmSelanjutnya = 2000;
        int komisiPct = 10;
        int jarakMaksimal = 25;

        try {
          var doc = await FirebaseFirestore.instance
              .collection('system_settings')
              .doc('rates')
              .get();
          if (doc.exists && doc.data() != null) {
            var data = doc.data()!;
            tarifMinimal = (data['tarif_minimal'] as num?)?.toInt() ?? 10000;
            batasJarakMinimal =
                (data['jarak_minimal_km'] as num?)?.toInt() ?? 3;
            tarifPerKmSelanjutnya =
                (data['tarif_per_km_selanjutnya'] as num?)?.toInt() ?? 2000;
            komisiPct = (data['persentase_komisi'] as num?)?.toInt() ?? 10;
            jarakMaksimal =
                (data['jarak_maksimal_km'] as num?)?.toInt() ?? 25;
          }
        } catch (_) {}

        if (totalKm > jarakMaksimal) {
          if (mounted) {
            setState(() => _isCalculatingRoute = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Jarak melewati batas layanan ($jarakMaksimal KM). Silakan pilih tujuan lebih dekat.',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        int priceMotor = tarifMinimal;
        if (totalKm > batasJarakMinimal) {
          int extraKm = (totalKm - batasJarakMinimal).ceil();
          priceMotor = tarifMinimal + (extraKm * tarifPerKmSelanjutnya);
        }

        int durationMins = (totalKm * 2.0).round();
        if (durationMins < 2) durationMins = 2;

        if (mounted) {
          setState(() {
            _priceMotor = priceMotor;
            _persentaseKomisi = komisiPct;
            _distanceText = '${totalKm.toStringAsFixed(1)} km';
            _durationText = '$durationMins mnt';

            _markers
              ..clear()
              ..add(
                Marker(
                  markerId: const MarkerId('pickup'),
                  position: _pickupLatLng!,
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure,
                  ),
                ),
              )
              ..add(
                Marker(
                  markerId: const MarkerId('dest'),
                  position: _destLatLng!,
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueRed,
                  ),
                ),
              );

            _polylines
              ..clear()
              ..add(
                Polyline(
                  polylineId: const PolylineId('route_1'),
                  color: brandBlue,
                  width: 5,
                  points: polylineCoordinates,
                  jointType: JointType.round,
                ),
              );
            _isCalculatingRoute = false;
          });
        }

        _confirmMapController?.animateCamera(
          CameraUpdate.newLatLngBounds(
            LatLngBounds(
              southwest: LatLng(
                _pickupLatLng!.latitude < _destLatLng!.latitude
                    ? _pickupLatLng!.latitude
                    : _destLatLng!.latitude,
                _pickupLatLng!.longitude < _destLatLng!.longitude
                    ? _pickupLatLng!.longitude
                    : _destLatLng!.longitude,
              ),
              northeast: LatLng(
                _pickupLatLng!.latitude > _destLatLng!.latitude
                    ? _pickupLatLng!.latitude
                    : _destLatLng!.latitude,
                _pickupLatLng!.longitude > _destLatLng!.longitude
                    ? _pickupLatLng!.longitude
                    : _destLatLng!.longitude,
              ),
            ),
            90.0,
          ),
        );
      } catch (e) {
        if (mounted) setState(() => _isCalculatingRoute = false);
      }
    }
  }

  void _showPaymentBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pilih Metode Pembayaran',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: brandNavy,
                ),
              ),
              const SizedBox(height: 18),
              ListTile(
                leading: Icon(Icons.account_balance_wallet, color: brandBlue),
                title: const Text(
                  'SahabatPay',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('Saldo aktif: ${_formatRupiah(_currentSaldo)}'),
                trailing: _paymentMethod == 'SahabatPay'
                    ? Icon(Icons.check_circle, color: brandBlue)
                    : null,
                onTap: () {
                  setState(() => _paymentMethod = 'SahabatPay');
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.payments_rounded, color: Colors.green),
                title: const Text(
                  'Tunai (Bayar ke Driver)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Siapkan uang pas sesuai total tarif perjalanan',
                ),
                trailing: _paymentMethod == 'Tunai'
                    ? Icon(Icons.check_circle, color: brandBlue)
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

  Future<void> _kirimPesananKeDriver() async {
    String userId = FirebaseAuth.instance.currentUser?.uid ?? 'cust_123';
    int hargaNormal = _priceMotor;
    int diskon = _discountAmount;
    int bayarCustomer = _finalPriceToPay;
    String namaCustomerAsli = 'Pelanggan';

    try {
      var userDoc = await FirebaseFirestore.instance
          .collection('customers')
          .doc(userId)
          .get();
      if (userDoc.exists) {
        namaCustomerAsli = (userDoc.data()?['nama'] ?? 'Pelanggan').toString();

        if (_paymentMethod == 'SahabatPay') {
          int saldoSekarang = (userDoc.data()?['saldo'] as num?)?.toInt() ?? 0;

          if (saldoSekarang < bayarCustomer) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Saldo SahabatPay tidak mencukupi! Silakan Top-Up atau ubah ke Tunai.',
                ),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          await FirebaseFirestore.instance
              .collection('customers')
              .doc(userId)
              .update({
            'saldo': FieldValue.increment(-bayarCustomer),
          });

          setState(() {
            _currentSaldo -= bayarCustomer;
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengecek data akun: $e')),
      );
      return;
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const FindingDriverView()),
    );

    // Hak Driver tetap dihitung 90% dari hargaNormal (Subsidi Promo oleh Platform)
    final int komisiPerusahaan =
        ((hargaNormal * _persentaseKomisi) / 100).round();
    final int pendapatanBersihDriver = hargaNormal - komisiPerusahaan;
    final int tagihanTunai =
        _paymentMethod.toLowerCase() == 'tunai' ? bayarCustomer : 0;

    try {
      DocumentReference orderRef =
          await FirebaseFirestore.instance.collection('orders').add({
        'id_customer': userId,
        'customer_id': userId,
        'nama_customer': namaCustomerAsli,
        'lokasi_jemput': _pickupLocation,
        'lokasi_tujuan': _destinationLocation,
        'titik_jemput_lat': _pickupLatLng?.latitude,
        'titik_jemput_lng': _pickupLatLng?.longitude,
        'titik_tujuan_lat': _destLatLng?.latitude,
        'titik_tujuan_lng': _destLatLng?.longitude,
        'harga': hargaNormal,
        'harga_dibayar_customer': bayarCustomer,
        'kode_voucher':
            diskon > 0 ? (_appliedVoucher?['kode'] ?? '').toString() : '',
        'diskon_voucher': diskon,
        'komisi_perusahaan': komisiPerusahaan,
        'pendapatan_driver': pendapatanBersihDriver,
        'persentase_komisi': _persentaseKomisi,
        'tagihan_tunai': tagihanTunai,
        'metode_pembayaran': _paymentMethod,
        'status': 'mencari_driver',
        'tipe_layanan': 'ride',
        'layanan': 'Sahabat Ride',
        'jarak_tempuh': _distanceText,
        'timestamp': FieldValue.serverTimestamp(),
        'waktu_pesan': FieldValue.serverTimestamp(),
      });

      orderRef.snapshots().listen((snapshot) {
        if (snapshot.exists) {
          var data = snapshot.data() as Map<String, dynamic>;
          String status = (data['status'] ?? '').toString().toLowerCase();

          if (status == 'diterima' ||
              status == 'di_jemput' ||
              status == 'menuju_jemput' ||
              status == 'perjalanan') {
            if (!mounted) return;
            Navigator.pop(context);

            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => DriverFoundView(
                  dataOrder: data,
                  orderId: snapshot.id,
                ),
              ),
            );
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal membuat pesanan: $e',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _calculateDistanceFromUser(LatLng target) {
    if (_pickupLatLng == null) return '';
    double meters = Geolocator.distanceBetween(
      _pickupLatLng!.latitude,
      _pickupLatLng!.longitude,
      target.latitude,
      target.longitude,
    );
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatRupiah(int price) {
    String priceStr = price.toString();
    String result = '';
    int count = 0;
    for (int i = priceStr.length - 1; i >= 0; i--) {
      result = priceStr[i] + result;
      count++;
      if (count % 3 == 0 && i > 0) result = '.$result';
    }
    return 'Rp $result';
  }

  @override
  Widget build(BuildContext context) {
    if (_isMapConfirmationMode) {
      return _buildMapConfirmationView();
    }
    return _buildSahabatRideHubView();
  }

  Widget _buildSahabatRideHubView() {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 12,
                    left: 20,
                    right: 20,
                    bottom: 28,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [brandNavy, const Color(0xFF1E3A8A), brandBlue],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(30),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          InkWell(
                            onTap: () => Navigator.pop(context),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () =>
                                _pickLocationDirectlyFromMap(isPickup: false),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Cari Lewat Peta',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'SAHABAT RIDE • OJEK INSTAN',
                                    style: TextStyle(
                                      color: Color(0xFF7DD3FC),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Halo $_customerName, mau berangkat ke mana?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Tarif transparan Rp10.000 untuk 3 KM pertama.',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Image.asset(
                              'assets/rideicon.png',
                              width: 52,
                              height: 52,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.two_wheeler_rounded,
                                color: Colors.white,
                                size: 46,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      _isInitialLoading
                          ? _buildLandingCardShimmer()
                          : Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(22),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.12),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    onTap: () => _pickLocationDirectlyFromMap(
                                      isPickup: true,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: brandBlue.withOpacity(0.12),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.my_location_rounded,
                                            color: brandBlue,
                                            size: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'TITIK PENJEMPUTAN SAAT INI',
                                                style: TextStyle(
                                                  color: Color(0xFF64748B),
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 0.4,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _pickupLocation,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: brandNavy,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          'Pilih di Peta',
                                          style: TextStyle(
                                            color: brandBlue,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: SizedBox(
                                      height: 105,
                                      width: double.infinity,
                                      child: Stack(
                                        children: [
                                          GoogleMap(
                                            initialCameraPosition:
                                                CameraPosition(
                                              target: _pickupLatLng ??
                                                  _initialPosition.target,
                                              zoom: 15.5,
                                            ),
                                            zoomControlsEnabled: false,
                                            myLocationEnabled: true,
                                            myLocationButtonEnabled: false,
                                            scrollGesturesEnabled: false,
                                            zoomGesturesEnabled: false,
                                            onMapCreated: (controller) {
                                              _miniMapController = controller;
                                            },
                                          ),
                                          Positioned.fill(
                                            child: Material(
                                              color: Colors.transparent,
                                              child: InkWell(
                                                onTap: () =>
                                                    _openDualInputSearchPage(),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Material(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(16),
                                    child: InkWell(
                                      onTap: () => _openDualInputSearchPage(),
                                      borderRadius: BorderRadius.circular(16),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 15,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: brandBlue.withOpacity(0.35),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: brandBlue,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: const Icon(
                                                Icons.search_rounded,
                                                color: Colors.white,
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                'Ketik atau pilih tujuan perjalanan...',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: brandNavy,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            Icon(
                                              Icons.arrow_forward_ios_rounded,
                                              color: brandBlue,
                                              size: 15,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _isInitialLoading
                  ? _buildSavedAddressShimmer()
                  : Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                color: brandBlue,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Pintasan Kategori Tujuan',
                                style: TextStyle(
                                  color: brandNavy,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildQuickCategoryChip(
                                  icon: Icons.school_outlined,
                                  label: 'Area Kampus',
                                  onTap: () => _openDualInputSearchPage(
                                    initialKeyword: 'Politeknik Indramayu',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _buildQuickCategoryChip(
                                  icon: Icons.train_outlined,
                                  label: 'Stasiun Kereta',
                                  onTap: () => _openDualInputSearchPage(
                                    initialKeyword: 'Stasiun Jatibarang',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _buildQuickCategoryChip(
                                  icon: Icons.storefront_outlined,
                                  label: 'Pasar & UMKM',
                                  onTap: () => _openDualInputSearchPage(
                                    initialKeyword: 'Pasar Jatibarang',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _buildQuickCategoryChip(
                                  icon: Icons.local_hospital_outlined,
                                  label: 'Rumah Sakit',
                                  onTap: () => _openDualInputSearchPage(
                                    initialKeyword: 'RS Mitra Plumbon',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Destinasi Populer Sekitar Anda',
                    style: TextStyle(
                      color: brandNavy,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Indramayu',
                    style: TextStyle(
                      color: brandBlue,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 10)),
          if (_isInitialLoading)
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildPlaceListShimmer(),
                childCount: 4,
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final List combinedList = [
                    ..._recentPlaces,
                    ..._suggestedPlaces,
                  ];
                  final Map place = combinedList[index] as Map;
                  final String distInfo = _calculateDistanceFromUser(
                    place['latLng'] as LatLng,
                  );

                  return Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: brandBlue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          place['category'] == 'Riwayat Terakhir'
                              ? Icons.history_rounded
                              : Icons.place_rounded,
                          color: brandBlue,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        place['name'].toString(),
                        style: TextStyle(
                          color: brandNavy,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          distInfo.isNotEmpty
                              ? '$distInfo • ${place['address']}'
                              : place['address'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Pilih',
                          style: TextStyle(
                            color: brandNavy,
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      onTap: () => _selectQuickDestination(place),
                    ),
                  );
                },
                childCount:
                    (_recentPlaces.length + _suggestedPlaces.length).clamp(0, 6),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  Widget _buildQuickCategoryChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: brandBlue),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: brandNavy,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLandingCardShimmer() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade200,
        highlightColor: Colors.grey.shade50,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 105,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedAddressShimmer() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade200,
        highlightColor: Colors.grey.shade50,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 14, width: 150, color: Colors.white),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  height: 36,
                  width: 110,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 36,
                  width: 110,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceListShimmer() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade200,
        highlightColor: Colors.grey.shade50,
        child: Row(
          children: [
            const CircleAvatar(radius: 20, backgroundColor: Colors.white),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(height: 14, width: 150, color: Colors.white),
                  const SizedBox(height: 8),
                  Container(height: 12, width: 220, color: Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteCalculationShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade50,
      child: Column(
        children: [
          Container(
            height: 78,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // TAHAP 3: PETA RUTE POLYLINE & KONFIRMASI PESANAN SAHABAT RIDE
  // =========================================================================
  Widget _buildMapConfirmationView() {
    bool isLocationReady = _pickupLatLng != null &&
        _destLatLng != null &&
        _destinationLocation != 'Pilih tujuan...';

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _pickupLatLng ?? _initialPosition.target,
              zoom: 15.0,
            ),
            zoomControlsEnabled: false,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            polylines: _polylines,
            markers: _markers,
            onMapCreated: (GoogleMapController controller) {
              _confirmMapController = controller;
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: CircleAvatar(
                backgroundColor: Colors.white,
                radius: 22,
                child: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Colors.black87,
                    size: 18,
                  ),
                  onPressed: () {
                    setState(() => _isMapConfirmationMode = false);
                  },
                ),
              ),
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.54,
            minChildSize: 0.30,
            maxChildSize: 0.88,
            builder: (BuildContext context, ScrollController scrollController) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 15,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 16, top: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      _buildLocationInputs(),
                      if (_isCalculatingRoute) ...[
                        const SizedBox(height: 20),
                        _buildRouteCalculationShimmer(),
                      ] else if (isLocationReady) ...[
                        const SizedBox(height: 16),
                        _buildRideOptions(),
                        const SizedBox(height: 12),
                        _buildVoucherPromoRow(),
                        const SizedBox(height: 12),
                        _buildTariffInfoBanner(),
                        const SizedBox(height: 14),
                        _buildPaymentRow(),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: brandBlue,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 0,
                            ),
                            onPressed: _kirimPesananKeDriver,
                            child: Text(
                              'Konfirmasi Sahabat Ride • ${_formatRupiah(_finalPriceToPay)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ] else ...[
                        const SizedBox(height: 30),
                        const Text(
                          'Silakan tentukan titik jemput dan tujuan terlebih dahulu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLocationInputs() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => _pickLocationDirectlyFromMap(isPickup: true),
            child: Row(
              children: [
                Icon(Icons.my_location_rounded, color: brandBlue, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Titik Penjemputan',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _pickupLocation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'Pilih di Peta',
                  style: TextStyle(
                    color: brandBlue,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 9),
            child: Divider(height: 20, thickness: 1),
          ),
          InkWell(
            onTap: () => _openDualInputSearchPage(),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: Color(0xFFEF4444),
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tujuan Pengantaran',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _destinationLocation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'Ubah Rute',
                  style: TextStyle(
                    color: brandBlue,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // KARTU LAYANAN SAHABAT RIDE (SUDAH BEBAS OVERFLOW 22 PIXELS!)
  Widget _buildRideOptions() {
    final String dist = _distanceText.isEmpty ? '-' : _distanceText;
    final String dur = _durationText.isEmpty ? '-' : _durationText;
    final int discount = _discountAmount;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: brandBlue.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: brandBlue, width: 1.8),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/rideicon.png',
            width: 40,
            height: 40,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                Icon(Icons.two_wheeler, color: brandBlue, size: 36),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sahabat Ride',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '1 Penumpang • $dist • $dur',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (discount > 0)
                Text(
                  _formatRupiah(_priceMotor),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF94A3B8),
                    decoration: TextDecoration.lineThrough,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              Text(
                _priceMotor == 0 ? '-' : _formatRupiah(_finalPriceToPay),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: brandNavy,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // BAR PILIH VOUCHER PROMO
  Widget _buildVoucherPromoRow() {
    final int discount = _discountAmount;
    final String kode = (_appliedVoucher?['kode'] ?? '').toString();

    return InkWell(
      onTap: _pilihVoucherPromo,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: discount > 0
              ? const Color(0xFFECFDF5)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: discount > 0
                ? const Color(0xFFA7F3D0)
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.local_offer_rounded,
              size: 18,
              color: discount > 0 ? const Color(0xFF16A34A) : brandBlue,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                discount > 0
                    ? 'Voucher $kode Aktif • Hemat ${_formatRupiah(discount)}'
                    : 'Pakai Voucher / Kode Promo Sahabatku',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: discount > 0 ? const Color(0xFF065F46) : brandNavy,
                ),
              ),
            ),
            if (discount > 0)
              InkWell(
                onTap: () => setState(() => _appliedVoucher = null),
                child: const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: Color(0xFF065F46),
                  ),
                ),
              )
            else
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: brandBlue,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTariffInfoBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, color: brandBlue, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tarif resmi Sahabatku: Rp10.000 (3 KM pertama) + Rp2.000/KM berikutnya.',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: brandNavy,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _paymentMethod == 'Tunai'
                    ? Colors.green[100]
                    : brandBlue.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _paymentMethod == 'Tunai'
                    ? Icons.payments_rounded
                    : Icons.account_balance_wallet,
                color: _paymentMethod == 'Tunai'
                    ? Colors.green[700]
                    : brandBlue,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _paymentMethod,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_paymentMethod == 'SahabatPay')
                  Text(
                    'Saldo: ${_formatRupiah(_currentSaldo)}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
              ],
            ),
          ],
        ),
        TextButton(
          onPressed: _showPaymentBottomSheet,
          child: Text(
            'Ubah Metode',
            style: TextStyle(color: brandBlue, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// TAHAP 2: HALAMAN PERENCANA RUTE (BEBAS OVERFLOW 25PX & LOGIKA PETA LENGKAP)
// ============================================================================
class _RoutePlannerSearchPage extends StatefulWidget {
  final String initialPickupName;
  final LatLng initialPickupLatLng;
  final String initialDestName;
  final LatLng? initialDestLatLng;
  final List suggestedPlaces;
  final List recentPlaces;
  final Color brandBlue;
  final Color brandNavy;
  final String? initialKeyword;

  const _RoutePlannerSearchPage({
    required this.initialPickupName,
    required this.initialPickupLatLng,
    required this.initialDestName,
    required this.initialDestLatLng,
    required this.suggestedPlaces,
    required this.recentPlaces,
    required this.brandBlue,
    required this.brandNavy,
    this.initialKeyword,
  });

  @override
  State<_RoutePlannerSearchPage> createState() =>
      _RoutePlannerSearchPageState();
}

class _RoutePlannerSearchPageState extends State<_RoutePlannerSearchPage> {
  late TextEditingController _destController;
  final FocusNode _destFocusNode = FocusNode();

  late String _selectedPickupName;
  late LatLng _selectedPickupLatLng;
  late String _selectedDestName;
  LatLng? _selectedDestLatLng;

  bool _isSearching = false;
  int _selectedFilterTab = 0;
  List _displayedPlaces = [];

  static const String _googleApiKey = AppSecrets.googleMapsApiKey;

  @override
  void initState() {
    super.initState();
    _selectedPickupName = widget.initialPickupName;
    _selectedPickupLatLng = widget.initialPickupLatLng;
    _selectedDestName = widget.initialDestName;
    _selectedDestLatLng = widget.initialDestLatLng;

    _destController = TextEditingController(
      text: widget.initialKeyword ?? widget.initialDestName,
    );
    _displayedPlaces = widget.suggestedPlaces;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _destFocusNode.requestFocus();
      if (widget.initialKeyword != null && widget.initialKeyword!.isNotEmpty) {
        _searchGooglePlaces(widget.initialKeyword!);
      }
    });
  }

  @override
  void dispose() {
    _destController.dispose();
    _destFocusNode.dispose();
    super.dispose();
  }

  Future<void> _searchGooglePlaces(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) {
      setState(() {
        _displayedPlaces = widget.suggestedPlaces;
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);

    try {
      final List localMatches = [
        ...widget.suggestedPlaces,
        ...widget.recentPlaces,
      ].where((place) {
        final Map p = place as Map;
        return p['name']
                .toString()
                .toLowerCase()
                .contains(cleanQuery.toLowerCase()) ||
            p['address']
                .toString()
                .toLowerCase()
                .contains(cleanQuery.toLowerCase());
      }).toList();

      final String url =
          'https://maps.googleapis.com/maps/api/place/autocomplete/json?input=${Uri.encodeComponent(cleanQuery)}&key=$_googleApiKey&components=country:id';
      final response = await http.get(Uri.parse(url));
      final data = json.decode(response.body);

      final List apiResults = [];
      if (data['status'] == 'OK') {
        final List predictions = data['predictions'];
        for (var pred in predictions.take(6)) {
          apiResults.add({
            'name':
                pred['structured_formatting']?['main_text'] ?? pred['description'],
            'address': pred['structured_formatting']?['secondary_text'] ??
                pred['description'],
            'placeId': pred['place_id'],
            'category': 'Hasil Pencarian Peta',
          });
        }
      }

      if (mounted) {
        setState(() {
          _displayedPlaces =
              apiResults.isNotEmpty ? apiResults : localMatches;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _displayedPlaces = widget.suggestedPlaces;
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _selectPlaceItem(Map place) async {
    if (place['latLng'] == null && place['placeId'] != null) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(
          child: CircularProgressIndicator(color: widget.brandBlue),
        ),
      );

      try {
        final String detailUrl =
            'https://maps.googleapis.com/maps/api/place/details/json?place_id=${place['placeId']}&fields=geometry&key=$_googleApiKey';
        final res = await http.get(Uri.parse(detailUrl));
        final detailData = json.decode(res.body);

        if (!mounted) return;
        Navigator.pop(context);

        if (detailData['status'] == 'OK') {
          final double lat =
              detailData['result']['geometry']['location']['lat'];
          final double lng =
              detailData['result']['geometry']['location']['lng'];

          Navigator.pop(context, {
            'pickupName': _selectedPickupName,
            'pickupLatLng': _selectedPickupLatLng,
            'destName': place['name'],
            'destLatLng': LatLng(lat, lng),
          });
          return;
        }
      } catch (e) {
        if (!mounted) return;
        Navigator.pop(context);
      }
    }

    if (place['latLng'] != null) {
      Navigator.pop(context, {
        'pickupName': _selectedPickupName,
        'pickupLatLng': _selectedPickupLatLng,
        'destName': place['name'],
        'destLatLng': place['latLng'],
      });
    }
  }

  // LOGIKA BARU: JIKA PILIH JEMPUT LEWAT PETA & TUJUAN SUDAH ADA -> LANGSUNG BUKA KONFIRMASI ORDER!
  Future<void> _pickFromMap({required bool isPickup}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerView(
          title: isPickup ? 'Titik Penjemputan' : 'Tujuan Perjalanan',
        ),
      ),
    );

    if (result != null && mounted) {
      if (isPickup) {
        setState(() {
          _selectedPickupName = result['name'];
          _selectedPickupLatLng = result['latLng'];
        });

        // Jika tujuan sudah terpilih sebelumnya, langsung kembali ke halaman Konfirmasi Order!
        if (_selectedDestLatLng != null && _selectedDestName.isNotEmpty) {
          Navigator.pop(context, {
            'pickupName': _selectedPickupName,
            'pickupLatLng': _selectedPickupLatLng,
            'destName': _selectedDestName,
            'destLatLng': _selectedDestLatLng,
          });
        }
      } else {
        Navigator.pop(context, {
          'pickupName': _selectedPickupName,
          'pickupLatLng': _selectedPickupLatLng,
          'destName': result['name'],
          'destLatLng': result['latLng'],
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List activeList =
        (_selectedFilterTab == 1 && widget.recentPlaces.isNotEmpty)
            ? widget.recentPlaces
            : _displayedPlaces;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: widget.brandNavy,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Atur Rute Perjalanan',
          style: TextStyle(
            color: widget.brandNavy,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFFCBD5E1),
                  width: 1.2,
                ),
              ),
              child: Column(
                children: [
                  InkWell(
                    onTap: () => _pickFromMap(isPickup: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.my_location_rounded,
                            color: widget.brandBlue,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Titik Penjemputan Anda',
                                  style: TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _selectedPickupName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: widget.brandNavy,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Ganti',
                            style: TextStyle(
                              color: widget.brandBlue,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 16, color: Color(0xFFE2E8F0)),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFEF4444),
                        size: 21,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _destController,
                          focusNode: _destFocusNode,
                          onChanged: _searchGooglePlaces,
                          style: TextStyle(
                            color: widget.brandNavy,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Ketik nama tempat, jalan, atau tujuan...',
                            hintStyle: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                              fontSize: 13.5,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 8),
                            suffixIcon: _destController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.cancel_rounded,
                                      color: Colors.grey,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      _destController.clear();
                                      _searchGooglePlaces('');
                                    },
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 2. DUA TOMBOL PETA (DIBUNGKUS EXPANDED AGAR BEBAS OVERFLOW 25 PIXELS!)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _pickFromMap(isPickup: false),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: widget.brandBlue.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: widget.brandBlue.withOpacity(0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.map_outlined,
                            color: widget.brandBlue,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Tujuan via Peta',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: widget.brandBlue,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: () => _pickFromMap(isPickup: true),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.my_location_rounded,
                            color: widget.brandNavy,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Jemput via Peta',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: widget.brandNavy,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 18, thickness: 1, color: Color(0xFFF1F5F9)),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _buildTabButton(index: 0, label: 'Rekomendasi Lokasi'),
                const SizedBox(width: 8),
                _buildTabButton(index: 1, label: 'Riwayat Perjalanan'),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: _isSearching
                ? ListView.builder(
                    itemCount: 4,
                    itemBuilder: (_, __) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Shimmer.fromColors(
                        baseColor: Colors.grey.shade200,
                        highlightColor: Colors.grey.shade50,
                        child: Row(
                          children: [
                            const CircleAvatar(
                              radius: 18,
                              backgroundColor: Colors.white,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 14,
                                    width: 160,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    height: 12,
                                    width: 220,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    itemCount: activeList.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (context, index) {
                      final Map place = activeList[index] as Map;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: widget.brandBlue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.place_rounded,
                            color: widget.brandBlue,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          place['name'].toString(),
                          style: TextStyle(
                            color: widget.brandNavy,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          place['address'].toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.north_west_rounded,
                          size: 16,
                          color: Color(0xFF94A3B8),
                        ),
                        onTap: () => _selectPlaceItem(place),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({required int index, required String label}) {
    final bool isSelected = _selectedFilterTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedFilterTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? widget.brandNavy : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF64748B),
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}