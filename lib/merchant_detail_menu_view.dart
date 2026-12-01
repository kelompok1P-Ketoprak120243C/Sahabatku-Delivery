import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'konfirmasi_pesanan_view.dart';
import 'resto_tutup_view.dart';

class MerchantDetailMenuView extends StatefulWidget {
  final String merchantId;
  final Map<String, dynamic> merchantData;
  final String deliveryAddress;
  final String? initialCategoryFilter;

  const MerchantDetailMenuView({
    super.key,
    required this.merchantId,
    required this.merchantData,
    required this.deliveryAddress,
    this.initialCategoryFilter,
  });

  @override
  State<MerchantDetailMenuView> createState() => _MerchantDetailMenuViewState();
}

class _MerchantDetailMenuViewState extends State<MerchantDetailMenuView> {
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlue = Color(0xFFF0F7FF);
  static const Color _bgSlate = Color(0xFFF8FAFC);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _successGreen = Color(0xFF009F3C);

  late String _selectedCategory;
  bool _redirectedClosed = false;

  final Map<String, int> _qtyByCartKey = {};
  final Map<String, Map<String, dynamic>> _cartItemMeta = {};

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategoryFilter ?? 'Semua';
  }

  String _formatRupiah(num nominal) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(nominal);
  }

  int _parseMenit(String? hhmm, int fallbackMenit) {
    if (hhmm == null || !hhmm.contains(':')) return fallbackMenit;
    final p = hhmm.split(':');
    final h = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    if (h == null || m == null) return fallbackMenit;
    return (h * 60) + m;
  }

  bool _isRestoBukaSekarang(Map<String, dynamic> data) {
    final bool saklarBuka = data['status_buka'] == true || data['is_open'] == true;
    if (!saklarBuka) return false;

    final String? jamBukaStr = data['jam_buka']?.toString();
    final String? jamTutupStr = data['jam_tutup']?.toString();
    if ((jamBukaStr == null || jamBukaStr.isEmpty) && (jamTutupStr == null || jamTutupStr.isEmpty)) {
      return true;
    }

    final now = DateTime.now();
    final sekarangMenit = (now.hour * 60) + now.minute;
    final bukaMenit = _parseMenit(jamBukaStr, 0);
    final tutupMenit = _parseMenit(jamTutupStr, (23 * 60) + 59);

    if (tutupMenit >= bukaMenit) {
      return sekarangMenit >= bukaMenit && sekarangMenit <= tutupMenit;
    } else {
      return sekarangMenit >= bukaMenit || sekarangMenit <= tutupMenit;
    }
  }

  int get _totalItems {
    int sum = 0;
    for (final qty in _qtyByCartKey.values) {
      sum += qty;
    }
    return sum;
  }

  int get _totalHarga {
    int total = 0;
    _qtyByCartKey.forEach((cartKey, qty) {
      final meta = _cartItemMeta[cartKey];
      if (meta != null && qty > 0) {
        final hargaSatuan = (meta['harga_satuan'] as num?)?.toInt() ?? 0;
        total += hargaSatuan * qty;
      }
    });
    return total;
  }

  void _ubahJumlahKey(String cartKey, int delta) {
    setState(() {
      final current = _qtyByCartKey[cartKey] ?? 0;
      final next = current + delta;
      if (next <= 0) {
        _qtyByCartKey.remove(cartKey);
        _cartItemMeta.remove(cartKey);
      } else {
        _qtyByCartKey[cartKey] = next;
      }
    });
  }

  Future<void> _onKlikTambahMenu(String menuId, Map<String, dynamic> menuData) async {
    final int hargaDasar = (menuData['harga'] is num)
        ? (menuData['harga'] as num).toInt()
        : int.tryParse((menuData['harga'] ?? '0').toString()) ?? 0;
    final String namaMenu = (menuData['nama'] ?? 'Menu').toString();

    final bool pakaiPedas = menuData['pakai_opsi_pedas'] == true;
    final rawPedas = menuData['opsi_pedas'];
    
    final List opsiPedas = rawPedas is List
        ? rawPedas
            .whereType()
            .map((e) => {
                  'label': (e['label'] ?? 'Level Pedas').toString(),
                  'biaya': (e['biaya'] is num)
                      ? (e['biaya'] as num).toInt()
                      : int.tryParse((e['biaya'] ?? '0').toString()) ?? 0,
                })
            .toList()
        : [];

    if (!pakaiPedas || opsiPedas.isEmpty) {
      final cartKey = menuId;
      _cartItemMeta[cartKey] = {
        'id_menu': menuId,
        'nama': namaMenu,
        'harga': hargaDasar,
        'harga_satuan': hargaDasar,
        'level_pedas': '',
      };
      _ubahJumlahKey(cartKey, 1);
      return;
    }

    int selectedIdx = 0;
    final Map<String, dynamic>? dipilih = await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final chosen = opsiPedas[selectedIdx] as Map<String, dynamic>;
            final int biayaTambahan = (chosen['biaya'] as int?) ?? 0;
            final int totalSatuan = hargaDasar + biayaTambahan;

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    namaMenu,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _textPrimary),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Pilih level kepedasan',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textSecondary),
                  ),
                  const SizedBox(height: 14),
                  ...List.generate(opsiPedas.length, (idx) {
                    final item = opsiPedas[idx] as Map<String, dynamic>;
                    final int biaya = (item['biaya'] as int?) ?? 0;
                    final bool aktif = selectedIdx == idx;
                    return InkWell(
                      onTap: () => setSheet(() => selectedIdx = idx),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: aktif ? _softBlue : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: aktif ? _brandBlue : _borderLight),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  aktif ? Icons.radio_button_checked : Icons.radio_button_off,
                                  color: aktif ? _brandBlue : _textSecondary,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  item['label'].toString(),
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: _textPrimary),
                                ),
                              ],
                            ),
                            Text(
                              biaya == 0 ? 'Gratis' : '+${_formatRupiah(biaya)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: biaya == 0 ? _successGreen : _brandBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _brandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                      ),
                      onPressed: () => Navigator.pop(ctx, chosen),
                      child: Text(
                        'Tambah • ${_formatRupiah(totalSatuan)}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (dipilih != null) {
      final labelPedas = dipilih['label'].toString();
      final biayaTambahan = (dipilih['biaya'] as int?) ?? 0;
      final hargaSatuan = hargaDasar + biayaTambahan;
      final cartKey = '${menuId}_$labelPedas';

      _cartItemMeta[cartKey] = {
        'id_menu': menuId,
        'nama': namaMenu,
        'harga': hargaSatuan,
        'harga_satuan': hargaSatuan,
        'level_pedas': labelPedas,
      };
      _ubahJumlahKey(cartKey, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('merchants').doc(widget.merchantId).snapshots(),
      builder: (context, merchantSnap) {
        final Map<String, dynamic> liveMerchant =
            (merchantSnap.data?.data() as Map<String, dynamic>?) ?? widget.merchantData;

        final namaToko = (liveMerchant['nama_toko'] ??
                liveMerchant['nama_resto'] ??
                liveMerchant['nama'] ??
                'Resto Sahabatku')
            .toString();
        final alamatToko = (liveMerchant['alamat'] ?? liveMerchant['lokasi'] ?? '').toString();
        final jamBuka = (liveMerchant['jam_buka'] ?? '08:00').toString();
        final jamTutup = (liveMerchant['jam_tutup'] ?? '22:00').toString();
        final bool bukaSekarang = _isRestoBukaSekarang(liveMerchant);

        if (!bukaSekarang && !_redirectedClosed) {
          _redirectedClosed = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final bool saklarBuka = liveMerchant['status_buka'] == true || liveMerchant['is_open'] == true;
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => RestoTutupView(
                  namaToko: namaToko,
                  jamBuka: jamBuka,
                  jamTutup: jamTutup,
                  alasan: !saklarBuka
                      ? 'Restoran sedang menonaktifkan layanan pesanan sementara.'
                      : 'Saat ini di luar jam operasional restoran ($jamBuka - $jamTutup).',
                ),
              ),
            );
          });
        }

        final rawCustom = liveMerchant['custom_categories'];
        final List<String> customCats = rawCustom is List
            ? rawCustom.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList()
            : [];
        final List<String> kategoriChips = ['Semua', ...customCats];

        final Map<String, int> qtyByMenuIdPayload = {};
        final Map<String, Map<String, dynamic>> menuCachePayload = {};
        _qtyByCartKey.forEach((key, qty) {
          final meta = _cartItemMeta[key];
          if (meta != null && qty > 0) {
            qtyByMenuIdPayload[key] = qty;
            menuCachePayload[key] = {
              'nama': meta['level_pedas'].toString().isNotEmpty
                  ? '${meta['nama']} (${meta['level_pedas']})'
                  : meta['nama'],
              'harga': meta['harga_satuan'],
              'level_pedas': meta['level_pedas'],
            };
          }
        });

        return Scaffold(
          backgroundColor: _bgSlate,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: _textPrimary),
              onPressed: () => Navigator.pop(context),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  namaToko,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _textPrimary),
                ),
                Text(
                  'Antar ke: ${widget.deliveryAddress}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: _textSecondary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: _borderLight),
            ),
          ),
          bottomNavigationBar: _totalItems > 0
              ? SafeArea(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: _borderLight)),
                    ),
                    child: SizedBox(
                      height: 50,
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => KonfirmasiPesananView(
                                merchantId: widget.merchantId,
                                merchantData: liveMerchant,
                                deliveryAddress: widget.deliveryAddress,
                                qtyByMenuId: qtyByMenuIdPayload,
                                menuCacheById: menuCachePayload,
                                totalHargaMenu: _totalHarga,
                              ),
                            ),
                          );
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('$_totalItems item dipilih', style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(_formatRupiah(_totalHarga), style: const TextStyle(fontWeight: FontWeight.w900)),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : null,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: _softBlue, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            'Buka $jamBuka - $jamTutup',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _brandBlue),
                          ),
                        ),
                        if (alamatToko.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              alamatToko,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, color: _textSecondary),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: kategoriChips.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, idx) {
                          final cat = kategoriChips[idx];
                          final active = _selectedCategory == cat;
                          return ChoiceChip(
                            label: Text(cat),
                            selected: active,
                            selectedColor: _brandBlue,
                            backgroundColor: _bgSlate,
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : _textSecondary,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(100),
                              side: BorderSide(color: active ? _brandBlue : _borderLight),
                            ),
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _selectedCategory = cat),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('merchants')
                      .doc(widget.merchantId)
                      .collection('menus')
                      .where('is_tersedia', isEqualTo: true)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: _brandBlue));
                    }

                    final rawDocs = snapshot.data?.docs ?? [];
                    final filteredDocs = rawDocs.where((doc) {
                      if (_selectedCategory == 'Semua') return true;
                      final m = doc.data() as Map<String, dynamic>;
                      return (m['kategori'] ?? '').toString().toLowerCase() ==
                          _selectedCategory.toLowerCase();
                    }).toList();

                    if (filteredDocs.isEmpty) {
                      return const Center(
                        child: Text(
                          'Belum ada menu tersedia di kategori ini.',
                          style: TextStyle(color: _textSecondary, fontSize: 13),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filteredDocs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final doc = filteredDocs[index];
                        final menuId = doc.id;
                        final data = doc.data() as Map<String, dynamic>;

                        final nama = (data['nama'] ?? 'Menu').toString();
                        final kategori = (data['kategori'] ?? '').toString();
                        final deskripsi = (data['deskripsi'] ?? '').toString();
                        final imageUrl = (data['image_url'] ?? '').toString();
                        final harga = (data['harga'] is num)
                            ? (data['harga'] as num).toInt()
                            : int.tryParse((data['harga'] ?? '0').toString()) ?? 0;
                        final bool pakaiPedas = data['pakai_opsi_pedas'] == true;

                        int qtyMenu = 0;
                        _qtyByCartKey.forEach((k, v) {
                          if (k == menuId || k.startsWith('${menuId}_')) {
                            qtyMenu += v;
                          }
                        });

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _borderLight),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: imageUrl.isNotEmpty
                                    ? Image.network(
                                        imageUrl,
                                        width: 84,
                                        height: 84,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => _buildMenuImgPlaceholder(),
                                      )
                                    : _buildMenuImgPlaceholder(),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (kategori.isNotEmpty)
                                      Text(
                                        kategori,
                                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _brandBlue),
                                      ),
                                    const SizedBox(height: 2),
                                    Text(
                                      nama,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: _textPrimary),
                                    ),
                                    if (deskripsi.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        deskripsi,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11.5, color: _textSecondary),
                                      ),
                                    ],
                                    if (pakaiPedas) ...[
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Pilih level pedas saat tambah',
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFEA580C)),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Text(
                                      _formatRupiah(harga),
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _textPrimary),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () => _onKlikTambahMenu(menuId, data),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _softBlue,
                                  foregroundColor: _brandBlue,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                                ),
                                child: Text(
                                  qtyMenu > 0 ? '+ Tambah ($qtyMenu)' : '+ Tambah',
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMenuImgPlaceholder() {
    return Container(
      width: 84,
      height: 84,
      color: _bgSlate,
      alignment: Alignment.center,
      child: const Icon(Icons.fastfood_rounded, color: _textSecondary, size: 30),
    );
  }
}