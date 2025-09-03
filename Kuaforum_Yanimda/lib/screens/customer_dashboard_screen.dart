import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'customer_profile_screen.dart';
import 'my_appointments_screen.dart';
import 'book_appointment_screen.dart';

class CustomerDashboardScreen extends StatefulWidget {
  const CustomerDashboardScreen({super.key});

  @override
  State<CustomerDashboardScreen> createState() => _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState extends State<CustomerDashboardScreen> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  // --------- Inline renk paleti ---------
  static const _bg = Color(0xFF0D0D0D);
  static const _card = Color(0xFF161616);
  static const _border = Color(0xFF2A2A2A);
  static const _text = Colors.white;
  static const _muted = Colors.white70;
  static const _accent = Color(0xFFE9D46B);

  // butonlar (beyaz tabanlı)
  static const _btnBg = Colors.white;
  static const _btnText = Colors.black;
  static const _btnIcon = Colors.black;
  static const _btnBorder = Colors.black12;

  Stream<DocumentSnapshot<Map<String, dynamic>>>? _userStream() {
    final u = _auth.currentUser;
    if (u == null || u.email == null) return null;
    return _db.collection('users').doc(u.email!).snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        title: const Text(
          'Müşteri Paneli',
          style: TextStyle(color: _text, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Çıkış Yap',
            onPressed: () async {
              await _auth.signOut();
              if (!mounted) return;
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
            icon: const Icon(Icons.logout, color: _text),
          ),
        ],
      ),

      // ---- OVERFLOW FIX + ORTALAMA ----
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: _userStream(),
                      builder: (context, snap) {
                        final data = snap.data?.data() ?? {};
                        final name = _displayName(
                          first: (data['firstName'] ?? data['Name'] ?? '').toString(),
                          last: (data['lastName'] ?? data['Surname'] ?? '').toString(),
                          display: (data['displayName'] ?? '').toString(),
                          emailFallback: user?.email ?? 'Kullanıcı',
                        );
                        final initials = _initials(name);

                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // avatar
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: _accent.withOpacity(.25), width: 1.2),
                                boxShadow: [
                                  BoxShadow(
                                    color: _accent.withOpacity(.14),
                                    blurRadius: 22,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 44,
                                backgroundColor: _card,
                                child: Text(
                                  initials,
                                  style: const TextStyle(
                                    color: _accent,
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              name,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _text,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user?.email ?? '',
                              style: const TextStyle(color: _muted, fontSize: 13),
                            ),
                            const SizedBox(height: 28),

                            // kart + butonlar
                            Container(
                              decoration: BoxDecoration(
                                color: _card,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: _border),
                                boxShadow: [
                                  BoxShadow(
                                    color: _accent.withOpacity(.08),
                                    blurRadius: 18,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  _primaryButton(
                                    label: 'Profilim',
                                    icon: Icons.person_outline,
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const CustomerProfileScreen(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _primaryButton(
                                    label: 'Randevularım',
                                    icon: Icons.event_available_outlined,
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const MyAppointmentsScreen(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _primaryButton(
                                    label: 'Randevu Al',
                                    icon: Icons.add_circle_outline,
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const BookAppointmentScreen(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20), // altta boşluk
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ----- helpers -----
  static String _displayName({
    required String first,
    required String last,
    required String display,
    required String emailFallback,
  }) {
    final f = first.trim(), l = last.trim(), d = display.trim();
    if (f.isNotEmpty && l.isNotEmpty) return '$f $l';
    if (d.isNotEmpty) return d;
    if (emailFallback.contains('@')) return emailFallback.split('@').first;
    return emailFallback;
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'K';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  static Widget _primaryButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, color: _btnIcon),
        label: Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: _btnText,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _btnBg,
          elevation: 2,
          shadowColor: _accent.withOpacity(.15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _btnBorder),
          ),
        ),
      ),
    );
  }
}
