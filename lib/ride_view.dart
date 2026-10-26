import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'location_picker_view.dart';
import 'finding_driver_view.dart';
import 'dart:async';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:geolocator/geolocator.dart'; 
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'driver_found_view.dart';

class RideView extends StatefulWidget {
  const RideView({super.key});

  @override
  State<RideView> createState() => _RideViewState();
}

class _RideViewState extends State<RideView> {
  final Completer<GoogleMapController> _mapController = Completer();
  
  // Karena Super Mobil dihapus, pilihan layanannya sekarang cuma 1 (index 0)
  int _selectedRide = 0;
  String _pickupLocation = 'Pilih lokasi jemput...';
  String _destinationLocation = 'Pilih tujuan...';
  String _paymentMethod = 'SahabatPay'; // Disesuaikan dengan ekosistem Sahabatku

  int _priceMotor = 0;
  String _distanceText = '';
  String _durationText = '';

  int _currentSaldo = 0; 

  LatLng? _pickupLatLng;
  LatLng? _destLatLng;

  final Set<Polyline> _polylines = {};
  final Set<Marker> _markers = {};

  // Warna Utama Sahabatku Delivery
  final Color brandBlue = const Color(0xFF0085FF);

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(-6.3262, 108.3228),
    zoom: 15.0,
  );

  @override
  void initState() {
    super.initState();
    _getUserCurrentLocation(); 
    _fetchSaldoCustomer(); 
  }

  Future<void> _fetchSaldoCustomer() async {
    String userId = FirebaseAuth.instance.currentUser?.uid ?? 'cust_123';
    try {
      var doc = await FirebaseFirestore.instance.collection('customers').doc(userId).get();
      if (doc.exists && mounted) {
        setState(() {
          _currentSaldo = doc.data()?['saldo'] ?? 0;
        });
      }
    } catch (e) {
      debugPrint("Gagal tarik saldo: $e");
    }
  }

  Future<void> _getUserCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position position = await Geolocator.getCurrentPosition();
    
    final GoogleMapController controller = await _mapController.future;
    controller.animateCamera(CameraUpdate.newLatLngZoom(
      LatLng(position.latitude, position.longitude), 16.0
    ));
  }

  void _drawRouteOnMap() async {
    if (_pickupLatLng != null && _destLatLng != null) {
      
      String googleApiKey = "AIzaSyBz4fScPshi6uFe9-mF5_X8vLiOsQ2tBKg"; 
      PolylinePoints polylinePoints = PolylinePoints(apiKey: googleApiKey);

      PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
        request: PolylineRequest(
          origin: PointLatLng(_pickupLatLng!.latitude, _pickupLatLng!.longitude),
          destination: PointLatLng(_destLatLng!.latitude, _destLatLng!.longitude),
          mode: TravelMode.driving, 
        ),
      );

      if (result.points.isNotEmpty) {
        List<LatLng> polylineCoordinates = [];
        double totalDistanceMeters = 0.0; 

        for (int i = 0; i < result.points.length; i++) {
          polylineCoordinates.add(LatLng(result.points[i].latitude, result.points[i].longitude));
          
          if (i < result.points.length - 1) {
            totalDistanceMeters += Geolocator.distanceBetween(
              result.points[i].latitude, result.points[i].longitude,
              result.points[i+1].latitude, result.points[i+1].longitude,
            );
          }
        }

        double totalKm = totalDistanceMeters / 1000;

        int tarifMinimal = 9000;
        int batasJarakMinimal = 4;
        int tarifPerKmSelanjutnya = 2000;
        int biayaAdmin = 1000;
        int jarakMaksimal = 25;

        try {
          var doc = await FirebaseFirestore.instance.collection('system_settings').doc('rates').get();
          if (doc.exists) {
            var data = doc.data()!;
            tarifMinimal = data['tarif_minimal'] ?? 9000;
            batasJarakMinimal = data['jarak_minimal_km'] ?? 4;
            tarifPerKmSelanjutnya = data['tarif_per_km_selanjutnya'] ?? 2000;
            biayaAdmin = data['biaya_jasa_aplikasi'] ?? 1000;
            jarakMaksimal = data['jarak_maksimal_km'] ?? 25;
          }
        } catch (e) {
          debugPrint("Gagal ambil tarif admin, pake harga default.");
        }

        if (totalKm > jarakMaksimal) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Jarak terlalu jauh! Maksimal pengantaran $jarakMaksimal KM.'), backgroundColor: Colors.red));
          }
          return; 
        }

        int priceMotor = 0; 
        if (totalKm <= batasJarakMinimal) {
          priceMotor = tarifMinimal + biayaAdmin;
        } else {
          double extraKm = totalKm - batasJarakMinimal;
          priceMotor = tarifMinimal + (extraKm * tarifPerKmSelanjutnya).round() + biayaAdmin;
        }

        priceMotor = (priceMotor / 500).round() * 500;

        int durationMins = (totalKm * 1.5).round();
        if (durationMins < 1) durationMins = 1; 

        setState(() {
          _priceMotor = priceMotor;
          _distanceText = '${totalKm.toStringAsFixed(1)} km';
          _durationText = '$durationMins mnt';

          _markers.clear();
          _polylines.clear();

          // Gunakan warna biru (brandBlue) sebagai penanda jemput
          _markers.add(Marker(markerId: const MarkerId('pickup'), position: _pickupLatLng!, icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure)));
          _markers.add(Marker(markerId: const MarkerId('dest'), position: _destLatLng!, icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed)));

          _polylines.add(
            Polyline(
              polylineId: const PolylineId('route_1'),
              color: brandBlue, // Garis rute selaras dengan warna tema
              width: 5,
              points: polylineCoordinates, 
              jointType: JointType.round,
            ),
          );
        });

        final GoogleMapController controller = await _mapController.future;
        controller.animateCamera(CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(
              _pickupLatLng!.latitude < _destLatLng!.latitude ? _pickupLatLng!.latitude : _destLatLng!.latitude,
              _pickupLatLng!.longitude < _destLatLng!.longitude ? _pickupLatLng!.longitude : _destLatLng!.longitude,
            ),
            northeast: LatLng(
              _pickupLatLng!.latitude > _destLatLng!.latitude ? _pickupLatLng!.latitude : _destLatLng!.latitude,
              _pickupLatLng!.longitude > _destLatLng!.longitude ? _pickupLatLng!.longitude : _destLatLng!.longitude,
            ),
          ),
          100.0,
        ));
      } 
    } 
  } 

  void _showPaymentBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Pilih Metode Pembayaran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              ListTile(
                leading: Icon(Icons.account_balance_wallet, color: brandBlue),
                title: const Text('SahabatPay'),
                subtitle: Text('Saldo: ${_formatRupiah(_currentSaldo)}'),
                trailing: _paymentMethod == 'SahabatPay' ? Icon(Icons.check_circle, color: brandBlue) : null,
                onTap: () {
                  setState(() => _paymentMethod = 'SahabatPay');
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.money, color: Colors.green),
                title: const Text('Tunai (Cash)'),
                trailing: _paymentMethod == 'Tunai' ? Icon(Icons.check_circle, color: brandBlue) : null,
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
    int hargaFinal = _priceMotor; // Hanya ada 1 layanan sekarang
    
    String namaCustomerAsli = 'Pelanggan'; 

    try {
      var userDoc = await FirebaseFirestore.instance.collection('customers').doc(userId).get();
      if (userDoc.exists) {
        namaCustomerAsli = userDoc.data()?['nama'] ?? 'Pelanggan';
        
        if (_paymentMethod == 'SahabatPay') {
          int saldoSekarang = userDoc.data()?['saldo'] ?? 0;
          
          if (saldoSekarang < hargaFinal) {
             ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
               content: Text('Saldo SahabatPay tidak mencukupi! Silakan top-up atau ganti Tunai.'),
               backgroundColor: Colors.red,
             ));
             return; 
          }

          await FirebaseFirestore.instance.collection('customers').doc(userId).update({
            'saldo': FieldValue.increment(-hargaFinal), 
          });
          
          setState(() {
            _currentSaldo -= hargaFinal;
          });
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengecek data akun: $e')));
      return;
    }

    Navigator.push(context, MaterialPageRoute(builder: (context) => const FindingDriverView()));

    try {
      DocumentReference orderRef = await FirebaseFirestore.instance.collection('orders').add({
        'id_customer': userId,
        'nama_customer': namaCustomerAsli,  
        'lokasi_jemput': _pickupLocation,
        'lokasi_tujuan': _destinationLocation,
        'titik_jemput_lat': _pickupLatLng?.latitude,
        'titik_jemput_lng': _pickupLatLng?.longitude,
        'titik_tujuan_lat': _destLatLng?.latitude,
        'titik_tujuan_lng': _destLatLng?.longitude,
        'harga': hargaFinal, 
        'metode_pembayaran': _paymentMethod, 
        'status': 'mencari_driver',
        'layanan': 'Sahabat Ride', // Penyesuaian ke nama layanan proposal 
        'jarak_tempuh': _distanceText,
        'waktu_pesan': FieldValue.serverTimestamp(),
      });

      orderRef.snapshots().listen((snapshot) {
        if (snapshot.exists) {
          var data = snapshot.data() as Map<String, dynamic>;
          // Pemantauan pindah halaman juga sudah disesuaikan agar sama persis seperti finding_driver_view
          String status = (data['status'] ?? '').toString().toLowerCase();
          
          if (status == 'diterima' || status == 'di_jemput' || status == 'menuju_jemput' || status == 'perjalanan') {
             if (!mounted) return; 
             Navigator.pop(context); 

             Navigator.pushReplacement(
               context, 
               MaterialPageRoute(
                 builder: (context) => DriverFoundView(
                  dataOrder: data,
                  orderId: snapshot.id, 
                ),
               )
             );
          }
        }
      });

    } catch (e) {
      Navigator.pop(context); 
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal pesen: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.red));
    }
  }      

  @override
  Widget build(BuildContext context) {
    bool isLocationReady = _pickupLocation != 'Pilih lokasi jemput...' && _destinationLocation != 'Pilih tujuan...';

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: _initialPosition,
            zoomControlsEnabled: false,
            myLocationEnabled: true, 
            myLocationButtonEnabled: false,
            polylines: _polylines,
            markers: _markers,
            onMapCreated: (GoogleMapController controller) {
              _mapController.complete(controller);
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: CircleAvatar(
                backgroundColor: Colors.white,
                radius: 24,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.black87),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.45,
            minChildSize: 0.15,
            maxChildSize: 0.85,
            builder: (BuildContext context, ScrollController scrollController) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 15, spreadRadius: 5)],
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40, height: 5,
                        margin: const EdgeInsets.only(bottom: 20, top: 10),
                        decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)),
                      ),
                      _buildLocationInputs(),
                      if (isLocationReady) ...[
                        const SizedBox(height: 24),
                        _buildRideOptions(),
                        const SizedBox(height: 16),
                        _buildPromoField(), 
                        const SizedBox(height: 24),
                        _buildPaymentRow(),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity, height: 54,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: brandBlue, // Tombol pakai warna Sahabatku
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              elevation: 0,
                            ),
                            onPressed: _kirimPesananKeDriver,
                            child: const Text('Pesan Sahabat Ride', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ] else ...[
                        const SizedBox(height: 30),
                        const Text('Silakan pilih lokasi jemput dan tujuan terlebih dahulu.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 10),
                      ]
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () async {
              final result = await Navigator.push(context, MaterialPageRoute(builder: (context) => const LocationPickerView(title: 'Lokasi Jemput')));
              if (result != null) {
                setState(() {
                  _pickupLocation = result['name']; 
                  _pickupLatLng = result['latLng']; 
                });
                _drawRouteOnMap();
              }
            },
            child: Row(
              children: [
                Icon(Icons.my_location, color: brandBlue, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Lokasi Jemput', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 2),
                      Text(_pickupLocation, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 9), child: Divider(height: 24, thickness: 1)),
          InkWell(
            onTap: () async {
              final result = await Navigator.push(context, MaterialPageRoute(builder: (context) => const LocationPickerView(title: 'Tujuan')));
              if (result != null) {
                setState(() {
                  _destinationLocation = result['name']; 
                  _destLatLng = result['latLng']; 
                });
                _drawRouteOnMap();
              }
            },
            child: Row(
              children: [
                const Icon(Icons.location_on, color: Colors.red, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tujuan', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 2),
                      Text(_destinationLocation, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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

  Widget _buildRideOptions() {
    // Karena opsi mobil dihapus, kita hanya menampilkan 1 kartu
    return Column(
      children: [
        _rideOptionCard(
          index: 0, 
          title: 'Sahabat Ride', 
          distance: _distanceText.isEmpty ? '-' : _distanceText, 
          time: _durationText.isEmpty ? '-' : _durationText, 
          price: _priceMotor == 0 ? '-' : _formatRupiah(_priceMotor), 
          imageAsset: 'assets/rideicon.png' // Menggunakan gambar aset
        ),
      ],
    );
  }

  Widget _rideOptionCard({required int index, required String title, required String distance, required String time, required String price, required String imageAsset}) {
    // Karena hanya ada 1 layanan, isSelected selalu bernilai true (terpilih otomatis)
    bool isSelected = _selectedRide == index;   
    return GestureDetector(
      onTap: () => setState(() => _selectedRide = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? brandBlue.withOpacity(0.05) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? brandBlue : Colors.grey.shade300, width: isSelected ? 2 : 1),
        ),
        child: Row(
          children: [
            // Memanggil gambar aset alih-alih ikon bawaan
            Image.asset(imageAsset, width: 40, height: 40, fit: BoxFit.contain),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.person, size: 14, color: Colors.grey),
                      const Text(' 1', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(width: 8),
                      Text('• $distance', style: const TextStyle(fontSize: 12, color: Colors.grey)), 
                      const SizedBox(width: 8),
                      Text('• $time', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
            ),
            Text(price, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildPromoField() {
    return InkWell(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fitur promo sedang dalam pengembangan.'))
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.orange[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.local_offer, color: Colors.orange[700], size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Makin hemat pakai promo!', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange[900], fontSize: 14)),
            ),
            Icon(Icons.chevron_right, color: Colors.orange[700]),
          ],
        ),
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
              decoration: BoxDecoration(color: _paymentMethod == 'Tunai' ? Colors.green[100] : brandBlue.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
              child: Icon(_paymentMethod == 'Tunai' ? Icons.money : Icons.account_balance_wallet, color: _paymentMethod == 'Tunai' ? Colors.green[700] : brandBlue, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_paymentMethod, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                if (_paymentMethod == 'SahabatPay')
                  Text('Saldo: ${_formatRupiah(_currentSaldo)}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ],
        ),
        TextButton(
          onPressed: _showPaymentBottomSheet,
          child: Text('Ganti', style: TextStyle(color: brandBlue, fontWeight: FontWeight.bold))
        ),
      ],
    );
  }
}