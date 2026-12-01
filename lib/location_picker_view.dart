import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'config/app_secrets.dart';

class LocationPickerView extends StatefulWidget {
  final String title;
  final LatLng? initialLatLng;

  const LocationPickerView({
    super.key,
    required this.title,
    this.initialLatLng,
  });

  @override
  State<LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends State<LocationPickerView> {
  final Completer<GoogleMapController> _mapController = Completer();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  static const String _googleApiKey = AppSecrets.googleMapsApiKey;

  // Palet Clean Light Sahabatku (Tanpa Latar Hitam)
  static const Color _brandBlue = Color(0xFF0085FF);
  static const Color _softBlueBg = Color(0xFFF0F7FF);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _borderLight = Color(0xFFE2E8F0);

  late LatLng _currentCenter;
  Position? _myGpsPosition;

  String _placeTitle = 'Memuat titik lokasi...';
  String _placeAddress = 'Geser peta untuk menentukan titik lokasi yang tepat';
  bool _isReverseGeocoding = false;
  bool _isMapMoving = false;
  bool _isSearchMode = false;

  List<dynamic> _predictions = [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _currentCenter = widget.initialLatLng ?? const LatLng(-6.4087, 108.2815);
    _initUserLocation();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _initUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _reverseGeocodePosition(_currentCenter);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        Position pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        _myGpsPosition = pos;

        if (widget.initialLatLng == null && mounted) {
          final gpsLatLng = LatLng(pos.latitude, pos.longitude);
          setState(() => _currentCenter = gpsLatLng);
          if (_mapController.isCompleted) {
            final ctrl = await _mapController.future;
            ctrl.animateCamera(CameraUpdate.newLatLngZoom(gpsLatLng, 17.0));
          }
        }
      }
    } catch (e) {
      debugPrint("Gagal inisialisasi GPS: $e");
    } finally {
      _reverseGeocodePosition(_currentCenter);
    }
  }

  Future<void> _moveToMyCurrentLocation() async {
    try {
      Position pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _myGpsPosition = pos;
      final target = LatLng(pos.latitude, pos.longitude);

      if (_mapController.isCompleted) {
        final ctrl = await _mapController.future;
        ctrl.animateCamera(CameraUpdate.newLatLngZoom(target, 17.5));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pastikan izin lokasi / GPS Anda aktif.')),
      );
    }
  }

  // Ambil nama jalan & alamat setiap kali pin tengah berhenti digeser
  Future<void> _reverseGeocodePosition(LatLng pos) async {
    if (!mounted) return;
    setState(() => _isReverseGeocoding = true);

    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      );

      if (placemarks.isNotEmpty && mounted) {
        final p = placemarks.first;
        final String mainName = (p.street != null && p.street!.trim().isNotEmpty)
            ? p.street!
            : (p.subLocality != null && p.subLocality!.isNotEmpty)
                ? p.subLocality!
                : 'Titik Lokasi Pilihan';

        final List<String> addressParts = [
          if (p.street != null && p.street!.isNotEmpty) p.street!,
          if (p.subLocality != null && p.subLocality!.isNotEmpty) p.subLocality!,
          if (p.locality != null && p.locality!.isNotEmpty) p.locality!,
          if (p.subAdministrativeArea != null &&
              p.subAdministrativeArea!.isNotEmpty)
            p.subAdministrativeArea!,
          if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty)
            p.administrativeArea!,
        ];

        setState(() {
          _placeTitle = mainName;
          _placeAddress = addressParts.isNotEmpty
              ? addressParts.join(', ')
              : '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
          _isReverseGeocoding = false;
        });
        return;
      }
    } catch (_) {}

    // Fallback ke Google Geocoding HTTP jika package geocoding lokal gagal
    try {
      final url =
          'https://maps.googleapis.com/maps/api/geocode/json?latlng=${pos.latitude},${pos.longitude}&key=$_googleApiKey&language=id';
      final res = await http.get(Uri.parse(url));
      final data = json.decode(res.body);

      if (data['status'] == 'OK' &&
          data['results'] != null &&
          (data['results'] as List).isNotEmpty &&
          mounted) {
        final first = data['results'][0];
        final String formatted = first['formatted_address'] ?? '';
        final List comps = first['address_components'] ?? [];
        String shortTitle = formatted.split(',').first;
        if (comps.isNotEmpty) {
          shortTitle = comps[0]['long_name'] ?? shortTitle;
        }

        setState(() {
          _placeTitle = shortTitle;
          _placeAddress = formatted;
          _isReverseGeocoding = false;
        });
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _placeTitle = 'Titik Koordinat Peta';
        _placeAddress =
            'Lat: ${pos.latitude.toStringAsFixed(5)}, Lng: ${pos.longitude.toStringAsFixed(5)}';
        _isReverseGeocoding = false;
      });
    }
  }

  void _onSearchChanged(String input) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _getSuggestions(input);
    });
  }

  Future<void> _getSuggestions(String input) async {
    final clean = input.trim();
    if (clean.isEmpty) {
      if (mounted) setState(() => _predictions = []);
      return;
    }

    final String request =
        'https://maps.googleapis.com/maps/api/place/autocomplete/json?input=${Uri.encodeComponent(clean)}&key=$_googleApiKey&components=country:id&language=id';

    try {
      final response = await http.get(Uri.parse(request));
      final data = json.decode(response.body);

      if (data['status'] == 'OK' && mounted) {
        setState(() {
          _predictions = data['predictions'] ?? [];
        });
      }
    } catch (e) {
      debugPrint("Gagal memuat saran tempat: $e");
    }
  }

  Future<void> _selectSearchPrediction(dynamic pred) async {
    final String placeId = pred['place_id'] ?? '';
    final String mainText =
        pred['structured_formatting']?['main_text'] ?? pred['description'] ?? '';
    final String secondaryText =
        pred['structured_formatting']?['secondary_text'] ??
            pred['description'] ??
            '';

    FocusScope.of(context).unfocus();
    setState(() {
      _isSearchMode = false;
      _predictions = [];
      _searchController.clear();
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: _brandBlue),
      ),
    );

    try {
      final String request =
          'https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&fields=geometry,formatted_address,name&key=$_googleApiKey';
      final response = await http.get(Uri.parse(request));
      final data = json.decode(response.body);

      if (!mounted) return;
      Navigator.pop(context);

      if (data['status'] == 'OK') {
        final double lat = data['result']['geometry']['location']['lat'];
        final double lng = data['result']['geometry']['location']['lng'];
        final LatLng target = LatLng(lat, lng);

        setState(() {
          _currentCenter = target;
          _placeTitle = mainText;
          _placeAddress = data['result']['formatted_address'] ?? secondaryText;
        });

        if (_mapController.isCompleted) {
          final ctrl = await _mapController.future;
          ctrl.animateCamera(CameraUpdate.newLatLngZoom(target, 17.5));
        }
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
    }
  }

  String _getDistanceFromMe() {
    if (_myGpsPosition == null) return '';
    final double meters = Geolocator.distanceBetween(
      _myGpsPosition!.latitude,
      _myGpsPosition!.longitude,
      _currentCenter.latitude,
      _currentCenter.longitude,
    );
    return '${(meters / 1000).toStringAsFixed(1)} km dari lokasi Anda';
  }

  @override
  Widget build(BuildContext context) {
    final String distanceBadge = _getDistanceFromMe();

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // 1. PETA INTERAKTIF FULL SCREEN
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _currentCenter,
                zoom: 16.8,
              ),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              onMapCreated: (controller) {
                if (!_mapController.isCompleted) {
                  _mapController.complete(controller);
                }
              },
              onCameraMoveStarted: () {
                if (!_isMapMoving) {
                  setState(() => _isMapMoving = true);
                }
              },
              onCameraMove: (position) {
                _currentCenter = position.target;
              },
              onCameraIdle: () {
                setState(() => _isMapMoving = false);
                _reverseGeocodePosition(_currentCenter);
              },
            ),
          ),

          // 2. PIN TENGAH MENGAMBANG (FLOATING CENTER PIN)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 42),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    transform: Matrix4.translationValues(
                      0,
                      _isMapMoving ? -10 : 0,
                      0,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _brandBlue, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: _brandBlue.withOpacity(0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      _isMapMoving ? 'Lepas untuk pilih titik' : widget.title,
                      style: const TextStyle(
                        color: _brandBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    transform: Matrix4.translationValues(
                      0,
                      _isMapMoving ? -8 : 0,
                      0,
                    ),
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _brandBlue,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: _brandBlue.withOpacity(0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 8,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. TOP BAR: TOMBOL KEMBALI & PENCARIAN ALAMAT
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        elevation: 2,
                        shadowColor: Colors.black12,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.pop(context),
                          child: const Padding(
                            padding: EdgeInsets.all(11),
                            child: Icon(
                              Icons.arrow_back_rounded,
                              color: _textPrimary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: _borderLight),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            focusNode: _searchFocus,
                            onTap: () => setState(() => _isSearchMode = true),
                            onChanged: _onSearchChanged,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari nama gedung, jalan, atau patokan...',
                              hintStyle: const TextStyle(
                                color: _textSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: _brandBlue,
                                size: 20,
                              ),
                              suffixIcon: _searchController.text.isNotEmpty ||
                                      _isSearchMode
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        color: _textSecondary,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        FocusScope.of(context).unfocus();
                                        setState(() {
                                          _predictions = [];
                                          _isSearchMode = false;
                                        });
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Hasil Autocomplete Pencarian jika sedang mengetik
                  if (_isSearchMode && _predictions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      constraints: const BoxConstraints(maxHeight: 280),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderLight),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: _predictions.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, color: _borderLight),
                        itemBuilder: (context, index) {
                          final item = _predictions[index];
                          final String mainText =
                              item['structured_formatting']?['main_text'] ?? '';
                          final String secondaryText =
                              item['structured_formatting']?['secondary_text'] ??
                                  '';

                          return ListTile(
                            dense: true,
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _softBlueBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.place_rounded,
                                color: _brandBlue,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              mainText,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              secondaryText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            onTap: () => _selectSearchPrediction(item),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 4. TOMBOL BIDIK GPS SAAT INI
          Positioned(
            right: 16,
            bottom: 235,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 3,
              shadowColor: Colors.black26,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _moveToMyCurrentLocation,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Icon(
                    Icons.my_location_rounded,
                    color: _brandBlue,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),

          // 5. BOTTOM SHEET CLEAN KONFIRMASI TITIK PETA
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 16,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pilih ${widget.title}',
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            setState(() => _isSearchMode = true);
                            _searchFocus.requestFocus();
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _softBlueBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _brandBlue.withOpacity(0.3),
                              ),
                            ),
                            child: const Text(
                              'Cari',
                              style: TextStyle(
                                color: _brandBlue,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _softBlueBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: _brandBlue,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isReverseGeocoding
                                    ? 'Mendeteksi nama jalan...'
                                    : _placeTitle,
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _placeAddress,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _textSecondary,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                              if (distanceBadge.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  distanceBadge,
                                  style: const TextStyle(
                                    color: _brandBlue,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _isReverseGeocoding
                            ? null
                            : () {
                                Navigator.pop(context, {
                                  'name': _placeTitle,
                                  'address': _placeAddress,
                                  'latLng': _currentCenter,
                                });
                              },
                        child: const Text(
                          'Pilih Titik Lokasi Ini',
                          style: TextStyle(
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
}