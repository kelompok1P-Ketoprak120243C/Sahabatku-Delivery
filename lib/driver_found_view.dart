import 'dart:async';
import 'dart:typed_data'; 
import 'dart:ui' as ui; 
import 'package:flutter/services.dart'; 
import 'package:flutter/material.dart';
import 'dart:ui'; 
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'main.dart';
import 'chat_driver_view.dart';
import 'ride_completion_view.dart';
import 'home_view.dart'; 

class DriverFoundView extends StatefulWidget {
  final Map<String, dynamic> dataOrder;
  final String orderId;

  const DriverFoundView({super.key, required this.dataOrder, required this.orderId});

  @override
  State<DriverFoundView> createState() => _DriverFoundViewState();
}

class _DriverFoundViewState extends State<DriverFoundView> {
  late StreamSubscription<DocumentSnapshot> _orderSubscription;
  bool _ratingShown = false; 
  String _currentStatus = 'menuju_jemput'; 
  
  late Map<String, dynamic> _liveDataOrder;

  final Color brandBlue = const Color(0xFF0085FF);
  List<LatLng> _routeCoordinates = [];
  double? _driverLat;
  double? _driverLng;

  BitmapDescriptor? _ikonMotorCustom;
  
  double _arahMotor = 0.0;

  @override
  void initState() {
    super.initState();
    _liveDataOrder = widget.dataOrder; 
    
    _driverLat = _liveDataOrder['driver_lat'];
    _driverLng = _liveDataOrder['driver_lng'];
    
    if (_liveDataOrder['arah_motor'] != null) {
      _arahMotor = (_liveDataOrder['arah_motor'] as num).toDouble();
    }

    _fetchRoute(); 
    _startListenOrderUpdates(); 
    _loadIkonMotor(); 
  }

  @override
  void dispose() {
    _orderSubscription.cancel(); 
    super.dispose();
  }

  Future<Uint8List> _getBytesFromAsset(String path, int width) async {
    ByteData data = await rootBundle.load(path);
    ui.Codec codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: width);
    ui.FrameInfo fi = await codec.getNextFrame();
    return (await fi.image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  }

  Future<void> _loadIkonMotor() async {
    try {
      final Uint8List markerIcon = await _getBytesFromAsset('assets/motor.png', 150); 
      _ikonMotorCustom = BitmapDescriptor.fromBytes(markerIcon);
      if (mounted) setState(() {});
    } catch (e) {
      print("Waduh gagal load gambar motor: $e");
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
      String status = data['status'] ?? '';

      if (mounted) {
        setState(() {
          _currentStatus = status;
          _liveDataOrder = data; 
          
          if (data['driver_lat'] != null && data['driver_lng'] != null) {
            double liveLat = data['driver_lat'];
            double liveLng = data['driver_lng'];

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
              MaterialPageRoute(builder: (context) => RideCompletionView(orderId: widget.orderId)),
            );
          }
        });
      } 
    });
  }

  Future<void> _fetchRoute() async {
    double jemputLat = _liveDataOrder['titik_jemput_lat'] ?? -6.3262;
    double jemputLng = _liveDataOrder['titik_jemput_lng'] ?? 108.3228;
    double tujuanLat = _liveDataOrder['titik_tujuan_lat'] ?? -6.3262;
    double tujuanLng = _liveDataOrder['titik_tujuan_lng'] ?? 108.3228;

    double startLat = _driverLat ?? jemputLat;
    double startLng = _driverLng ?? jemputLng;
    
    double endLat = (_currentStatus == 'perjalanan') ? tujuanLat : jemputLat;
    double endLng = (_currentStatus == 'perjalanan') ? tujuanLng : jemputLng;

    String googleApiKey = "AIzaSyBz4fScPshi6uFe9-mF5_X8vLiOsQ2tBKg"; 
    PolylinePoints polylinePoints = PolylinePoints(apiKey: googleApiKey);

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
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: Stack(
        children: [
          _buildMapArea(),
          
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.only(top: 16, left: 20, right: 20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white.withOpacity(0.5), width: 1.5),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 5))],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: brandBlue.withOpacity(0.15), shape: BoxShape.circle),
                            child: Icon(
                              _currentStatus == 'perjalanan' ? Icons.electric_moped_rounded : Icons.radar_rounded, 
                              color: brandBlue, size: 28
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _currentStatus == 'perjalanan' ? 'Menuju Tujuan' : 'Driver Menuju Lokasimu', 
                                  style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _currentStatus == 'perjalanan' ? 'Estimasi tiba: 12 menit' : 'Estimasi tiba: 3 menit', 
                                  style: const TextStyle(color: Colors.black54, fontSize: 13, fontWeight: FontWeight.w600)
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: _buildDynamicBottomSheet(), 
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicBottomSheet() {
    Widget bottomSheetContent;
    
    if (_currentStatus == 'di_jemput') {
      bottomSheetContent = _DriverArrivedBottomSheet(dataOrder: _liveDataOrder, orderId: widget.orderId);
    } else if (_currentStatus == 'perjalanan') {
      bottomSheetContent = _InTransitBottomSheet(dataOrder: _liveDataOrder, orderId: widget.orderId);
    } else {
      bottomSheetContent = _DriverInfoBottomSheet(dataOrder: _liveDataOrder, orderId: widget.orderId);
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 30, offset: const Offset(0, -10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          bottomSheetContent, 
          if (_currentStatus != 'perjalanan') 
            Padding(
              padding: const EdgeInsets.only(bottom: 24, top: 0),
              child: TextButton.icon(
                onPressed: _tampilkanModalBatalkan,
                icon: const Icon(Icons.cancel_rounded, color: Colors.redAccent, size: 18),
                label: const Text('Batalkan Pesanan', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 15)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  backgroundColor: Colors.red.withOpacity(0.05),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
              ),
            )
        ],
      ),
    );
  }

  Widget _buildMapArea() {
    double jemputLat = _liveDataOrder['titik_jemput_lat'] ?? -6.3262;
    double jemputLng = _liveDataOrder['titik_jemput_lng'] ?? 108.3228;
    double tujuanLat = _liveDataOrder['titik_tujuan_lat'] ?? -6.3262;
    double tujuanLng = _liveDataOrder['titik_tujuan_lng'] ?? 108.3228;

    double finalDriverLat = _driverLat ?? jemputLat;
    double finalDriverLng = _driverLng ?? jemputLng;

    double endLat = (_currentStatus == 'perjalanan') ? tujuanLat : jemputLat;
    double endLng = (_currentStatus == 'perjalanan') ? tujuanLng : jemputLng;

    Set<Polyline> garisRute = {
      Polyline(
        polylineId: const PolylineId('rute_driver_ke_customer'),
        color: brandBlue, 
        width: 6,
        points: _routeCoordinates.isEmpty 
            ? [LatLng(finalDriverLat, finalDriverLng), LatLng(endLat, endLng)] 
            : _routeCoordinates,
        geodesic: true,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      )
    };

    return SizedBox(
      width: double.infinity,
      height: double.infinity,
      child: GoogleMap(
        polylines: garisRute, 
        padding: const EdgeInsets.only(bottom: 350, top: 100), 
        initialCameraPosition: CameraPosition(
          target: LatLng((endLat + finalDriverLat) / 2, (endLng + finalDriverLng) / 2),
          zoom: 16.0, 
        ),
        zoomControlsEnabled: false,
        myLocationEnabled: false,
        markers: {
          Marker(
            markerId: const MarkerId('titik_akhir'),
            position: LatLng(endLat, endLng),
            icon: BitmapDescriptor.defaultMarkerWithHue((_currentStatus == 'perjalanan') ? BitmapDescriptor.hueRed : BitmapDescriptor.hueBlue),
            infoWindow: InfoWindow(title: (_currentStatus == 'perjalanan') ? 'Titik Tujuan' : 'Titik Jemput')
          ),
          
          Marker(
            markerId: const MarkerId('driver_otw'),
            position: LatLng(finalDriverLat, finalDriverLng),
            icon: _ikonMotorCustom ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange), 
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
  const _DriverInfoBottomSheet({required this.dataOrder, required this.orderId});
  @override
  Widget build(BuildContext context) {
    return _BaseBottomSheet(title: 'Yey! Driver Ditemukan', subtitle: 'Siap-siap, abangnya otw!', titleColor: const Color(0xFF0085FF), dataOrder: dataOrder, orderId: orderId);
  }
}

class _DriverArrivedBottomSheet extends StatelessWidget {
  final Map<String, dynamic> dataOrder;
  final String orderId;
  const _DriverArrivedBottomSheet({required this.dataOrder, required this.orderId});
  @override
  Widget build(BuildContext context) {
    return _BaseBottomSheet(title: 'Driver Sudah Tiba!', subtitle: 'Cuss temui abangnya', titleColor: Colors.green.shade600, dataOrder: dataOrder, orderId: orderId);
  }
}

class _InTransitBottomSheet extends StatelessWidget {
  final Map<String, dynamic> dataOrder;
  final String orderId;
  const _InTransitBottomSheet({required this.dataOrder, required this.orderId});
  @override
  Widget build(BuildContext context) {
    return _BaseBottomSheet(title: 'Dalam Perjalanan', subtitle: 'Pegang helm yang kenceng!', titleColor: Colors.orange.shade600, dataOrder: dataOrder, orderId: orderId);
  }
}

class _BaseBottomSheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color titleColor;
  final Map<String, dynamic> dataOrder;
  final String orderId;

  const _BaseBottomSheet({
    required this.title,
    required this.subtitle,
    required this.titleColor,
    required this.dataOrder,
    required this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    String platNomor = dataOrder['plat_nomor'] ?? 'Menunggu Info';
    String namaDriver = dataOrder['nama_driver'] ?? 'Mencari Info...';
    String kendaraan = dataOrder['kendaraan_driver'] ?? 'Kendaraan Standar';
    String fotoUrl = dataOrder['foto_driver'] ?? '';
    String idDriver = dataOrder['id_driver'] ?? ''; // Tarik id_driver buat query

    return Container(
      padding: const EdgeInsets.only(top: 16, left: 24, right: 24, bottom: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 48, height: 5, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10))),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded( 
                child: Column( 
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [ 
                    Text(title, style: TextStyle(color: titleColor, fontWeight: FontWeight.bold, fontSize: 14)), 
                    const SizedBox(height: 4),
                    Text(subtitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: Colors.black87)),
                  ],
                ),
              ),
              const SizedBox(width: 16), 
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade200)),
                child: Text(platNomor, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.black87)),
              ),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider(thickness: 1, color: Color(0xFFE2E8F0))),
          
          Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 60, width: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle, color: Colors.grey.shade100, border: Border.all(color: const Color(0xFF0085FF).withOpacity(0.3), width: 2.5),
                  image: fotoUrl.isNotEmpty ? DecorationImage(image: NetworkImage(fotoUrl), fit: BoxFit.cover) : null,
                ),
                child: fotoUrl.isEmpty ? const Icon(Icons.person, size: 30, color: Colors.grey) : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(namaDriver, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                    const SizedBox(height: 4),
                    Text(kendaraan, style: const TextStyle(color: Color(0xFF64748B), fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    
                    // 👇 STREAMBUILDER RATING REAL-TIME DRIVER 👇
                    StreamBuilder<DocumentSnapshot>(
                      stream: idDriver.isNotEmpty 
                          ? FirebaseFirestore.instance.collection('active_drivers').doc(idDriver).snapshots() 
                          : null,
                      builder: (context, snapshot) {
                        String ratingTeks = 'Baru';
                        String ulasanTeks = '0 ulasan';

                        if (snapshot.hasData && snapshot.data!.exists) {
                          var driverData = snapshot.data!.data() as Map<String, dynamic>;
                          int totalBintang = driverData['total_bintang'] ?? 0;
                          int jumlahUlasan = driverData['jumlah_ulasan'] ?? 0;

                          if (jumlahUlasan > 0) {
                            double avg = totalBintang / jumlahUlasan;
                            ratingTeks = avg.toStringAsFixed(1);
                            ulasanTeks = '$jumlahUlasan ulasan';
                          }
                        }

                        return Row(
                          children: [
                            const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                            const SizedBox(width: 4),
                            Text(ratingTeks, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text(' ($ulasanTeks)', style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.w500)),
                          ],
                        );
                      }
                    ),
                    // 👆 SAMPAI SINI 👆
                    
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ChatDriverView(orderId: orderId, driverName: namaDriver))),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(color: const Color(0xFF0085FF).withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_rounded, color: Color(0xFF0085FF), size: 20),
                        SizedBox(width: 8),
                        Text('Chat', style: TextStyle(color: Color(0xFF0085FF), fontWeight: FontWeight.bold, fontSize: 15)),
                      ],
                    )
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: InkWell(
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Memanggil Driver...'))),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]), 
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.green.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))]
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text('Telepon', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                      ],
                    )
                  ),
                ),
              ),
            ],
          ),
        ],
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pilih alasan pembatalan dulu!')));
      return;
    }

    String alasanFinal = _alasanTerpilih == 'Lainnya' ? _alasanLainController.text.trim() : _alasanTerpilih!;
    if (alasanFinal.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Alasan lainnya tidak boleh kosong!')));
      return;
    }

    setState(() => _isCancelling = true);
    try {
      var orderDoc = await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).get();
      
      if (orderDoc.exists) {
        var dataOrder = orderDoc.data()!;
        
        if (dataOrder['metode_pembayaran'] == 'SuperPay') {
          String idCustomer = dataOrder['id_customer'];
          int hargaDikembalikan = dataOrder['harga'] ?? 0;
          
          await FirebaseFirestore.instance.collection('customers').doc(idCustomer).update({
            'saldo': FieldValue.increment(hargaDikembalikan), 
          });
        }
      }

      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'status': 'dibatalkan',
        'alasan_batal': alasanFinal, 
      });

      if (mounted) {
        Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) => const MainNavigationScreen()), (route) => false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Pesanan dibatalkan. Saldo SuperPay dikembalikan.'), 
          backgroundColor: Colors.orange
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal membatalkan: $e')));
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Batalkan Pesanan', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.redAccent)),
            const SizedBox(height: 8),
            const Text('Tolong beritahu kami alasan kamu membatalkan pesanan ini:', style: TextStyle(color: Colors.black54, fontSize: 14)),
            const SizedBox(height: 20),
            
            ..._daftarAlasan.map((alasan) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
              child: RadioListTile<String>(
                title: Text(alasan, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                value: alasan,
                groupValue: _alasanTerpilih,
                activeColor: Colors.redAccent,
                onChanged: (val) { setState(() => _alasanTerpilih = val); },
              ),
            )),

            if (_alasanTerpilih == 'Lainnya') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _alasanLainController,
                decoration: InputDecoration(
                  hintText: 'Ketik alasanmu di sini...',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
            ],

            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity, height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                onPressed: _isCancelling ? null : _prosesBatalkan,
                child: _isCancelling 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                    : const Text('Konfirmasi Batal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            )
          ],
        ),
      ),
    );
  }
}