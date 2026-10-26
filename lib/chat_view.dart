import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ChatView extends StatelessWidget {
  const ChatView({super.key});

  @override
  Widget build(BuildContext context) {
    // Ambil ID Customer yang lagi login
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: const Text('Pesan', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // ==========================================
          // 🟢 KARTU PUSAT BANTUAN (CHAT CS)
          // ==========================================
          Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
                child: const Icon(Icons.support_agent, color: Colors.blue),
              ),
              title: const Text('Pusat Bantuan CS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              subtitle: Text('Punya kendala? Hubungi Mimin.', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              trailing: const Icon(Icons.chevron_right, color: Colors.grey),
              onTap: () {
                // TODO: Arahkan ke halaman Chat CS buatan lu
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fitur Chat CS sedang disiapkan!')));
              },
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Chat Aktif', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
            ),
          ),
          const SizedBox(height: 8),

          // ==========================================
          // 🟡 DAFTAR CHAT DENGAN DRIVER (DARI FIREBASE)
          // ==========================================
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('driver_chats') // Pastikan nama collection lu ini
                  .where('customer_id', isEqualTo: currentUid)
                  .orderBy('last_updated', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                // Tangkap error kalau butuh bikin Index Firebase
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Text("Perlu Index Firebase cuy!\n\n${snapshot.error}", style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                    )
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                // Tampilan kalau lagi nggak ada chat sama driver
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text('Belum ada pesan dengan driver.', style: TextStyle(color: Colors.grey.shade500, fontSize: 16)),
                      ],
                    ),
                  );
                }

                // Tampilan kalau ada chat masuk
                return ListView.builder(
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    var data = snapshot.data!.docs[index].data() as Map<String, dynamic>;
                    String driverName = data['driver_name'] ?? 'Driver Sahabatku';
                    String lastMessage = data['last_message'] ?? '...';
                    bool isUnread = data['unread_by_customer'] ?? false;
                    
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8, left: 16, right: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 5, offset: const Offset(0, 2))],
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.green,
                          child: Icon(Icons.motorcycle, color: Colors.white),
                        ),
                        title: Text(driverName, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(lastMessage, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: isUnread 
                          ? const CircleAvatar(radius: 5, backgroundColor: Colors.red) 
                          : null,
                        onTap: () {
                            // TODO: Buka ruang chat dengan driver
                        },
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
  }
}