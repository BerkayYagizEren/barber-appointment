import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// Senin mevcut ekranların:
import 'screens/login_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/customer_dashboard_screen.dart';

class AppGate extends StatefulWidget {
  const AppGate({super.key});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  @override
  Widget build(BuildContext context) {
    // 1) Auth durumunu dinle
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges(),
      builder: (context, snap) {
        // İlk bağlantı beklenirken
        if (snap.connectionState == ConnectionState.waiting) {
          return const _GateLoading(text: 'Giriş kontrol ediliyor…');
        }

        // Oturum yok → Login
        final user = snap.data;
        if (user == null) {
          return const LoginScreen();
        }

        // (Opsiyonel) email doğrulaması kullanacaksan aç
        // if (!user.emailVerified) {
        //   return const VerifyEmailScreen();
        // }

        // 2) Rol bilgisini tek seferlik çek
        final docId = user.email!;
        final docRef = _db.collection('users').doc(docId);

        return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: docRef.get(),
          builder: (context, roleSnap) {
            if (roleSnap.connectionState == ConnectionState.waiting) {
              return const _GateLoading(text: 'Yukleniyor…');
            }
            if (roleSnap.hasError) {
              return _GateError(
                message: 'Rol bilgisi alınamadı.',
                onRetry: () => setState(() {}),
              );
            }

            final data = roleSnap.data?.data();

            // Kullanıcı dokümanı yoksa varsayılanı müşteri yapabilir
            // veya bir profil-kurulum sayfasına yönlendirebilirsin.
            if (data == null) {
              return const CustomerDashboardScreen();
            }

            // Senin şeman: users/{email} → Barber: true/false
            final isBarber = (data['Barber'] == true);

            // 3) Doğru dashboard'ı döndür
            if (isBarber) {
              return const AdminDashboardScreen();
            } else {
              return const CustomerDashboardScreen();
            }
          },
        );
      },
    );
  }
}

// Basit loading/error görünümleri
class _GateLoading extends StatelessWidget {
  const _GateLoading({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(text),
        ]),
      ),
    );
  }
}

class _GateError extends StatelessWidget {
  const _GateError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(message),
          const SizedBox(height: 8),
          FilledButton(onPressed: onRetry, child: const Text('Tekrar dene')),
        ]),
      ),
    );
  }
}
