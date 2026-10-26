import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';

class SearchView extends StatefulWidget {
  const SearchView({super.key});

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final Color _brandBlue = const Color(0xFF0085FF);
  final TextEditingController _searchController = TextEditingController();
  
  // MASUKIN API KEY GOOGLE MAPS LU DI SINI
  final String _googleApiKey = "AIzaSyBz4fScPshi6uFe9-mF5_X8vLiOsQ2tBKg"; 
  
  String _searchQuery = ""; 
  bool _isLoading = false;
  List<dynamic> _searchResults = [];
  
  Position? _myLocation; 
  Timer? _debounce; 

  @override
  void initState() {
    super.initState();
    _getUserLocation(); 
  }

  Future<void> _getUserLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high)
    );
    setState(() {
      _myLocation = position;
    });
  }

  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query);

    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isLoading = false;
      });
      return;
    }

    setState(() => _isLoading = true);

    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 1000), () {
      _cariPakaiGoogleMaps(query);
    });
  }

  // FUNGSI BARU: Nembak Google Places API
  Future<void> _cariPakaiGoogleMaps(String query) async {
    try {
      // Endpoint Google Maps Text Search API
      final url = Uri.parse('https://maps.googleapis.com/maps/api/place/textsearch/json?query=$query&key=$_googleApiKey&region=id');
      
      final response = await http.get(url);

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        
        // Google Maps bakal ngembaliin status 'OK' kalau ketemu
        if (data['status'] == 'OK') {
          setState(() {
            _searchResults = data['results'];
            _isLoading = false;
          });
        } else {
          setState(() {
            _searchResults = [];
            _isLoading = false;
          });
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // Menghitung Jarak Pakai Geolocator
  String _hitungJarak(double targetLat, double targetLon) {
    if (_myLocation == null) return "Menghitung..."; 

    double distanceInMeters = Geolocator.distanceBetween(
      _myLocation!.latitude, 
      _myLocation!.longitude, 
      targetLat, 
      targetLon
    );

    double distanceInKm = distanceInMeters / 1000;
    return "${distanceInKm.toStringAsFixed(1)} km"; 
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Container(
          height: 42,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: TextField(
            controller: _searchController,
            autofocus: true, 
            onChanged: _onSearchChanged, 
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              border: InputBorder.none,
              hintText: 'Cari layanan, resto, atau tujuan...',
              hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.cancel, color: Colors.grey, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged("");
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
      body: _searchQuery.isEmpty 
          ? _buildLayarKosong() 
          : _isLoading 
              ? _buildLoading() 
              : _buildDaftarHasil(),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: _brandBlue),
          const SizedBox(height: 16),
          Text('Melacak "$_searchQuery"...', style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildDaftarHasil() {
    if (_searchResults.isEmpty) {
      return Center(
        child: Text('Waduh, "$_searchQuery" nggak ketemu di Google Maps cuy!', style: const TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        var item = _searchResults[index];
        
        // Parsing data gaya Google Maps JSON
        String namaTempat = item['name'] ?? 'Lokasi'; 
        String alamatLengkap = item['formatted_address'] ?? ''; 
        
        // Ambil titik kordinat target dari JSON Google
        double lat = item['geometry']['location']['lat'];
        double lon = item['geometry']['location']['lng'];
        
        String jarak = _hitungJarak(lat, lon); 

        return InkWell(
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tujuan: $namaTempat')));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade100))),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _brandBlue.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Icons.location_on_rounded, color: _brandBlue, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(namaTempat, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E293B))),
                      const SizedBox(height: 4),
                      Text(alamatLengkap, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(jarak, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF10B981))), 
                    const SizedBox(height: 4),
                    const Text('dari kamu', style: TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLayarKosong() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pencarian Terakhir', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: [
              _buildSearchChip('Stasiun Jatibarang'),
              _buildSearchChip('Pasar Jatibarang'),
              _buildSearchChip('RSUD Indramayu'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchChip(String text) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 13, color: Colors.black87, fontWeight: FontWeight.w500)),
      backgroundColor: Colors.white,
      side: BorderSide(color: Colors.grey.shade300),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
      onPressed: () {
        _searchController.text = text;
        _onSearchChanged(text);
      },
    );
  }
}