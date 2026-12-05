import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'splash_screen.dart';
import 'home_view.dart';
import 'profile_view.dart';
import 'orders_view.dart';
import 'chat_view.dart';
import 'maintenance_view.dart';
import 'top_up_success_view.dart';
import 'customer_login_view.dart';

// KUNCI GLOBAL: Untuk memunculkan Dialog dari background process
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

const AndroidNotificationChannel _highChannel = AndroidNotificationChannel(
  'sahabatku_high_channel',
  'Notifikasi Promo & Order Sahabatku',
  description: 'Saluran notifikasi penting dan promo Sahabatku Delivery',
  importance: Importance.max,
  playSound: true,
);

Future<void> _showRichLocalNotification(RemoteMessage message) async {
  final RemoteNotification? notification = message.notification;
  final String title =
      notification?.title ?? message.data['title']?.toString() ?? '';
  final String body =
      notification?.body ?? message.data['body']?.toString() ?? '';
  if (title.isEmpty && body.isEmpty) return;

  final String imageUrl = (notification?.android?.imageUrl ??
          message.data['image_url'] ??
          message.data['imageUrl'] ??
          '')
      .toString()
      .trim();

  BigPictureStyleInformation? bigPictureStyle;
  ByteArrayAndroidBitmap? largeBitmap;

  if (imageUrl.isNotEmpty) {
    try {
      final http.Response response = await http
          .get(Uri.parse(imageUrl))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        largeBitmap = ByteArrayAndroidBitmap(response.bodyBytes);
        bigPictureStyle = BigPictureStyleInformation(
          largeBitmap,
          largeIcon: largeBitmap,
          contentTitle: title,
          summaryText: body,
          htmlFormatContentTitle: true,
          htmlFormatSummaryText: true,
        );
      }
    } catch (e) {
      debugPrint("Gagal unduh gambar push notification: $e");
    }
  }

  final int idNotif = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
    _highChannel.id,
    _highChannel.name,
    channelDescription: _highChannel.description,
    importance: Importance.max,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
    playSound: true,
    largeIcon: largeBitmap,
    styleInformation: bigPictureStyle,
  );

  await flutterLocalNotificationsPlugin.show(
    id: idNotif,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(android: androidDetails),
  );
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (message.notification == null && message.data.isNotEmpty) {
    await _showRichLocalNotification(message);
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (Platform.isAndroid) {
    final GoogleMapsFlutterPlatform mapsImplementation =
        GoogleMapsFlutterPlatform.instance;
    if (mapsImplementation is GoogleMapsFlutterAndroid) {
      mapsImplementation.useAndroidViewSurface = true;
    }
  }

  FirebaseMessaging messaging = FirebaseMessaging.instance;

  await messaging.requestPermission(
    alert: true,
    announcement: false,
    badge: true,
    carPlay: false,
    criticalAlert: false,
    provisional: false,
    sound: true,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_highChannel);

  var androidInit = const AndroidInitializationSettings('@mipmap/ic_launcher');
  var initSettings = InitializationSettings(android: androidInit);
  await flutterLocalNotificationsPlugin.initialize(
    settings: initSettings,
    onDidReceiveNotificationResponse: (NotificationResponse details) async {},
  );

  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  await FirebaseMessaging.instance.subscribeToTopic('customers');
  await FirebaseMessaging.instance.subscribeToTopic('all');

  FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
    await _showRichLocalNotification(message);
  });

  bool isSessionDialogShowing = false;

  FirebaseAuth.instance.authStateChanges().listen((User? user) async {
    if (user != null) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      
      // 1. Simpan FCM Token
      String? fcmToken = await messaging.getToken();
      if (fcmToken != null) {
        await FirebaseFirestore.instance
            .collection('customers')
            .doc(user.uid)
            .set({'fcmToken': fcmToken}, SetOptions(merge: true));
      }
      messaging.onTokenRefresh.listen((newToken) async {
        await FirebaseFirestore.instance
            .collection('customers')
            .doc(user.uid)
            .set({'fcmToken': newToken}, SetOptions(merge: true));
      });

      // 2. LIVE LISTENER: Pantau Single Device Login (Auto-Logout)
      FirebaseFirestore.instance
          .collection('customers')
          .doc(user.uid)
          .snapshots()
          .listen((doc) async {
        if (doc.exists && !isSessionDialogShowing) {
          String? localSession = prefs.getString('session_token');
          String? serverSession = doc.data()?['session_token'];
          
          // Jika token server berbeda dengan HP ini (karena login di HP baru)
          if (serverSession != null &&
              localSession != null &&
              serverSession != localSession) {
            
            isSessionDialogShowing = true;

            // Jika aplikasi sedang terbuka di layar
            if (navigatorKey.currentContext != null) {
              showDialog(
                context: navigatorKey.currentContext!,
                barrierDismissible: false, // Wajib tekan tombol agar tertutup
                builder: (BuildContext dialogContext) {
                  return Dialog(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    backgroundColor: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFF1F2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.phonelink_erase_rounded,
                              color: Color(0xFFE11D48),
                              size: 38,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Sesi Telah Berakhir',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Akun Anda telah masuk di perangkat baru. Untuk keamanan, sesi di perangkat ini diakhiri secara otomatis.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0085FF),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () async {
                                // 1. Hapus token di memori internal
                                await prefs.remove('session_token');
                                // 2. Logout Firebase
                                await FirebaseAuth.instance.signOut();
                                // 3. Tutup dialog & paksa pindah ke halaman Login
                                if (navigatorKey.currentContext != null) {
                                  Navigator.pushAndRemoveUntil(
                                    navigatorKey.currentContext!,
                                    MaterialPageRoute(
                                      builder: (context) => const CustomerLoginView(),
                                    ),
                                    (route) => false,
                                  );
                                }
                                isSessionDialogShowing = false;
                              },
                              child: const Text(
                                'Login Kembali',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            } else {
              // Fallback jika context null (misal sedang di background)
              await prefs.remove('session_token');
              await FirebaseAuth.instance.signOut();
              isSessionDialogShowing = false;
            }
          }
        }
      });
    }
  });

  // =========================================================
  // PENANGKAP ERROR (MENCEGAH BLANK SCREEN ABU-ABU DI RELEASE)
  // =========================================================
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color(0xFF8B0000), // Background merah gelap
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 50),
        child: SingleChildScrollView(
          child: Text(
            'TANGKAP ERROR:\n${details.exceptionAsString()}\n\nStacktrace:\n${details.stack}',
            style: const TextStyle(
              color: Colors.yellow,
              fontSize: 11,
              fontWeight: FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  };

  runApp(const SuperApp());
}

class SuperApp extends StatelessWidget {
  const SuperApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey, // WAJIB DIKAITKAN KE SINI
      title: 'Sahabatku Delivery',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
      ),
      routes: {
        '/success': (context) => const TopUpSuccessView(nominal: 0),
        '/app/success': (context) => const TopUpSuccessView(nominal: 0),
      },
      home: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('settings')
            .doc('app_status')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(backgroundColor: Colors.white);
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

          return const SplashScreen();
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
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('app_status')
          .get();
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
                          height: 300,
                          width: 300,
                          color: Colors.white,
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 24,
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
    } catch (_) {}
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomeView(),
      OrdersView(userId: _currentUid, isDriverApp: false),
      const ChatView(),
      const ProfileView(),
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
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'Aktivitas',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline),
            activeIcon: Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}