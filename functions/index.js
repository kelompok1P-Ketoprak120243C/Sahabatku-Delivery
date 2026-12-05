const functions = require("firebase-functions");
const admin = require("firebase-admin");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const nodemailer = require("nodemailer");
const midtransClient = require("midtrans-client");

admin.initializeApp();

const snap = new midtransClient.Snap({
  isProduction: process.env.MIDTRANS_IS_PRODUCTION === "true",
  serverKey: process.env.MIDTRANS_SERVER_KEY || "",
  clientKey: process.env.MIDTRANS_CLIENT_KEY || ""
});

// ==========================================
// KONFIGURASI EMAIL LUPA PASSWORD
// ==========================================
const transporter = nodemailer.createTransport({
  service: "gmail",
  auth: {
    user: process.env.SMTP_EMAIL || "",
    pass: process.env.SMTP_APP_PASSWORD || ""
  }
});

// ==========================================
// FUNGSI 1: PEMBUAT TOKEN & LINK PEMBAYARAN
// ==========================================
exports.createTopUpToken = functions.https.onCall(async (data, context) => {
  let rawNominal = 0;
  
  if (data && data.nominal) {
    rawNominal = data.nominal;
  } else if (data && data.data && data.data.nominal) {
    rawNominal = data.data.nominal;
  } else if (typeof data === 'number') {
    rawNominal = data; 
  }

  const nominal = parseInt(rawNominal, 10);

  if (!nominal || nominal < 10000) {
    throw new functions.https.HttpsError(
      "invalid-argument", 
      `Gagal baca nominal. Data asli dari HP: ${JSON.stringify(data)}`
    );
  }

  // 🛡️ JALUR PRO: Tangkap UID dari aplikasi Flutter atau dari sistem Login
  let uid = null;
  let email = "user@sahabatkudelivery.com";

  if (data && data.uid) {
    uid = data.uid; // Prioritaskan tangkap dari Flutter langsung
    email = data.email || email;
  } else if (data && data.data && data.data.uid) {
    uid = data.data.uid;
    email = data.data.email || email;
  } else if (context && context.auth) {
    uid = context.auth.uid; // Jalur normal kalau App Check aman
    email = context.auth.token.email;
  }

  // Kalau gagal dapat UID dari mana-mana, tolak transaksinya!
  if (!uid) {
    throw new functions.https.HttpsError(
      "unauthenticated", 
      "Akses ditolak! UID pengguna tidak ditemukan, pastikan sudah login."
    );
  }

  const orderId = `TOPUP-${uid}-${Date.now()}`;

  const parameter = {
    transaction_details: {
      order_id: orderId,
      gross_amount: nominal,
    },
    customer_details: {
      email: email,
    },
    callbacks: {
      finish: "sahabatku://success"
    }
  };

  try {
    const transaction = await snap.createTransaction(parameter);
    return {
      token: transaction.token,
      redirect_url: transaction.redirect_url,
      order_id: orderId
    };
  } catch (error) {
    console.error("Gagal membuat token:", error);
    const detailError =
    error?.ApiResponse?.error_messages?.join(", ") ||
    error?.message ||
    "Gagal menghubungi Midtrans.";
    throw new functions.https.HttpsError("internal", detailError);
  }
});


// ==========================================
// FUNGSI 2: WEBHOOK PENERIMA LAPORAN MIDTRANS
// ==========================================
exports.midtransWebhook = functions.https.onRequest(async (req, res) => {
  const data = req.body;
  const orderId = data.order_id;
  const transactionStatus = data.transaction_status;
  const fraudStatus = data.fraud_status;
  const nominal = parseInt(data.gross_amount, 10);

  console.log(`Terima notifikasi untuk Order ID: ${orderId}, Status: ${transactionStatus}`);

  if (transactionStatus === 'capture' || transactionStatus === 'settlement') {
    if (fraudStatus === 'accept' || !fraudStatus) {
      
      try {
        const uid = orderId.split('-')[1];
        
        // 👇 UPDATE 1: Pakai getFirestore() yang modern 👇
        const db = getFirestore(); 
        const userRef = db.collection('customers').doc(uid); 

        // 👇 UPDATE 2: Pakai FieldValue.increment yang modern 👇
        await userRef.set({
          saldo: FieldValue.increment(nominal) 
        }, { merge: true });

        console.log(`✅ SUKSES: Saldo Rp ${nominal} masuk ke akun UID: ${uid}`);
      } catch (error) {
        console.error("❌ GAGAL nambah saldo ke database:", error);
      }
    }
  }

  res.status(200).send('OK');
});

// ==========================================
// FUNGSI 3: KIRIM OTP RESET PASSWORD
// ==========================================
exports.requestPasswordReset = functions.https.onCall(async (data, context) => {
    try {
        const email = data.email || (data.data && data.data.email);
        
        if (!email) {
            throw new functions.https.HttpsError('invalid-argument', 'Email gagal dibaca oleh server!');
        }

        let user;
        try {
            user = await getAuth().getUserByEmail(email);
        } catch (err) {
            if (err.code === 'auth/user-not-found') {
                throw new functions.https.HttpsError('not-found', 'Akun tidak ditemukan di database.');
            }
            throw err; 
        }

        const otp = Math.floor(100000 + Math.random() * 900000).toString();

        // 👇 Diperbarui menggunakan getFirestore() 👇
        await getFirestore().collection('otp_requests').doc(email).set({
            otp: otp,
            expiresAt: new Date(Date.now() + 10 * 60000) 
        });

        // Kodingan HTML keren untuk desain email
        const emailHtml = `
        <div style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 16px; overflow: hidden; box-shadow: 0 4px 6px rgba(0,0,0,0.05);">
            <!-- BAGIAN BANNER GAMBAR -->
            <!-- 👇 Lu bisa ganti link src di bawah ini pakai link gambar banner Sahabatku lu sendiri 👇 -->
            <img src="https://firebasestorage.googleapis.com/v0/b/sahabatku-delivery.firebasestorage.app/o/Gemini_Generated_Image_66kw6k66kw6k66kw.jpeg?alt=media&token=e318bf11-83de-4b71-8132-a6ba2e549726" alt="Sahabatku Delivery Banner" style="width: 100%; height: 180px; object-fit: cover; display: block;" />

            <!-- BAGIAN ISI KONTEN -->
            <div style="padding: 32px; background-color: #ffffff;">
                <h2 style="color: #1A1D26; margin-top: 0; font-size: 24px;">Halo, Sahabat! 👋</h2>
                <p style="color: #4B5563; font-size: 16px; line-height: 1.6;">
                    Kami menerima permintaan untuk mereset kata sandi akun <b>Sahabatku Delivery</b> Anda. Berikut adalah kode OTP rahasia Anda:
                </p>

                <!-- KOTAK OTP YANG MENCOLOK -->
                <div style="text-align: center; margin: 32px 0;">
                    <span style="display: inline-block; padding: 16px 32px; font-size: 36px; font-weight: 900; color: #0085FF; background-color: #F0F8FF; border: 2px dashed #0085FF; border-radius: 12px; letter-spacing: 8px;">
                        ${otp}
                    </span>
                </div>

                <p style="color: #EF4444; font-size: 15px; font-weight: 700; text-align: center; margin-bottom: 24px;">
                    ⏳ Kode ini akan hangus dalam 10 menit.
                </p>

                <p style="color: #6B7280; font-size: 14px; line-height: 1.5; padding-top: 16px; border-top: 1px solid #e5e7eb;">
                    Jika Anda tidak pernah meminta reset password, abaikan email ini. Keamanan akun Anda tetap terjaga.
                </p>
            </div>

            <!-- BAGIAN FOOTER -->
            <div style="background-color: #F8FAFC; padding: 20px; text-align: center; border-top: 1px solid #e5e7eb;">
                <p style="color: #94A3B8; font-size: 12px; margin: 0; font-weight: 600;">
                    &copy; ${new Date().getFullYear()} Sahabatku Delivery. All rights reserved.
                </p>
            </div>
        </div>
        `;

        // Eksekusi kirim email pakai format HTML
        await transporter.sendMail({
            from: '"Sahabatku Delivery" <noreply@sahabatku.com>',
            to: email,
            subject: '🔒 Kode OTP Reset Password - Sahabatku',
            html: emailHtml // 👈 Ini kunci utamanya cuy, kita pakai 'html' bukan 'text' lagi
        });

        return { success: true };
    } catch (error) {
        throw new functions.https.HttpsError('internal', error.message || 'Terjadi kesalahan sistem');
    }
});

// ==========================================
// FUNGSI 4: UBAH PASSWORD VIA OTP
// ==========================================
exports.resetPasswordWithOtp = functions.https.onCall(async (data, context) => {
    try {
        const email = data.email || (data.data && data.data.email);
        const otp = data.otp || (data.data && data.data.otp);
        const newPassword = data.newPassword || (data.data && data.data.newPassword);

        if (!email || !otp || !newPassword) {
            throw new functions.https.HttpsError('invalid-argument', 'Data dari aplikasi tidak lengkap!');
        }

        // 👇 Diperbarui menggunakan getFirestore() 👇
        const doc = await getFirestore().collection('otp_requests').doc(email).get();
        
        if(!doc.exists || String(doc.data().otp) !== String(otp)) {
            throw new functions.https.HttpsError('invalid-argument', 'Kode OTP salah!');
        }
        if(doc.data().expiresAt.toDate() < new Date()) {
            throw new functions.https.HttpsError('invalid-argument', 'Kode OTP sudah kadaluarsa!');
        }

        const user = await getAuth().getUserByEmail(email);
        await getAuth().updateUser(user.uid, { password: newPassword });
        
        // 👇 Diperbarui menggunakan getFirestore() 👇
        await getFirestore().collection('otp_requests').doc(email).delete();

        return { success: true };
    } catch (error) {
        throw new functions.https.HttpsError('internal', error.message || 'Gagal mereset sandi');
    }
});

// ==========================================================
// FUNGSI 5: PUSH NOTIFICATION CHAT OTOMATIS (GEN 2)
// ==========================================================
const { onDocumentCreated } = require('firebase-functions/v2/firestore'); 
const { getMessaging } = require('firebase-admin/messaging');

exports.kirimNotifChatOtomatis = onDocumentCreated('orders/{orderId}/chats/{chatId}', async (event) => {
    
    const snap = event.data;
    if (!snap) return;

    const chatData = snap.data();
    const orderId = event.params.orderId;

    const sender = chatData.sender; 
    const pesan = chatData.message;

    const orderRef = getFirestore().collection('orders').doc(orderId);
    const orderDoc = await orderRef.get();
    
    if (!orderDoc.exists) return console.log('Order tidak ditemukan');
    const order = orderDoc.data();

    let targetUserId;
    let targetCollection;
    let titleNotif;

    // LOGIKA YANG UDAH DISESUAIKAN DENGAN NAMA TABEL
    if (sender === 'driver') {
        targetUserId = order.id_customer; 
        targetCollection = 'customers'; 
        titleNotif = 'Pesan baru dari Driver';
    } else {
        targetUserId = order.id_driver; 
        targetCollection = 'active_drivers'; 
        titleNotif = 'Pesan baru dari Customer';
    }

    if (!targetUserId) return console.log('Target user ID kosong');

    const userDoc = await getFirestore().collection(targetCollection).doc(targetUserId).get();
    if (!userDoc.exists) return console.log('Data user tidak ada di koleksi ' + targetCollection);
    
    //CEK DUA-DUANYA BIAR AMAN (Karena di database namanya fcm_token)
    const fcmToken = userDoc.data().fcm_token || userDoc.data().fcmToken;

    if (!fcmToken) return console.log('User belum punya FCM Token');

    const messagePayload = {
        token: fcmToken,
        notification: {
            title: titleNotif,
            body: pesan, 
        },
        data: {
            click_action: 'FLUTTER_NOTIFICATION_CLICK',
            orderId: orderId,
            type: 'chat_message'
        }
    };

    try {
        await getMessaging().send(messagePayload);
        console.log('Notif chat sukses dikirim ke', sender === 'driver' ? 'Customer' : 'Driver');
    } catch (error) {
        console.error('Gagal kirim notif chat:', error);
    }
});

// ==========================================================
// FUNGSI 6: PUSH NOTIFICATION BROADCAST / PROMO (GEN 2)
// ==========================================================
exports.sendPushNotification = onDocumentCreated('notifications/{docId}', async (event) => {
    const snap = event.data;
    if (!snap) return;

    const data = snap.data();

    // Tentukan topik tujuan berdasarkan target dari Admin (customers / drivers / all)
    const rawTarget = (data.target || "customers").toLowerCase();
    let topic = "customers";
    if (rawTarget === "drivers") topic = "drivers";
    if (rawTarget === "all" || rawTarget === "semua") topic = "all";

    const title = data.judul || data.title || "Info & Promo Sahabatku";
    const body = data.pesan || data.body || "";
    const imageUrl = data.image_url && data.image_url.trim() !== "" ? data.image_url.trim() : undefined;

    const messagePayload = {
        topic: topic,
        notification: {
            title: title,
            body: body,
            ...(imageUrl ? { imageUrl: imageUrl } : {}),
        },
        android: {
            priority: "high",
            notification: {
                channelId: "sahabatku_high_channel",
                sound: "default",
                defaultVibrateTimings: true,
                ...(imageUrl ? { imageUrl: imageUrl } : {}),
            },
        },
        data: {
            kategori: (data.kategori || "PROMO").toString(),
            image_url: imageUrl || "",
            click_action: "FLUTTER_NOTIFICATION_CLICK",
        },
    };

    try {
        await getMessaging().send(messagePayload);
        console.log(`✅ Push Notification "${title}" berhasil dikirim ke topik [${topic}]`);
    } catch (error) {
        console.error('❌ Gagal kirim push notification broadcast:', error);
    }
});