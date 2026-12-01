import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shimmer/shimmer.dart';

import 'ride_view.dart';
import 'send_order_view.dart';
import 'finding_driver_view.dart';
import 'driver_found_view.dart';
import 'top_up_view.dart';
import 'sahabat_food_view.dart';
import 'search_view.dart';
import 'notification_view.dart';
import 'wallet_history_view.dart';
import 'promo_voucher_view.dart';

class HomeView extends StatefulWidget {
  final VoidCallback? onProfileTap;

  const HomeView({super.key, this.onProfileTap});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final Color _brandBlue = const Color(0xFF0085FF);
  final Color _softBlueBg = const Color(0xFFF0F7FF);
  final Color _bgGrey = const Color(0xFFF8FAFC);
  final Color _textDark = const Color(0xFF1E293B);
  final Color _textMuted = const Color(0xFF64748B);
  final Color _borderLight = const Color(0xFFE2E8F0);

  Stream<DocumentSnapshot>? _customerStream;
  Stream<QuerySnapshot>? _ordersStream;
  Stream<QuerySnapshot>? _bannersStream;

  final PageController _bannerController = PageController();
  final ValueNotifier<int> _bannerIndexNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _searchHintIndexNotifier = ValueNotifier<int>(0);

  Timer? _bannerTimer;
  Timer? _searchHintTimer;
  int _activeBannerCount = 3;

  // Daftar kalimat animasi pada Search Bar atas
  final List<String> _animatedSearchHints = const [
    'Mau berangkat ke Polindra hari ini?',
    'Cari tujuan ke Stasiun Jatibarang...',
    'Kirim paket instan pakai Sahabat Send...',
    'Lagi lapar? Cari kuliner UMKM terdekat...',
    'Ketik nama jalan, tempat, atau tujuanmu...',
  ];

  final List _defaultBanners = [
    {
      'tag': 'INFO SAHABATKU',
      'title': 'Hemat Lebih Banyak\nPakai SahabatPay!',
      'subtitle': 'Nikmati perjalanan & kirim paket praktis tanpa uang tunai',
      'image_url':
          'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?auto=format&fit=crop&w=1200&q=80',
      'show_text': true,
    },
    {
      'tag': 'SAHABAT SEND',
      'title': 'Kirim Paket Instan\nMulai Rp 12.000',
      'subtitle': 'Dilengkapi bukti foto jemput (POP) & serah terima (POD)',
      'image_url':
          'https://images.unsplash.com/photo-1586528116311-ad8dd3c8310d?auto=format&fit=crop&w=1200&q=80',
      'show_text': true,
    },
    {
      'tag': 'KULINER LOKAL',
      'title': 'Pesan Jajanan Favorit\nLangsung Diantar',
      'subtitle': 'Dukung UMKM lokal Jatibarang & Indramayu sekitarnya',
      'image_url':
          'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=1200&q=80',
      'show_text': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    _initStreams();
    _cekOrderanGantung();
    _startAutoSlideBanner();
    _startSearchHintAnimation();
  }

  void _initStreams() {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isNotEmpty) {
      _customerStream = FirebaseFirestore.instance
          .collection('customers')
          .doc(uid)
          .snapshots();
    }
    _ordersStream = FirebaseFirestore.instance.collection('orders').snapshots();
    _bannersStream =
        FirebaseFirestore.instance.collection('banners').snapshots();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _searchHintTimer?.cancel();
    _bannerController.dispose();
    _bannerIndexNotifier.dispose();
    _searchHintIndexNotifier.dispose();
    super.dispose();
  }

  void _startAutoSlideBanner() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_bannerController.hasClients || _activeBannerCount <= 1) return;
      final int nextPage =
          (_bannerIndexNotifier.value + 1) % _activeBannerCount;
      _bannerController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOut,
      );
    });
  }

  void _startSearchHintAnimation() {
    _searchHintTimer = Timer.periodic(const Duration( milliseconds: 3200), (_) {
      _searchHintIndexNotifier.value =
          (_searchHintIndexNotifier.value + 1) % _animatedSearchHints.length;
    });
  }

  void _bukaHalamanProfil() {
    if (widget.onProfileTap != null) {
      widget.onProfileTap!();
      return;
    }

    BottomNavigationBar? foundNavBar;
    void searchNavBar(Element el) {
      if (el.widget is BottomNavigationBar) {
        foundNavBar = el.widget as BottomNavigationBar;
        return;
      }
      el.visitChildren(searchNavBar);
    }

    context.visitAncestorElements((ancestor) {
      if (ancestor.widget is Scaffold) {
        ancestor.visitChildren(searchNavBar);
        if (foundNavBar != null) return false;
      }
      return true;
    });

    if (foundNavBar != null && foundNavBar!.onTap != null) {
      foundNavBar!.onTap!(3);
    }
  }

  void _bukaHalamanOrderAktif(
    String orderId,
    Map<String, dynamic> data, {
    bool replace = false,
  }) {
    final String s = (data['status'] ?? '').toString().toLowerCase().trim();
    final bool isSearching =
        s == 'mencari_driver' || s == 'pending' || s.contains('cari');

    final Widget targetPage = isSearching
        ? const FindingDriverView()
        : DriverFoundView(dataOrder: data, orderId: orderId);

    if (replace) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => targetPage),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => targetPage),
      );
    }
  }

  Future<void> _cekOrderanGantung() async {
    try {
      String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (uid.isEmpty) return;

      var snapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where(
            'status',
            whereIn: [
              'mencari_driver',
              'diterima',
              'di_jemput',
              'menuju_jemput',
              'menuju_lokasi_jemput',
              'perjalanan',
              'dalam_perjalanan',
            ],
          )
          .get()
          .timeout(const Duration(seconds: 3));

      if (!mounted) return;

      final myDocs = snapshot.docs.where((d) {
        final m = d.data();
        final cId = (m['customer_id'] ?? m['id_customer'] ?? '').toString();
        return cId == uid;
      }).toList();

      if (myDocs.isNotEmpty) {
        myDocs.sort((a, b) {
          final tA = _extractDateTime(a.data());
          final tB = _extractDateTime(b.data());
          return tB.compareTo(tA);
        });
        var doc = myDocs.first;
        _bukaHalamanOrderAktif(doc.id, doc.data(), replace: true);
      }
    } catch (_) {}
  }

  DateTime _extractDateTime(Map<String, dynamic> data) {
    final dynamic rawTs =
        data['timestamp'] ?? data['waktu_pesan'] ?? data['created_at'];
    if (rawTs is Timestamp) return rawTs.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _extractService(Map<String, dynamic> data) {
    final raw = (data['service_type'] ??
            data['tipe_layanan'] ??
            data['jenis_layanan'] ??
            data['layanan'] ??
            'Ride')
        .toString()
        .toLowerCase();
    if (raw.contains('food') || raw.contains('makan')) return 'Food';
    if (raw.contains('send') || raw.contains('kirim') || raw.contains('paket')) {
      return 'Send';
    }
    return 'Ride';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      // TOP BAR: [ANIMATED SEARCH BAR] - [NOTIFIKASI] - [FOTO PROFIL]
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 68,
        titleSpacing: 16,
        title: Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const SearchView()),
                  );
                },
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _bgGrey,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: _borderLight),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: _brandBlue, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRect(
                          child: ValueListenableBuilder<int>(
                            valueListenable: _searchHintIndexNotifier,
                            builder: (context, hintIndex, _) {
                              final String currentHint =
                                  _animatedSearchHints[hintIndex];
                              return AnimatedSwitcher(
                                duration: const Duration(milliseconds: 420),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, animation) {
                                  final offsetAnimation = Tween<Offset>(
                                    begin: const Offset(0.0, 0.65),
                                    end: Offset.zero,
                                  ).animate(animation);
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: offsetAnimation,
                                      child: child,
                                    ),
                                  );
                                },
                                layoutBuilder: (currentChild, previousChildren) {
                                  return Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      ...previousChildren,
                                      if (currentChild != null) currentChild,
                                    ],
                                  );
                                },
                                child: Text(
                                  currentHint,
                                  key: ValueKey<String>(currentHint),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const NotificationView(),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(100),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _bgGrey,
                  shape: BoxShape.circle,
                  border: Border.all(color: _borderLight),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      color: _textDark,
                      size: 22,
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFFEF4444),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _bukaHalamanProfil,
              child: _buildRealtimeAvatar(),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderLight.withOpacity(0.6)),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. BAR SALDO SAHABATPAY
            Container(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: _brandBlue,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _brandBlue.withOpacity(0.24),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.account_balance_wallet_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'SahabatPay',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildRealtimeSaldo(),
                    ],
                  ),
                  Row(
                    children: [
                      _buildWalletAction(
                        Icons.add_rounded,
                        'Top Up',
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const TopUpView(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      _buildWalletAction(
                        Icons.history_rounded,
                        'Riwayat',
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const WalletHistoryView(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2. KOTAK PESANAN AKTIF ("DALAM PROSES")
            _buildActiveOrderBanner(),

            // 3. MENU LAYANAN UTAMA (RIDE, FOOD, SEND, PROMO)
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLayananItem(
                    imagePath: 'assets/rideicon.png',
                    label: 'Ride',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const RideView()),
                    ),
                  ),
                  _buildLayananItem(
                    imagePath: 'assets/foodicon.png',
                    label: 'Food',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SahabatFoodView(),
                      ),
                    ),
                  ),
                  _buildLayananItem(
                    imagePath: 'assets/sendicon.png',
                    label: 'Send',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SendOrderView(),
                      ),
                    ),
                  ),
                  _buildLayananItem(
                    imagePath: 'assets/rideicon.png',
                    label: 'Lainnya',
                    isDummy: true,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PromoVoucherView(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            Container(height: 8, color: _bgGrey),
            const SizedBox(height: 20),

            // 4. BANNER SLIDER DINAMIS (DI ATAS PENAWARAN SPESIAL)
            _buildDynamicBannerSection(),
            const SizedBox(height: 22),

            // 5. PENAWARAN SPESIAL
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Penawaran Spesial',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _textDark,
                      letterSpacing: -0.4,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PromoVoucherView(),
                        ),
                      );
                    },
                    child: Text(
                      'Lihat Semua',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _brandBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PromoVoucherView(),
                        ),
                      );
                    },
                    child: _buildRealPromoCard(
                      'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=80',
                      'Diskon 50% Buat Makan',
                      'Klaim Sekarang',
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PromoVoucherView(),
                        ),
                      );
                    },
                    child: _buildRealPromoCard(
                      'https://images.unsplash.com/photo-1550547660-d9450f859349?auto=format&fit=crop&w=800&q=80',
                      'Cashback Kirim Barang',
                      'Pakai Kupon',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }

  Widget _buildDynamicBannerSection() {
    return StreamBuilder<QuerySnapshot>(
      stream: _bannersStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return _buildBannerSkeleton();
        }

        List bannersToDisplay = [];
        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          final activeDocs = snapshot.data!.docs.where((d) {
            final m = d.data() as Map<String, dynamic>;
            return m['is_active'] != false;
          }).toList();

          for (var d in activeDocs) {
            bannersToDisplay.add(d.data() as Map<String, dynamic>);
          }
        }

        if (bannersToDisplay.isEmpty) {
          bannersToDisplay = _defaultBanners;
        }

        _activeBannerCount = bannersToDisplay.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 145,
              child: PageView.builder(
                controller: _bannerController,
                itemCount: bannersToDisplay.length,
                onPageChanged: (idx) {
                  _bannerIndexNotifier.value = idx;
                },
                itemBuilder: (context, index) {
                  final Map item = bannersToDisplay[index] as Map;
                  final String imageUrl =
                      (item['image_url'] ?? item['image'] ?? '').toString();
                  final String tag = (item['tag'] ?? '').toString();
                  final String title = (item['title'] ?? '').toString();
                  final String subtitle = (item['subtitle'] ?? '').toString();
                  final bool showText = item['show_text'] != false &&
                      (title.isNotEmpty || subtitle.isNotEmpty);

                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: _bgGrey,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _borderLight),
                      image: imageUrl.isNotEmpty
                          ? DecorationImage(
                              image: NetworkImage(imageUrl),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: showText
                        ? Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFF0F172A).withOpacity(0.86),
                                  const Color(0xFF0F172A).withOpacity(0.42),
                                  Colors.transparent,
                                ],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (tag.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _brandBlue,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      tag,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                if (title.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w900,
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                                if (subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : null,
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<int>(
              valueListenable: _bannerIndexNotifier,
              builder: (context, currentIdx, _) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(bannersToDisplay.length, (i) {
                    final bool active =
                        (currentIdx % bannersToDisplay.length) == i;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active ? _brandBlue : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    );
                  }),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildBannerSkeleton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade200,
        highlightColor: Colors.grey.shade50,
        child: Container(
          height: 145,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveOrderBanner() {
    String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty || _ordersStream == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: _ordersStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return _buildMiniOrderSkeleton();
        }

        final allDocs = snapshot.data?.docs ?? [];

        final userDocs = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final cId = (data['customer_id'] ??
                  data['id_customer'] ??
                  data['user_id'] ??
                  data['uid'] ??
                  '')
              .toString();
          return cId == uid;
        }).toList();

        final activeDocs = userDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final s =
              (data['status'] ?? 'pending').toString().toLowerCase().trim();
          bool isFinished = s == 'completed' ||
              s == 'selesai' ||
              s == 'pesanan selesai' ||
              s == 'done' ||
              s == 'canceled' ||
              s == 'cancelled' ||
              s == 'batal' ||
              s == 'dibatalkan';
          return !isFinished;
        }).toList();

        if (activeDocs.isEmpty) return const SizedBox.shrink();

        activeDocs.sort((a, b) {
          final timeA = _extractDateTime(a.data() as Map<String, dynamic>);
          final timeB = _extractDateTime(b.data() as Map<String, dynamic>);
          return timeB.compareTo(timeA);
        });

        final activeOrder = activeDocs.first;
        final data = activeOrder.data() as Map<String, dynamic>;

        final String service = _extractService(data);
        final String dest = (data['destination_name'] ??
                data['lokasi_tujuan'] ??
                data['lokasi_antar'] ??
                data['tujuan'] ??
                data['nama_toko'] ??
                'Tujuan')
            .toString();
        final String rawStatus = (data['status'] ?? 'pending').toString();
        final String driverName =
            (data['nama_driver'] ?? data['driver_name'] ?? 'Mencari Mitra...')
                .toString();

        String statusLabel = 'Dalam Proses';
        Color statusBg = _softBlueBg;
        Color statusText = _brandBlue;

        if (rawStatus.toLowerCase().contains('cari') ||
            rawStatus.toLowerCase() == 'pending') {
          statusLabel = 'Mencari Driver';
          statusBg = const Color(0xFFFEF3C7);
          statusText = const Color(0xFFB45309);
        }

        String assetPath = 'assets/rideicon.png';
        if (service == 'Food') assetPath = 'assets/foodicon.png';
        if (service == 'Send') assetPath = 'assets/sendicon.png';

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _bukaHalamanOrderAktif(activeOrder.id, data),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _brandBlue.withOpacity(0.35),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _brandBlue.withOpacity(0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _bgGrey,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.all(6),
                      child: Image.asset(assetPath, fit: BoxFit.contain),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Sahabat $service • $driverName',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: Color(0xFF18181B),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  statusLabel,
                                  style: TextStyle(
                                    color: statusText,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 9.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.arrow_right_alt_rounded,
                                color: Colors.grey,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  dest,
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right_rounded, color: _brandBlue),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMiniOrderSkeleton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderLight, width: 1),
        ),
        child: Shimmer.fromColors(
          baseColor: Colors.grey.shade200,
          highlightColor: Colors.grey.shade50,
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(width: 120, height: 14, color: Colors.white),
                    const SizedBox(height: 8),
                    Container(width: 160, height: 12, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRealtimeAvatar() {
    if (_customerStream == null) return _defaultAvatar();

    return StreamBuilder<DocumentSnapshot>(
      stream: _customerStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return Shimmer.fromColors(
            baseColor: Colors.grey.shade200,
            highlightColor: Colors.grey.shade50,
            child: Container(
              height: 42,
              width: 42,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          );
        }

        if (snapshot.hasData && snapshot.data!.exists) {
          var data = snapshot.data!.data() as Map<String, dynamic>;
          String? profileUrl =
              (data['profile_image'] ?? data['foto_profil'] ?? data['foto'])
                  ?.toString();

          if (profileUrl != null && profileUrl.isNotEmpty) {
            return Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: _brandBlue.withOpacity(0.35),
                  width: 1.5,
                ),
                image: DecorationImage(
                  image: NetworkImage(profileUrl),
                  fit: BoxFit.cover,
                ),
              ),
            );
          }
        }
        return _defaultAvatar();
      },
    );
  }

  Widget _defaultAvatar() {
    return Container(
      height: 42,
      width: 42,
      decoration: BoxDecoration(
        color: _softBlueBg,
        shape: BoxShape.circle,
        border: Border.all(color: _borderLight),
      ),
      child: Icon(Icons.person_rounded, color: _brandBlue, size: 22),
    );
  }

  Widget _buildRealtimeSaldo() {
    if (_customerStream == null) {
      return const Text(
        'Rp 0',
        style: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      );
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: _customerStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return Shimmer.fromColors(
            baseColor: Colors.white.withOpacity(0.35),
            highlightColor: Colors.white.withOpacity(0.75),
            child: Container(
              width: 110,
              height: 22,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          );
        }

        int saldo = 0;
        if (snapshot.hasData && snapshot.data!.exists) {
          saldo =
              ((snapshot.data!.data() as Map<String, dynamic>)['saldo'] as num?)
                      ?.toInt() ??
                  0;
        }
        String formattedSaldo = saldo.toString().replaceAllMapped(
              RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
              (Match m) => '${m[1]}.',
            );
        return Text(
          'Rp $formattedSaldo',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        );
      },
    );
  }

  Widget _buildWalletAction(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _brandBlue, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLayananItem({
    required String imagePath,
    required String label,
    required VoidCallback onTap,
    bool isDummy = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            height: 68,
            width: 68,
            decoration: BoxDecoration(
              color: isDummy ? Colors.transparent : _bgGrey,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderLight),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: isDummy
                  ? const Icon(
                      Icons.more_horiz_rounded,
                      color: Colors.grey,
                      size: 28,
                    )
                  : Image.asset(imagePath, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDummy ? Colors.grey : _textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRealPromoCard(String imageUrl, String title, String buttonText) {
    return Container(
      margin: const EdgeInsets.only(right: 16),
      width: 280,
      height: 140,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        image: DecorationImage(
          image: NetworkImage(imageUrl),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [Colors.black.withOpacity(0.8), Colors.transparent],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                height: 1.2,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: _brandBlue,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                buttonText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}