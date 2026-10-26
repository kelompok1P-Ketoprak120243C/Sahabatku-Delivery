import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class MidtransWebView extends StatefulWidget {
  final String url; // URL Midtrans yang dikirim dari TopUpView

  const MidtransWebView({super.key, required this.url});

  @override
  State<MidtransWebView> createState() => _MidtransWebViewState();
}

class _MidtransWebViewState extends State<MidtransWebView> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    
    // Konfigurasi Browser & CCTV
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            setState(() {
              _isLoading = false; // Ilangin loading kalau web udah kebuka
            });
          },
          onNavigationRequest: (NavigationRequest request) {
            // 🚨 CCTV SUPER SENSITIF: Tangkap SEMUA URL yang depannya sahabatku://
            if (request.url.startsWith('sahabatku://')) {
              print("CCTV MENANGKAP PERGERAKAN! Langsung lempar ke layar sukses!");
              
              // Tutup paksa WebView dan lempar ke rute /success
              Navigator.pushReplacementNamed(context, '/success');
              
              return NavigationDecision.prevent; // Blokir URL aslinya biar gak error putih
            }
            return NavigationDecision.navigate; // Biarin url lain jalan normal
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url)); // Buka link Midtrans-nya
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Pembayaran', style: TextStyle(color: Colors.black87, fontSize: 16)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFF0085FF)),
            ),
        ],
      ),
    );
  }
}