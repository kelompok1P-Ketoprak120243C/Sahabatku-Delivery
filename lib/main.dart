import 'dart:io';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart'; 
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'home_view.dart';
import 'profile_view.dart';
import 'customer_login_view.dart';
import 'orders_view.dart';
import 'chat_view.dart';
import 'maintenance_view.dart'; 
import 'top_up_success_view.dart'; 

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print("📩 Notif background masuk (Customer): ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (Platform.isAndroid) {
    final GoogleMapsFlutterPlatform mapsImplementation = GoogleMapsFlutterPlatform.instance;
    if (mapsImplementation is GoogleMapsFlutterAndroid) {
      mapsImplementation.useAndroidViewSurface = true; 
    }
  }

  FirebaseMessaging messaging = FirebaseMessaging.instance;
  
  // (Gue hapus variabel "settings =" di sini biar lu gak dapet garis kuning/warning lagi)
  await messaging.requestPermission(
    alert: true, announcement: false, badge: true, carPlay: false, criticalAlert: false, provisional: false, sound: true, 
  );

  var androidInit = const AndroidInitializationSettings('@mipmap/ic_launcher');
  var initSettings = InitializationSettings(android: androidInit);
  await flutterLocalNotificationsPlugin.initialize(settings: initSettings);

  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null && android != null) {
      int idNotif = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      var androidDetails = const AndroidNotificationDetails(
        'high_importance_channel', 'Notifikasi Penting Sahabatku',
        importance: Importance.max, priority: Priority.high, icon: '@mipmap/ic_launcher', playSound: true, 
      );
      flutterLocalNotificationsPlugin.show(
        id: idNotif, title: notification.title ?? 'Notifikasi Baru', body: notification.body ?? 'Ada pesan masuk',
        notificationDetails: NotificationDetails(android: androidDetails),
      );
    }
  });

  // 👇 INI DIA KODINGAN BARU BUAT NYIMPAN TOKEN CUSTOMER OTOMATIS 👇
  FirebaseAuth.instance.authStateChanges().listen((User? user) async {
    if (user != null) {
      // 1. Ambil "Alamat" (FCM Token) HP Customer ini
      String? fcmToken = await messaging.getToken();
      
      if (fcmToken != null) {
        // 2. Simpan ke Firestore di tabel 'customers'
        await FirebaseFirestore.instance.collection('customers').doc(user.uid).set({
          'fcmToken': fcmToken,
        }, SetOptions(merge: true));
        print("🚀 FCM Token Customer sukses diamankan ke database!");
      }

      // 3. Update otomatis kalau Token-nya direset sama Google
      messaging.onTokenRefresh.listen((newToken) async {
        await FirebaseFirestore.instance.collection('customers').doc(user.uid).set({
          'fcmToken': newToken,
        }, SetOptions(merge: true));
      });
    }
  });
  // 👆 BATAS AKHIR KODINGAN BARU 👆

  runApp(const SuperApp());
}

class SuperApp extends StatelessWidget {
  const SuperApp({super.key});

  Future<Widget> _checkLoginStatus() async {
    User? user = FirebaseAuth.instance.currentUser;
    
    // 👇 const DIHAPUS DI SINI 👇
    if (user == null) return CustomerLoginView(); 

    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? lastActiveStr = prefs.getString('last_active');
    DateTime now = DateTime.now();

    if (lastActiveStr != null) {
      DateTime lastActive = DateTime.parse(lastActiveStr);
      int bedaHari = now.difference(lastActive).inDays;
      if (bedaHari >= 7) {
        await FirebaseAuth.instance.signOut();
        // 👇 const DIHAPUS DI SINI 👇
        return CustomerLoginView(); 
      }
    }

    await prefs.setString('last_active', now.toIso8601String());
    return const MainNavigationScreen();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sahabatku Delivery',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue, scaffoldBackgroundColor: const Color(0xFFF8F9FA)),
      
      routes: {
        '/success': (context) => const TopUpSuccessView(),
        '/app/success': (context) => const TopUpSuccessView(),
      },

      home: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('settings').doc('app_status').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }

          bool isMaintenance = false;
          String bannerUrl = '';

          if (snapshot.hasData && snapshot.data!.exists) {
            var data = snapshot.data!.data() as Map<String, dynamic>;
            isMaintenance = data['is_maintenance'] ?? false;
            bannerUrl = data['maintenance_banner'] ?? '';
          }

          if (isMaintenance) {
            return MaintenanceView(bannerUrl: bannerUrl);
          }

          return FutureBuilder<Widget>(
            future: _checkLoginStatus(),
            builder: (context, snapshotAuth) {
              if (snapshotAuth.connectionState == ConnectionState.waiting) {
                return const Scaffold(body: Center(child: CircularProgressIndicator()));
              }
              // 👇 const DIHAPUS DI SINI 👇
              return snapshotAuth.data ?? CustomerLoginView(); 
            },
          );
        },
      ),
    );
  }
}

class MainNavigationScreen extends StatefulWidget { 
  const MainNavigationScreen({super.key}); 
  @override 
  State<MainNavigationScreen> createState() => _MainNavigationScreenState(); 
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;
  final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  
  bool _hasShownPopup = false; 

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cekPopupInfo();
    });
  }

  Future<void> _cekPopupInfo() async {
    if (_hasShownPopup) return; 

    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance.collection('settings').doc('app_status').get();
      if (doc.exists && doc.data() != null) {
        var data = doc.data() as Map<String, dynamic>;
        bool isPopupActive = data['is_popup_active'] ?? false;
        String popupUrl = data['popup_banner'] ?? '';

        if (isPopupActive && popupUrl.isNotEmpty && mounted) {
          _hasShownPopup = true; 
          
          showDialog(
            context: context,
            barrierDismissible: false, 
            builder: (context) => Dialog(
              backgroundColor: Colors.transparent, 
              insetPadding: const EdgeInsets.all(20),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.network(
                      popupUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return Container(
                          height: 300, width: 300, color: Colors.white,
                          child: const Center(child: CircularProgressIndicator()),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 0, right: 0,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), shape: BoxShape.circle),
                        child: const Icon(Icons.close, color: Colors.white, size: 24),
                      ),
                    ),
                  )
                ],
              ),
            ),
          );
        }
      }
    } catch (e) {
      print("Gagal cek popup: $e");
    }
  }

  void _onItemTapped(int index) { 
    setState(() { _selectedIndex = index; }); 
  }

  @override 
  Widget build(BuildContext context) {
    final List<Widget> pages = [ 
      // 👇 const DIHAPUS DI SINI 👇
      HomeView(), 
      OrdersView(userId: _currentUid, isDriverApp: false), 
      const ChatView(), 
      const ProfileView() 
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed, 
        currentIndex: _selectedIndex, 
        onTap: _onItemTapped,
        selectedItemColor: const Color(0xFF0085FF), 
        unselectedItemColor: Colors.grey, 
        backgroundColor: Colors.white, 
        elevation: 8,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt_long_outlined), activeIcon: Icon(Icons.receipt_long), label: 'Aktivitas'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), activeIcon: Icon(Icons.chat_bubble), label: 'Chat'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}