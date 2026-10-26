import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'driver_found_view.dart'; 

class FindingDriverView extends StatefulWidget {
  const FindingDriverView({super.key});

  @override
  State<FindingDriverView> createState() => _FindingDriverViewState();
}

class _FindingDriverViewState extends State<FindingDriverView> {
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<QuerySnapshot>? _orderSubscription;
  bool _sudahPindahHalaman = false;
  String? _activeOrderId;

  @override
  void initState() {
    super.initState();
    _initNotification();
    _pantauStatusOrderan(); // <-- Mulai memantau database begitu halaman dibuka
  }

  @override
  void dispose() {
    _orderSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initNotification() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
    );

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  Future<void> _tampilkanNotifikasiDriver(String namaDriver) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'sahabatku_order_channel',
      'Status Order Sahabatku',
      channelDescription: 'Notifikasi saat driver menerima orderan',
      importance: Importance.max,
      priority: Priority.high,
    );
    const NotificationDetails notificationDetails =
        NotificationDetails(android: androidDetails);

    await flutterLocalNotificationsPlugin.show(
      id: 1,
      title: 'Yey! Driver Ditemukan 🛵',
      body: '$namaDriver sedang menuju ke lokasi jemput kamu.',
      notificationDetails: notificationDetails,
    );
  }

  // FUNGSI SUPER AMAN: Tanpa filter status dari Firestore
  void _pantauStatusOrderan() {
    // Memastikan fallback 'cust_123' sama persis seperti di home_view.dart milikmu
    String uid = FirebaseAuth.instance.currentUser?.uid ?? 'cust_123';

    // KITA HANYA MENCARI BERDASARKAN ID CUSTOMER (Bebas blokir Index Firestore)
    _orderSubscription = FirebaseFirestore.instance
        .collection('orders')
        .where('id_customer', isEqualTo: uid)
        .snapshots()
        .listen((snapshot) {
      if (_sudahPindahHalaman || !mounted) return;

      for (var doc in snapshot.docs) {
        var data = doc.data();
        String status = (data['status'] ?? '').toString().toLowerCase();

        // LOGIKA PENGECEKAN: Kalau status orderannya masuk ke tahap setelah mencari_driver
        if (status == 'diterima' || 
            status == 'di_jemput' || 
            status == 'menuju_jemput' || 
            status == 'perjalanan' || 
            status == 'menuju_lokasi') {
          
          _activeOrderId = doc.id;
          _sudahPindahHalaman = true; // Kunci biar gak pindah double
          _orderSubscription?.cancel(); // Matikan radar

          String namaDriver = data['nama_driver'] ?? 'Mitra Sahabatku';
          _tampilkanNotifikasiDriver(namaDriver);

          // Pindah langsung ke halaman Driver Found
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DriverFoundView(
                dataOrder: data,
                orderId: doc.id,
              ),
            ),
          );
          break; // Stop perulangan
        } else if (status == 'mencari_driver') {
          // Simpan id orderan aktif buat fitur batalkan pesanan
          _activeOrderId = doc.id;
        }
      }
    });
  }

  Future<void> _batalkanOrderan() async {
    try {
      if (_activeOrderId != null) {
        await FirebaseFirestore.instance
            .collection('orders')
            .doc(_activeOrderId)
            .update({'status': 'dibatalkan'});
      }
    } catch (_) {}
    if (mounted) Navigator.pop(context); // Kembali ke beranda
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const GoogleMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(-6.3262, 108.3228),
              zoom: 15.0,
            ),
            zoomControlsEnabled: false,
          ),
          Container(
            color: Colors.black.withOpacity(0.6),
            width: double.infinity,
            height: double.infinity,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const CircularProgressIndicator(
                    color: Colors.green,
                    strokeWidth: 4,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Mencari Driver di Sekitarmu...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Mohon tunggu sebentar ya',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 40),
                TextButton.icon(
                  onPressed: _batalkanOrderan,
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  label: const Text(
                    'Batalkan Pesanan',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.redAccent.withOpacity(0.85),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}