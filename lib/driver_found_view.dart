import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'main.dart';
import 'chat_driver_view.dart';
import 'ride_completion_view.dart';
import 'config/app_secrets.dart';

class DriverFoundView extends StatefulWidget {
  final Map<String, dynamic> dataOrder;
  final String orderId;

  const DriverFoundView({
    super.key,
    required this.dataOrder,
    required this.orderId,
  });

  @override
  State<DriverFoundView> createState() => _DriverFoundViewState();
}

class _DriverFoundViewState extends State<DriverFoundView> {
  late StreamSubscription<DocumentSnapshot> _orderSubscription;
  GoogleMapController? _mapController;

  bool _ratingShown = false;
  bool _isInitialSkeleton = true;
  String _currentStatus = 'menuju_jemput';

  late Map<String, dynamic> _liveDataOrder;

  // Palet Warna Clean Light Sahabatku Delivery
  final Color brandBlue = const Color(0xFF0085FF);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _emeraldGreen = Color(0xFF16A34A);
  static const Color _softGreenBg = Color(0xFFECFDF5);

  List<LatLng> _routeCoordinates = [];
  double? _driverLat;
  double? _driverLng;

  BitmapDescriptor? _ikonMotorCustom;
  double _arahMotor = 0.0;

  @override
  void initState() {
    super.initState();
    _liveDataOrder = widget.dataOrder;

    _driverLat = (_liveDataOrder['driver_lat'] as num?)?.toDouble();
    _driverLng = (_liveDataOrder['driver_lng'] as num?)?.toDouble();

    if (_liveDataOrder['arah_motor'] != null) {
      _arahMotor = (_liveDataOrder['arah_motor'] as num).toDouble();
    }

    _fetchRoute();
    _startListenOrderUpdates();
    _loadIkonMotor();

    Future.delayed(const Duration(milliseconds: 550), () {
      if (mounted) setState(() => _isInitialSkeleton = false);
    });
  }

  @override
  void dispose() {
    _orderSubscription.cancel();
    super.dispose();
  }

  Future<Uint8List> _getBytesFromAsset(String path, int width) async {
    ByteData data = await rootBundle.load(path);
    ui.Codec codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: width,
    );
    ui.FrameInfo fi = await codec.getNextFrame();
    return (await fi.image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
  }

  Future<void> _loadIkonMotor() async {
    try {
      final Uint8List markerIcon =
          await _getBytesFromAsset('assets/motor.png', 150);
      _ikonMotorCustom = BitmapDescriptor.fromBytes(markerIcon);
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint("Gagal load gambar motor: $e");
    }
  }

  void _startListenOrderUpdates() {
    _orderSubscription = FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .snapshots()
        .listen((snapshot) {
      if (!snapshot.exists) return;

      var data = snapshot.data() as Map<String, dynamic>;
      String status = (data['status'] ?? '').toString();

      if (mounted) {
        setState(() {
          _currentStatus = status;
          _liveDataOrder = data;
          _isInitialSkeleton = false;

          if (data['driver_lat'] != null && data['driver_lng'] != null) {
            double liveLat = (data['driver_lat'] as num).toDouble();
            double liveLng = (data['driver_lng'] as num).toDouble();

            if (data['arah_motor'] != null) {
              _arahMotor = (data['arah_motor'] as num).toDouble();
            }

            if (_driverLat != liveLat || _driverLng != liveLng) {
              _driverLat = liveLat;
              _driverLng = liveLng;
              _fetchRoute();
            }
          }
        });
      }

      if (status == 'selesai' && !_ratingShown) {
        _ratingShown = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    RideCompletionView(orderId: widget.orderId),
              ),
            );
          }
        });
      }
    });
  }

  bool get _isInTransitPhase =>     
      _currentStatus == 'perjalanan' || _currentStatus == 'dalam_perjalanan';

  Future<void> _fetchRoute() async {
    double jemputLat =
        (_liveDataOrder['titik_jemput_lat'] as num?)?.toDouble() ?? -6.3262;
    double jemputLng =
        (_liveDataOrder['titik_jemput_lng'] as num?)?.toDouble() ?? 108.3228;
    double tujuanLat =
        (_liveDataOrder['titik_tujuan_lat'] as num?)?.toDouble() ?? -6.3262;
    double tujuanLng =
        (_liveDataOrder['titik_tujuan_lng'] as num?)?.toDouble() ?? 108.3228;

    double startLat = _driverLat ?? jemputLat;
    double startLng = _driverLng ?? jemputLng;

    double endLat = _isInTransitPhase ? tujuanLat : jemputLat;
    double endLng = _isInTransitPhase ? tujuanLng : jemputLng;

    String googleApiKey = AppSecrets.googleMapsApiKey;
    PolylinePoints polylinePoints = PolylinePoints(apiKey: googleApiKey);

    try {
      PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
        request: PolylineRequest(
          origin: PointLatLng(startLat, startLng),
          destination: PointLatLng(endLat, endLng),
          mode: TravelMode.driving,
        ),
      );

      if (result.points.isNotEmpty) {
        List<LatLng> tempCoords = [];
        for (var point in result.points) {
          tempCoords.add(LatLng(point.latitude, point.longitude));
        }

        if (mounted) {
          setState(() {
            _routeCoordinates = tempCoords;
          });
        }
      }
    } catch (_) {}
  }

  void _recenterCamera() {
    double jemputLat =
        (_liveDataOrder['titik_jemput_lat'] as num?)?.toDouble() ?? -6.3262;
    double jemputLng =
        (_liveDataOrder['titik_jemput_lng'] as num?)?.toDouble() ?? 108.3228;
    double tujuanLat =
        (_liveDataOrder['titik_tujuan_lat'] as num?)?.toDouble() ?? -6.3262;
    double tujuanLng =
        (_liveDataOrder['titik_tujuan_lng'] as num?)?.toDouble() ?? 108.3228;

    double finalDriverLat = _driverLat ?? jemputLat;
    double finalDriverLng = _driverLng ?? jemputLng;
    double endLat = _isInTransitPhase ? tujuanLat : jemputLat;
    double endLng = _isInTransitPhase ? tujuanLng : jemputLng;

    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(
          (endLat + finalDriverLat) / 2,
          (endLng + finalDriverLng) / 2,
        ),
        15.8,
      ),
    );
  }

  void _tampilkanModalBatalkan() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CancelReasonSheet(orderId: widget.orderId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isArrived = _currentStatus == 'di_jemput';
    final bool isSend = (_liveDataOrder['tipe_layanan'] ?? '')
            .toString()
            .toLowerCase() ==
        'send';

    final String topBadgeTitle = _isInTransitPhase
        ? (isSend ? 'Paket Sedang Diantar ke Penerima' : 'Dalam Perjalanan ke Tujuan')
        : isArrived
            ? 'Driver Sudah di Titik Jemput'
            : (isSend ? 'Kurir Menuju Lokasi Jemput Paket' : 'Driver Menuju Titik Jemput');

    final String topBadgeSub = _isInTransitPhase
        ? (isSend
            ? 'Bukti foto POP telah tersimpan • Menuju lokasi penerima'
            : 'Estimasi tiba ~12 menit • Pastikan helm terpasang')
        : isArrived
            ? 'Silakan temui driver sesuai plat nomor kendaraan'
            : 'Estimasi tiba ~3 menit • Mohon bersiap di lokasi';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          // 1. AREA PETA UTAMA
          _buildMapArea(),

          // 2. HEADER STATUS MELAYANG
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _borderLight),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: isArrived ? _softGreenBg : _softBlueBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _isInTransitPhase
                            ? (isSend
                                ? Icons.local_shipping_rounded
                                : Icons.navigation_rounded)
                            : isArrived
                                ? Icons.check_circle_outline_rounded
                                : Icons.two_wheeler_rounded,
                        color: isArrived ? _emeraldGreen : brandBlue,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            topBadgeTitle,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            topBadgeSub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _recenterCamera,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _borderLight),
                        ),
                        child: Icon(
                          Icons.my_location_rounded,
                          color: brandBlue,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 3. BOTTOM SHEET DINAMIS CLEAN (DENGAN SKELETON LOADING)
          Align(
            alignment: Alignment.bottomCenter,
            child: _isInitialSkeleton
                ? const _DriverFoundBottomSkeleton()
                : _buildDynamicBottomSheet(),
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicBottomSheet() {
    Widget bottomSheetContent;

    if (_currentStatus == 'di_jemput') {
      bottomSheetContent = _DriverArrivedBottomSheet(
        dataOrder: _liveDataOrder,
        orderId: widget.orderId,
      );
    } else if (_isInTransitPhase) {
      bottomSheetContent = _InTransitBottomSheet(
        dataOrder: _liveDataOrder,
        orderId: widget.orderId,
      );
    } else {
      bottomSheetContent = _DriverInfoBottomSheet(
        dataOrder: _liveDataOrder,
        orderId: widget.orderId,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: _borderLight)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            bottomSheetContent,
            if (!_isInTransitPhase)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: _tampilkanModalBatalkan,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFE11D48),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Batalkan Pesanan',
                      style: TextStyle(
                        color: Color(0xFFE11D48),
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildMapArea() {
    double jemputLat =
        (_liveDataOrder['titik_jemput_lat'] as num?)?.toDouble() ?? -6.3262;
    double jemputLng =
        (_liveDataOrder['titik_jemput_lng'] as num?)?.toDouble() ?? 108.3228;
    double tujuanLat =
        (_liveDataOrder['titik_tujuan_lat'] as num?)?.toDouble() ?? -6.3262;
    double tujuanLng =
        (_liveDataOrder['titik_tujuan_lng'] as num?)?.toDouble() ?? 108.3228;

    double finalDriverLat = _driverLat ?? jemputLat;
    double finalDriverLng = _driverLng ?? jemputLng;

    double endLat = _isInTransitPhase ? tujuanLat : jemputLat;
    double endLng = _isInTransitPhase ? tujuanLng : jemputLng;

    Set<Polyline> garisRute = {
      Polyline(
        polylineId: const PolylineId('rute_driver_ke_customer'),
        color: brandBlue,
        width: 5,
        points: _routeCoordinates.isEmpty
            ? [
                LatLng(finalDriverLat, finalDriverLng),
                LatLng(endLat, endLng),
              ]
            : _routeCoordinates,
        geodesic: true,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      ),
    };

    return SizedBox(
      width: double.infinity,
      height: double.infinity,
      child: GoogleMap(
        polylines: garisRute,
        padding: const EdgeInsets.only(bottom: 350, top: 100),
        initialCameraPosition: CameraPosition(
          target: LatLng(
            (endLat + finalDriverLat) / 2,
            (endLng + finalDriverLng) / 2,
          ),
          zoom: 16.0,
        ),
        onMapCreated: (ctrl) => _mapController = ctrl,
        zoomControlsEnabled: false,
        myLocationEnabled: false,
        markers: {
          Marker(
            markerId: const MarkerId('titik_akhir'),
            position: LatLng(endLat, endLng),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              _isInTransitPhase
                  ? BitmapDescriptor.hueRed
                  : BitmapDescriptor.hueAzure,
            ),
            infoWindow: InfoWindow(
              title: _isInTransitPhase ? 'Titik Tujuan' : 'Titik Jemput',
            ),
          ),
          Marker(
            markerId: const MarkerId('driver_otw'),
            position: LatLng(finalDriverLat, finalDriverLng),
            icon: _ikonMotorCustom ??
                BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueOrange,
                ),
            anchor: const Offset(0.5, 0.5),
            rotation: _arahMotor,
          ),
        },
      ),
    );
  }
}

// ==========================================
// KELUARGA WIDGET BOTTOM SHEET
// ==========================================
class _DriverInfoBottomSheet extends StatelessWidget {
  final Map<String, dynamic> dataOrder;
  final String orderId;

  const _DriverInfoBottomSheet({
    required this.dataOrder,
    required this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSend =
        (dataOrder['tipe_layanan'] ?? '').toString().toLowerCase() == 'send';
    return _BaseBottomSheet(
      statusBadge: isSend ? 'MENJEMPUT PAKET' : 'MENJEMPUT PELANGGAN',
      subtitle: isSend
          ? 'Kurir sedang menuju lokasi pengambilan'
          : 'Driver sedang menuju lokasimu',
      accentColor: const Color(0xFF0085FF),
      stepIndex: 1,
      dataOrder: dataOrder,
      orderId: orderId,
    );
  }
}

class _DriverArrivedBottomSheet extends StatelessWidget {
  final Map<String, dynamic> dataOrder;
  final String orderId;

  const _DriverArrivedBottomSheet({
    required this.dataOrder,
    required this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    return _BaseBottomSheet(
      statusBadge: 'DRIVER SUDAH TIBA',
      subtitle: 'Temui driver di titik penjemputan',
      accentColor: const Color(0xFF16A34A),
      stepIndex: 2,
      dataOrder: dataOrder,
      orderId: orderId,
    );
  }
}

class _InTransitBottomSheet extends StatelessWidget {
  final Map<String, dynamic> dataOrder;
  final String orderId;

  const _InTransitBottomSheet({
    required this.dataOrder,
    required this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSend =
        (dataOrder['tipe_layanan'] ?? '').toString().toLowerCase() == 'send';
    return _BaseBottomSheet(
      statusBadge: isSend ? 'MENGANTAR PAKET' : 'DALAM PERJALANAN',
      subtitle: isSend
          ? 'Paket sedang dibawa menuju penerima'
          : 'Menuju titik tujuan pengantaran',
      accentColor: const Color(0xFF0085FF),
      stepIndex: 3,
      dataOrder: dataOrder,
      orderId: orderId,
    );
  }
}

class _BaseBottomSheet extends StatelessWidget {
  final String statusBadge;
  final String subtitle;
  final Color accentColor;
  final int stepIndex;
  final Map<String, dynamic> dataOrder;
  final String orderId;

  const _BaseBottomSheet({
    required this.statusBadge,
    required this.subtitle,
    required this.accentColor,
    required this.stepIndex,
    required this.dataOrder,
    required this.orderId,
  });

  String _formatRupiah(num nominal) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(nominal);
  }

  void _bukaModalBuktiFoto(
    BuildContext context, {
    required String fotoPickup,
    required String fotoDropoff,
    required String penerimaAktual,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Icon(
                    Icons.verified_user_rounded,
                    color: Color(0xFF0085FF),
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Bukti Foto Paket Sahabat Send',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
              if (penerimaAktual.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Diterima oleh: $penerimaAktual',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF16A34A),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '1. Foto Jemput (POP)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: fotoPickup.isNotEmpty
                              ? Image.network(
                                  fotoPickup,
                                  height: 150,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  height: 150,
                                  color: const Color(0xFFF1F5F9),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'Menunggu Kurir\nFoto Paket',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '2. Foto Terima (POD)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: fotoDropoff.isNotEmpty
                              ? Image.network(
                                  fotoDropoff,
                                  height: 150,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  height: 150,
                                  color: const Color(0xFFF1F5F9),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'Difoto Saat Tiba\ndi Penerima',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0085FF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Tutup',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    String platNomor = (dataOrder['plat_nomor'] ?? 'E - - -').toString();
    String namaDriver =
        (dataOrder['nama_driver'] ?? 'Driver Sahabatku').toString();
    String kendaraan =
        (dataOrder['kendaraan_driver'] ?? 'Motor Operasional').toString();
    String fotoUrl = (dataOrder['foto_driver'] ?? '').toString();
    String idDriver = (dataOrder['id_driver'] ?? '').toString();

    String lokasiJemput =
        (dataOrder['lokasi_jemput'] ?? 'Titik Penjemputan').toString();
    String lokasiTujuan = (dataOrder['lokasi_tujuan'] ??
            dataOrder['lokasi_antar'] ??
            'Titik Tujuan')
        .toString();
    int harga = (dataOrder['harga'] as num?)?.toInt() ?? 0;
    String metodeBayar =
        (dataOrder['metode_pembayaran'] ?? 'SahabatPay').toString();

    // Data Bukti Foto Sahabat Send (POP & POD)
    final bool isSendOrder =
        (dataOrder['tipe_layanan'] ?? '').toString().toLowerCase() == 'send';
    final String fotoPickup = (dataOrder['foto_pickup'] ?? '').toString();
    final String fotoDropoff = (dataOrder['foto_dropoff'] ?? '').toString();
    final String penerimaAktual =
        (dataOrder['penerima_aktual'] ?? dataOrder['nama_penerima'] ?? '')
            .toString();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Baris 1: Status & Plat Nomor Kendaraan
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                        color: accentColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        statusBadge,
                        style: TextStyle(
                          color: accentColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 10.5,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Text(
                  platNomor,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Progress Bar 3 Tahap
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: stepIndex >= 1
                        ? accentColor
                        : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: stepIndex >= 2
                        ? accentColor
                        : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: stepIndex >= 3
                        ? accentColor
                        : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
          ),

          // Baris 2: Profil Mitra Driver & Rating Real-Time
          Row(
            children: [
              Container(
                height: 52,
                width: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFF0F7FF),
                  border: Border.all(
                    color: const Color(0xFFBAE6FD),
                    width: 1.8,
                  ),
                  image: fotoUrl.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(fotoUrl),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: fotoUrl.isEmpty
                    ? const Icon(
                        Icons.person_rounded,
                        size: 26,
                        color: Color(0xFF0085FF),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      namaDriver,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      kendaraan,
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    StreamBuilder<DocumentSnapshot>(
                      stream: idDriver.isNotEmpty
                          ? FirebaseFirestore.instance
                              .collection('active_drivers')
                              .doc(idDriver)
                              .snapshots()
                          : null,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return Container(
                            width: 110,
                            height: 14,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          );
                        }

                        String ratingTeks = '5.0';
                        String ulasanTeks = 'Driver Terverifikasi';

                        if (snapshot.hasData && snapshot.data!.exists) {
                          var driverData =
                              snapshot.data!.data() as Map<String, dynamic>;
                          int totalBintang =
                              (driverData['total_bintang'] as num?)?.toInt() ??
                                  0;
                          int jumlahUlasan =
                              (driverData['jumlah_ulasan'] as num?)?.toInt() ??
                                  0;

                          if (jumlahUlasan > 0) {
                            double avg = totalBintang / jumlahUlasan;
                            ratingTeks = avg.toStringAsFixed(1);
                            ulasanTeks = '$jumlahUlasan perjalanan';
                          }
                        }

                        return Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Color(0xFFF59E0B),
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              ratingTeks,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              ' • $ulasanTeks',
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              if (harga > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatRupiah(harga),
                      style: const TextStyle(
                        color: Color(0xFF1E293B),
                        fontWeight: FontWeight.w900,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        metodeBayar,
                        style: const TextStyle(
                          color: Color(0xFF0085FF),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Baris 3: Ringkasan Rute Jemput & Tujuan
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.radio_button_checked_rounded,
                      color: Color(0xFF0085FF),
                      size: 15,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        lokasiJemput,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF1E293B),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
                      color: Color(0xFFE11D48),
                      size: 15,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        lokasiTujuan,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF1E293B),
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

          // TOMBOL LIHAT BUKTI FOTO PAKET (KHUSUS SAHABAT SEND / JIKA FOTO ADA)
          if (isSendOrder ||
              fotoPickup.isNotEmpty ||
              fotoDropoff.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () => _bukaModalBuktiFoto(
                context,
                fotoPickup: fotoPickup,
                fotoDropoff: fotoDropoff,
                penerimaAktual: penerimaAktual,
              ),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: fotoPickup.isNotEmpty
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: fotoPickup.isNotEmpty
                        ? const Color(0xFFA7F3D0)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.camera_alt_rounded,
                      size: 18,
                      color: fotoPickup.isNotEmpty
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF0085FF),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        fotoPickup.isNotEmpty
                            ? 'Foto Bukti Paket (POP) Tersedia • Ketuk untuk lihat'
                            : 'Bukti Foto Paket (POP & POD) • Menunggu kurir',
                        style: TextStyle(
                          color: fotoPickup.isNotEmpty
                              ? const Color(0xFF065F46)
                              : const Color(0xFF1E293B),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Color(0xFF64748B),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Baris 4: Bar Chat Cepat
          InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ChatDriverView(
                  orderId: orderId,
                  driverName: namaDriver,
                ),
              ),
            ),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F7FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Color(0xFF0085FF),
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Kirim pesan atau patokan lokasi ke driver',
                      style: TextStyle(
                        color: Color(0xFF0085FF),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0085FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Chat',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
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
}

// ==========================================
// SKELETON LOADING BOTTOM SHEET CUSTOMER
// ==========================================
class _DriverFoundBottomSkeleton extends StatefulWidget {
  const _DriverFoundBottomSkeleton();

  @override
  State<_DriverFoundBottomSkeleton> createState() =>
      _DriverFoundBottomSkeletonState();
}

class _DriverFoundBottomSkeletonState
    extends State<_DriverFoundBottomSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _box({double height = 14, double? width, double radius = 10}) {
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
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _box(height: 5, width: 42),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _box(height: 16, width: 120),
                    const SizedBox(height: 6),
                    _box(height: 18, width: 190),
                  ],
                ),
                _box(height: 36, width: 88),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _box(height: 52, width: 52, radius: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _box(height: 16, width: 140),
                      const SizedBox(height: 6),
                      _box(height: 12, width: 100),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _box(height: 58, width: double.infinity, radius: 12),
            const SizedBox(height: 12),
            _box(height: 46, width: double.infinity, radius: 14),
          ],
        ),
      ),
    );
  }
}

class _CancelReasonSheet extends StatefulWidget {
  final String orderId;
  const _CancelReasonSheet({required this.orderId});

  @override
  State<_CancelReasonSheet> createState() => _CancelReasonSheetState();
}

class _CancelReasonSheetState extends State<_CancelReasonSheet> {
  String? _alasanTerpilih;
  final TextEditingController _alasanLainController = TextEditingController();
  bool _isCancelling = false;

  final List<String> _daftarAlasan = [
    'Driver terlalu lama datang',
    'Driver tidak dapat dihubungi',
    'Lokasi penjemputan salah',
    'Berubah pikiran / tidak jadi pergi',
    'Lainnya',
  ];

  Future<void> _prosesBatalkan() async {
    if (_alasanTerpilih == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Pilih alasan pembatalan terlebih dahulu.')),
      );
      return;
    }

    String alasanFinal = _alasanTerpilih == 'Lainnya'
        ? _alasanLainController.text.trim()
        : _alasanTerpilih!;
    if (alasanFinal.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alasan pembatalan tidak boleh kosong.')),
      );
      return;
    }

    setState(() => _isCancelling = true);
    try {
      var orderDoc = await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .get();

      if (orderDoc.exists) {
        var dataOrder = orderDoc.data()!;
        String metode = (dataOrder['metode_pembayaran'] ?? '').toString();

        if (metode == 'SahabatPay' || metode == 'SuperPay') {
          String idCustomer = (dataOrder['id_customer'] ?? '').toString();
          int hargaDikembalikan = (dataOrder['harga'] as num?)?.toInt() ?? 0;

          if (idCustomer.isNotEmpty && hargaDikembalikan > 0) {
            await FirebaseFirestore.instance
                .collection('customers')
                .doc(idCustomer)
                .update({
              'saldo': FieldValue.increment(hargaDikembalikan),
            });
          }
        }
      }

      await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .update({
        'status': 'dibatalkan',
        'alasan_batal': alasanFinal,
      });

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => const MainNavigationScreen(),
          ),
          (route) => false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pesanan dibatalkan. Jika menggunakan SahabatPay, saldo telah dikembalikan.',
            ),
            backgroundColor: Color(0xFF0085FF),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membatalkan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Batalkan Pesanan?',
              style: TextStyle(
                fontSize: 18.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Pilih alasan pembatalan perjalanan ini:',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
            const SizedBox(height: 16),
            ..._daftarAlasan.map((alasan) {
              final bool selected = _alasanTerpilih == alasan;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFFFF1F2)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFFE11D48)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: RadioListTile<String>(
                  dense: true,
                  title: Text(
                    alasan,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 13.5,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  value: alasan,
                  groupValue: _alasanTerpilih,
                  activeColor: const Color(0xFFE11D48),
                  onChanged: (val) => setState(() => _alasanTerpilih = val),
                ),
              );
            }),
            if (_alasanTerpilih == 'Lainnya') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _alasanLainController,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Tulis alasan pembatalan...',
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Kembali',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE11D48),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isCancelling ? null : _prosesBatalkan,
                    child: _isCancelling
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Ya, Batalkan',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}