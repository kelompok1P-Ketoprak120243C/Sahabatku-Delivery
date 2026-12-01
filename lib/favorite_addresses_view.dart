import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import 'location_picker_view.dart';

class FavoriteAddressesView extends StatefulWidget {
  final bool selectionMode;

  const FavoriteAddressesView({
    super.key,
    this.selectionMode = false,
  });

  @override
  State<FavoriteAddressesView> createState() => _FavoriteAddressesViewState();
}

class _FavoriteAddressesViewState extends State<FavoriteAddressesView> {
  // Palet Clean Light (Tanpa Latar Hitam)
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _softBlueBorder = Color(0xFFBAE6FD);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _bgPage = Color(0xFFF8FAFC);
  static const Color _borderLight = Color(0xFFE2E8F0);
  static const Color _roseRed = Color(0xFFE11D48);

  String _activeTypeTab = 'Personal'; // Personal | Bisnis

  Future<void> _openAddOrEditAddress({
    Map<String, dynamic>? existingData,
    String? docId,
    String? presetLabel,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddFavoriteAddressMapPage(
          existingData: existingData,
          docId: docId,
          presetLabel: presetLabel,
          initialCategory: _activeTypeTab,
        ),
      ),
    );
  }

  Future<void> _deleteAddress(String docId, String label) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hapus Alamat Favorit?',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Alamat "$label" akan dihapus dari daftar alamat favorit Anda.',
          style: const TextStyle(color: _textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(
                color: _textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _roseRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('favorite_addresses')
          .doc(docId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Alamat "$label" berhasil dihapus.')),
        );
      }
    }
  }

  IconData _getLabelIcon(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('rumah') || lower.contains('home')) {
      return Icons.home_outlined;
    }
    if (lower.contains('kos') || lower.contains('asrama')) {
      return Icons.bed_outlined;
    }
    if (lower.contains('kampus') ||
        lower.contains('polindra') ||
        lower.contains('sekolah')) {
      return Icons.school_outlined;
    }
    if (lower.contains('kantor') ||
        lower.contains('kerja') ||
        lower.contains('toko')) {
      return Icons.work_outline_rounded;
    }
    return Icons.bookmark_border_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? 'cust_123';

    return Scaffold(
      backgroundColor: _bgPage,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: _textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Text(
          widget.selectionMode ? 'Pilih Alamat Favorit' : 'Alamat Favorit',
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: InkWell(
                onTap: () => _openAddOrEditAddress(),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _softBlueBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 16, color: _brandBlue),
                      SizedBox(width: 4),
                      Text(
                        'Tambah baru',
                        style: TextStyle(
                          color: _brandBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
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
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: _borderLight)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildCategoryTab(
                    label: 'Personal',
                    icon: Icons.person_outline_rounded,
                  ),
                ),
                Expanded(
                  child: _buildCategoryTab(
                    label: 'Bisnis',
                    icon: Icons.business_center_outlined,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('favorite_addresses')
            .where('id_customer', isEqualTo: uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _brandBlue),
            );
          }

          final allDocs = snapshot.data?.docs ?? [];
          final filteredDocs = allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final String type = (data['type'] ?? 'Personal').toString();
            return type.toLowerCase() == _activeTypeTab.toLowerCase();
          }).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            physics: const BouncingScrollPhysics(),
            children: [
              // 1. PINTASAN CEPAT (RUMAH, KOS, KAMPUS/KERJA)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Simpan Cepat Lokasi Rutin',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildQuickPresetButton(
                            icon: Icons.home_outlined,
                            label: 'Rumah',
                            onTap: () =>
                                _openAddOrEditAddress(presetLabel: 'Rumah'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildQuickPresetButton(
                            icon: Icons.bed_outlined,
                            label: 'Kos-kosan',
                            onTap: () =>
                                _openAddOrEditAddress(presetLabel: 'Kos-kosan'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildQuickPresetButton(
                            icon: Icons.school_outlined,
                            label: 'Kampus / Kerja',
                            onTap: () =>
                                _openAddOrEditAddress(presetLabel: 'Kampus'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. DAFTAR KARTU ALAMAT FAVORIT
              if (filteredDocs.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 40,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _borderLight),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          color: _softBlueBg,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.bookmark_add_outlined,
                          color: _brandBlue,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Sering pergi ke lokasi yang sama?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Simpan alamat Rumah, Kos-kosan, atau Kampus agar pesan Sahabat Ride jauh lebih cepat sekali klik.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => _openAddOrEditAddress(),
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: const Text(
                          'Pilih Titik di Peta',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...filteredDocs.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final String label =
                      (data['label'] ?? 'Alamat Favorit').toString();
                  final String address = (data['address'] ?? '-').toString();
                  final String patokan = (data['patokan'] ?? '').toString();
                  final double lat =
                      (data['latitude'] as num?)?.toDouble() ?? -6.4087;
                  final double lng =
                      (data['longitude'] as num?)?.toDouble() ?? 108.2815;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _borderLight),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        if (widget.selectionMode) {
                          Navigator.pop(context, {
                            'name': label,
                            'address': address,
                            'patokan': patokan,
                            'latLng': LatLng(lat, lng),
                          });
                        } else {
                          _openAddOrEditAddress(
                            existingData: data,
                            docId: doc.id,
                          );
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: _softBlueBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    _getLabelIcon(label),
                                    color: _brandBlue,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    label,
                                    style: const TextStyle(
                                      color: _textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (widget.selectionMode)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _softBlueBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Pakai',
                                      style: TextStyle(
                                        color: _brandBlue,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                PopupMenuButton<String>(
                                  icon: const Icon(
                                    Icons.more_horiz_rounded,
                                    color: _textSecondary,
                                  ),
                                  color: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  onSelected: (val) {
                                    if (val == 'edit') {
                                      _openAddOrEditAddress(
                                        existingData: data,
                                        docId: doc.id,
                                      );
                                    } else if (val == 'delete') {
                                      _deleteAddress(doc.id, label);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: _textPrimary,
                                          ),
                                          SizedBox(width: 8),
                                          Text('Ubah Alamat'),
                                        ],
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: _roseRed,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'Hapus',
                                            style: TextStyle(color: _roseRed),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1, color: _borderLight),
                            ),
                            Text(
                              address,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            if (patokan.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _bgPage,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: _borderLight),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.flag_rounded,
                                      size: 15,
                                      color: _brandBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        patokan,
                                        style: const TextStyle(
                                          color: _textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCategoryTab({required String label, required IconData icon}) {
    final bool isSelected = _activeTypeTab == label;
    return InkWell(
      onTap: () => setState(() => _activeTypeTab = label),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? _brandBlue : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: isSelected ? _brandBlue : _textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? _brandBlue : _textSecondary,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickPresetButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: _bgPage,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderLight),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: _brandBlue),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// HALAMAN TAMBAH / UBAH ALAMAT FAVORIT DENGAN GESER PIN PETA INTERAKTIF
// ============================================================================
class AddFavoriteAddressMapPage extends StatefulWidget {
  final Map<String, dynamic>? existingData;
  final String? docId;
  final String? presetLabel;
  final String initialCategory;

  const AddFavoriteAddressMapPage({
    super.key,
    this.existingData,
    this.docId,
    this.presetLabel,
    this.initialCategory = 'Personal',
  });

  @override
  State<AddFavoriteAddressMapPage> createState() =>
      _AddFavoriteAddressMapPageState();
}

class _AddFavoriteAddressMapPageState extends State<AddFavoriteAddressMapPage> {
  final Completer<GoogleMapController> _mapController = Completer();
  late TextEditingController _labelController;
  late TextEditingController _patokanController;

  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);

  LatLng _selectedLatLng = const LatLng(-6.4087, 108.2815); // Default Lohbener/POLINDRA
  String _areaTitle = 'Memuat lokasi...';
  String _fullAddress = 'Geser titik di peta untuk memilih lokasi';
  late String _addressType;
  bool _isSaving = false;
  bool _isMapMoving = false;

  @override
  void initState() {
    super.initState();
    final data = widget.existingData;
    _labelController = TextEditingController(
      text: widget.presetLabel ?? (data?['label'] ?? '').toString(),
    );
    _patokanController = TextEditingController(
      text: (data?['patokan'] ?? '').toString(),
    );
    _addressType = (data?['type'] ?? widget.initialCategory).toString();

    if (data != null &&
        data['latitude'] != null &&
        data['longitude'] != null) {
      _selectedLatLng = LatLng(
        (data['latitude'] as num).toDouble(),
        (data['longitude'] as num).toDouble(),
      );
      _areaTitle = (data['area_title'] ?? data['label'] ?? 'Lokasi').toString();
      _fullAddress = (data['address'] ?? '').toString();
    } else {
      _detectCurrentGps();
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    _patokanController.dispose();
    super.dispose();
  }

  Future<void> _detectCurrentGps() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        Position pos = await Geolocator.getCurrentPosition();
        final target = LatLng(pos.latitude, pos.longitude);
        setState(() => _selectedLatLng = target);
        if (_mapController.isCompleted) {
          final ctrl = await _mapController.future;
          ctrl.animateCamera(CameraUpdate.newLatLngZoom(target, 17.0));
        }
      }
    } catch (_) {}
    _reverseGeocode(_selectedLatLng);
  }

  Future<void> _reverseGeocode(LatLng target) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        target.latitude,
        target.longitude,
      );
      if (placemarks.isNotEmpty && mounted) {
        final p = placemarks.first;
        final String title =
            (p.subLocality != null && p.subLocality!.isNotEmpty)
                ? p.subLocality!
                : (p.street ?? 'Lokasi Pilihan');
        final String full = [
          if (p.street != null && p.street!.isNotEmpty) p.street!,
          if (p.subLocality != null && p.subLocality!.isNotEmpty) p.subLocality!,
          if (p.locality != null && p.locality!.isNotEmpty) p.locality!,
          if (p.subAdministrativeArea != null &&
              p.subAdministrativeArea!.isNotEmpty)
            p.subAdministrativeArea!,
          if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty)
            p.administrativeArea!,
        ].join(', ');

        setState(() {
          _areaTitle = title;
          _fullAddress = full.isNotEmpty
              ? full
              : '${target.latitude.toStringAsFixed(5)}, ${target.longitude.toStringAsFixed(5)}';
        });
      }
    } catch (_) {}
  }

  Future<void> _openFullLocationSearch() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerView(
          title: 'Titik Alamat Favorit',
          initialLatLng: _selectedLatLng,
        ),
      ),
    );

    if (result != null && mounted) {
      final LatLng picked = result['latLng'] as LatLng;
      setState(() {
        _selectedLatLng = picked;
        _areaTitle = (result['name'] ?? 'Lokasi Pilihan').toString();
        _fullAddress =
            (result['address'] ?? result['name'] ?? '').toString();
      });
      if (_mapController.isCompleted) {
        final ctrl = await _mapController.future;
        ctrl.animateCamera(CameraUpdate.newLatLngZoom(picked, 17.5));
      }
    }
  }

  Future<void> _saveFavoriteAddress() async {
    final String label = _labelController.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama alamat wajib diisi (Cth: Kos-kosan, Rumah).'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? 'cust_123';

    final Map<String, dynamic> payload = {
      'id_customer': uid,
      'label': label,
      'area_title': _areaTitle,
      'address': _fullAddress,
      'patokan': _patokanController.text.trim(),
      'type': _addressType,
      'latitude': _selectedLatLng.latitude,
      'longitude': _selectedLatLng.longitude,
      'updated_at': FieldValue.serverTimestamp(),
    };

    try {
      if (widget.docId != null) {
        await FirebaseFirestore.instance
            .collection('favorite_addresses')
            .doc(widget.docId)
            .update(payload);
      } else {
        payload['created_at'] = FieldValue.serverTimestamp();
        await FirebaseFirestore.instance
            .collection('favorite_addresses')
            .add(payload);
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Alamat "$label" berhasil disimpan ke Alamat Favorit!'),
          backgroundColor: const Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan alamat: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canSave = _labelController.text.trim().isNotEmpty && !_isSaving;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // 1. BAGIAN ATAS: PETA INTERAKTIF DENGAN PIN TENGAH
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _selectedLatLng,
                    zoom: 17.0,
                  ),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  onMapCreated: (ctrl) {
                    if (!_mapController.isCompleted) {
                      _mapController.complete(ctrl);
                    }
                  },
                  onCameraMoveStarted: () =>
                      setState(() => _isMapMoving = true),
                  onCameraMove: (pos) => _selectedLatLng = pos.target,
                  onCameraIdle: () {
                    setState(() => _isMapMoving = false);
                    _reverseGeocode(_selectedLatLng);
                  },
                ),

                // Pin Tengah Peta
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 32),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      transform: Matrix4.translationValues(
                        0,
                        _isMapMoving ? -8 : 0,
                        0,
                      ),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _brandBlue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: _brandBlue.withOpacity(0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_upward_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),

                // Tombol Back Kiri Bawah Peta
                Positioned(
                  left: 16,
                  bottom: 16,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(context),
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: _textPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // Tombol GPS Kanan Bawah Peta
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _detectCurrentGps,
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(
                          Icons.my_location_rounded,
                          color: _brandBlue,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. BAGIAN BAWAH: FORM DETAIL ALAMAT FAVORIT (CLEAN LIGHT)
          Expanded(
            flex: 6,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Tambah Alamat + Tombol Cari
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.docId != null
                              ? 'Ubah alamat favorit'
                              : 'Tambah alamat',
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        InkWell(
                          onTap: _openFullLocationSearch,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: _brandBlue, width: 1.2),
                            ),
                            child: const Text(
                              'Cari',
                              style: TextStyle(
                                color: _brandBlue,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Info Titik Koordinat / Alamat
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.location_on_rounded,
                            color: _brandBlue,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _areaTitle,
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _fullAddress,
                                style: const TextStyle(
                                  color: _textSecondary,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Input Tambah Patokan (Dengan Ikon Bendera)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: _borderLight),
                      ),
                      child: TextField(
                        controller: _patokanController,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: const InputDecoration(
                          icon: CircleAvatar(
                            radius: 11,
                            backgroundColor: _brandBlue,
                            child: Icon(
                              Icons.flag_rounded,
                              color: Colors.white,
                              size: 13,
                            ),
                          ),
                          hintText:
                              'Tambah patokan (Cth: Kosan warna coklat / pagar hitam)',
                          hintStyle: TextStyle(
                            color: _textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Input Nama Alamat *
                    RichText(
                      text: TextSpan(
                        text: 'Nama alamat ',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        children: [
                          TextSpan(
                            text: '*',
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                    TextField(
                      controller: _labelController,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Cth: Kos-kosan, Rumah, Kampus POLINDRA',
                        hintStyle: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: _borderLight),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: _brandBlue, width: 1.8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Pilihan Tipe Alamat * (Personal / Bisnis)
                    RichText(
                      text: TextSpan(
                        text: 'Tipe alamat ',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        children: [
                          TextSpan(
                            text: '*',
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildTypeChoiceChip('Personal', Icons.person_outline),
                        const SizedBox(width: 10),
                        _buildTypeChoiceChip(
                          'Bisnis',
                          Icons.business_center_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Tombol Simpan
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              canSave ? _brandBlue : const Color(0xFFE2E8F0),
                          foregroundColor:
                              canSave ? Colors.white : const Color(0xFF64748B),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: canSave ? _saveFavoriteAddress : null,
                        child: Text(
                          _isSaving ? 'Menyimpan...' : 'Simpan',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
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
    );
  }

  Widget _buildTypeChoiceChip(String label, IconData icon) {
    final bool selected = _addressType.toLowerCase() == label.toLowerCase();
    return InkWell(
      onTap: () => setState(() => _addressType = label),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _softBlueBg : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? _brandBlue : _borderLight,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? _brandBlue : _textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? _brandBlue : _textSecondary,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}