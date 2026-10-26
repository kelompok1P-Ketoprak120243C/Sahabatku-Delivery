import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart'; 

class LocationPickerView extends StatefulWidget {
  final String title; 
  
  const LocationPickerView({super.key, required this.title});

  @override
  State<LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends State<LocationPickerView> {
  final TextEditingController _searchController = TextEditingController();
  
  List<dynamic> _placeList = [];
  Position? _myCurrentPosition; // Variabel penyimpan GPS Customer saat ini

  final String _googleApiKey = "AIzaSyBz4fScPshi6uFe9-mF5_X8vLiOsQ2tBKg";
  final Color brandBlue = const Color(0xFF0085FF); // Warna Biru Khas Sahabatku

  @override
  void initState() {
    super.initState();
    _fetchMyPositionInBackground(); // Tarik GPS diam-diam pas halaman kebuka
  }

  // Tarik GPS buat persiapan ngitung jarak
  Future<void> _fetchMyPositionInBackground() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.medium);
      setState(() {
        _myCurrentPosition = position;
      });
    } catch (e) {
      debugPrint("Gagal tarik GPS buat jarak: $e");
    }
  }

  void _useCurrentLocation() async {
    showDialog(context: context, barrierDismissible: false, builder: (_) => Center(child: CircularProgressIndicator(color: brandBlue)));

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;
      Navigator.pop(context); 
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('GPS lu belum nyala cuy!')));
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (!mounted) return;
        Navigator.pop(context); 
        return;
      }
    }

    Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    if (!mounted) return;
    Navigator.pop(context); 

    Navigator.pop(context, {
      'name': 'Lokasi Anda Saat Ini',
      'latLng': LatLng(position.latitude, position.longitude),
    });
  }

  void _getSuggestions(String input) async {
    if (input.isEmpty) {
      setState(() => _placeList = []);
      return;
    }

    // Panggil Autocomplete API Google
    String request = 'https://maps.googleapis.com/maps/api/place/autocomplete/json?input=$input&key=$_googleApiKey&components=country:id';
    
    var response = await http.get(Uri.parse(request));
    var data = json.decode(response.body);

    if (data['status'] == 'OK') {
      List<dynamic> predictions = data['predictions'];

      // Kalau posisi GPS udah dapet, tembak Place Details satu per satu buat nyari LatLng-nya dan ngitung jaraknya.
      // (Catatan: Ini agak boros API kalau ngetiknya panjang, tapi ini cara satu-satunya buat nampilin Jarak Live di daftar pencarian)
      if (_myCurrentPosition != null && predictions.isNotEmpty) {
        for (int i = 0; i < predictions.length; i++) {
          String placeId = predictions[i]['place_id'];
          // Tarik koordinat tempat hasil pencarian
          String detailReq = 'https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&fields=geometry&key=$_googleApiKey';
          try {
            var detailRes = await http.get(Uri.parse(detailReq));
            var detailData = json.decode(detailRes.body);
            if (detailData['status'] == 'OK') {
              double pLat = detailData['result']['geometry']['location']['lat'];
              double pLng = detailData['result']['geometry']['location']['lng'];

              // Hitung jarak (Meters)
              double distanceInMeters = Geolocator.distanceBetween(
                _myCurrentPosition!.latitude, _myCurrentPosition!.longitude,
                pLat, pLng
              );
              // Konversi ke KM (misal 2.4 km)
              predictions[i]['distance_km'] = (distanceInMeters / 1000).toStringAsFixed(1);
            }
          } catch (e) {
            // Biarkan kosong kalau gagal narik API details
          }
        }
      }

      if (mounted) {
        setState(() {
          _placeList = predictions;
        });
      }
    }
  }

  void _getPlaceDetails(String placeId, String description) async {
    showDialog(context: context, barrierDismissible: false, builder: (_) => Center(child: CircularProgressIndicator(color: brandBlue)));

    String request = 'https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&key=$_googleApiKey';
    var response = await http.get(Uri.parse(request));
    var data = json.decode(response.body);

    if (!mounted) return;
    Navigator.pop(context); 

    if (data['status'] == 'OK') {
      double lat = data['result']['geometry']['location']['lat'];
      double lng = data['result']['geometry']['location']['lng'];

      Navigator.pop(context, {
        'name': description,
        'latLng': LatLng(lat, lng),
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Text('Pilih ${widget.title}', style: const TextStyle(color: Colors.black87, fontSize: 16)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12)),
              child: TextField(
                controller: _searchController,
                autofocus: true, 
                onChanged: _getSuggestions, 
                decoration: InputDecoration(
                  hintText: 'Cari nama tempat atau alamat...',
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear, color: Colors.grey, size: 20),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _placeList = []);
                    },
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
          
          if (_searchController.text.isEmpty)
            ListTile(
              leading: Icon(Icons.my_location, color: brandBlue),
              title: Text('Gunakan Lokasi Anda Saat Ini', style: TextStyle(fontWeight: FontWeight.bold, color: brandBlue)),
              onTap: _useCurrentLocation,
            ),
          if (_searchController.text.isEmpty)
            const Divider(height: 1),
          
          Expanded(
            child: ListView.separated(
              itemCount: _placeList.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                String mainText = _placeList[index]['structured_formatting']['main_text'] ?? '';
                String secondaryText = _placeList[index]['structured_formatting']['secondary_text'] ?? '';
                String placeId = _placeList[index]['place_id'];
                // Tangkap data jarak yang sudah dihitung sebelumnya
                String distanceText = _placeList[index]['distance_km'] != null ? '${_placeList[index]['distance_km']} km' : '';

                return ListTile(
                  // 1. Ubah warna ikon lokasi jadi warna biru Sahabatku
                  leading: Icon(Icons.location_on, color: brandBlue), 
                  title: Text(mainText, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(secondaryText, style: const TextStyle(fontSize: 12, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
                  // 2. Tambahkan informasi kilometer di sisi kanan
                  trailing: Text(distanceText, style: const TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.bold)),
                  onTap: () {
                    _getPlaceDetails(placeId, mainText);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}