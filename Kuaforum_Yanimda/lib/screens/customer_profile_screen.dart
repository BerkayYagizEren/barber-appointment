// lib/screens/customer_profile_screen.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// ---- Renk paleti ----
const kBg = Color(0xFF0D0D0D);
const kCard = Color(0xFF161616);
const kBorder = Color(0xFF2A2A2A);
const kText = Colors.white;
const kMuted = Colors.white70;

// Sarı tonları
const kAccentYellow = Color(0xFFFFD54F);
const kAccentOrange = Color(0xFFFFB300);

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _surname = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  int _loyalty = 100; // 0..100
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        if (mounted) {
          setState(() => _loading = false);
          _showSnack('Devam etmek için giriş yapın.');
        }
        return;
      }

      await _applyNoShowPenalties();
      await _load();
    } catch (e) {
      debugPrint('Profile init error: $e');
      if (mounted) {
        _showSnack('Profil yüklenemedi.');
        setState(() => _loading = false);
      }
    }
  }

  /// Hata/mesaj SnackBar
  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Geçmiş randevularda check-in yoksa sadakat -5
  Future<void> _applyNoShowPenalties() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return;

    final db = FirebaseFirestore.instance;
    final now = DateTime.now();
    final threeMonthsAgo = now.subtract(const Duration(days: 90));

    try {
      final snap = await db
          .collection('appointments')
          .where('customerEmail', isEqualTo: email)
          .where('endAt', isLessThan: Timestamp.fromDate(now))
          .where('endAt', isGreaterThan: Timestamp.fromDate(threeMonthsAgo))
          .get();

      final batch = db.batch();
      int penaltyCount = 0;

      for (final doc in snap.docs) {
        final data = doc.data();
        final checkedInAt = data['checkedInAt'];
        final penalized = (data['penalizedForNoShow'] == true);
        final status = (data['status'] ?? '').toString();

        final isOutstanding =
            (checkedInAt == null) && !penalized && (status == 'pending' || status == 'approved');

        if (isOutstanding) {
          penaltyCount++;
          batch.set(
            doc.reference,
            {
              'status': 'no_show',
              'penalizedForNoShow': true,
              'penalizedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
      }

      if (penaltyCount > 0) {
        await db.runTransaction((tx) async {
          final userRef = db.collection('users').doc(email);
          final userSnap = await tx.get(userRef);
          final current = (userSnap.data()?['Loyalty'] is int)
              ? userSnap.data()!['Loyalty'] as int
              : 100;
          final next = (current - 5 * penaltyCount).clamp(0, 100);
          tx.set(userRef, {'Loyalty': next}, SetOptions(merge: true));
        });

        await batch.commit();
      }
    } catch (e) {
      debugPrint('applyNoShowPenalties error: $e');
    }
  }

  Future<void> _load() async {
    try {
      final email = FirebaseAuth.instance.currentUser!.email!;
      _email.text = email;
      final doc = await FirebaseFirestore.instance.collection('users').doc(email).get();

      final data = doc.data() ?? {};
      _name.text = (data['Name'] ?? data['firstName'] ?? '').toString();
      _surname.text = (data['Surname'] ?? data['lastName'] ?? '').toString();
      _phone.text = (data['Phone'] ?? '').toString();

      final l = data['Loyalty'];
      _loyalty = (l is int) ? l.clamp(0, 100) : 100;

      if (l == null) {
        await FirebaseFirestore.instance.collection('users').doc(email).set(
          {'Loyalty': _loyalty},
          SetOptions(merge: true),
        );
      }
    } catch (e) {
      debugPrint('load profile error: $e');
      if (mounted) _showSnack('Profil okunamadı.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final email = FirebaseAuth.instance.currentUser!.email!;
      await FirebaseFirestore.instance.collection('users').doc(email).set({
        'Name': _name.text.trim(),
        'Surname': _surname.text.trim(),
        'Phone': _phone.text.trim(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      _showSnack('Profil güncellendi.');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Hata: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _surname.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  InputDecoration _input(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: kMuted),
    enabledBorder: OutlineInputBorder(
      borderSide: const BorderSide(color: kBorder),
      borderRadius: BorderRadius.circular(12),
    ),
    focusedBorder: OutlineInputBorder(
      borderSide: const BorderSide(color: kAccentOrange, width: 1.2),
      borderRadius: BorderRadius.circular(12),
    ),
    filled: true,
    fillColor: kCard,
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: kBg,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white), // geri ok beyaz
        title: const Text('Profil', style: TextStyle(color: kText)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: kText),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
              }
            },
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                // --- Loyalty gauge kartı ---
                Container(
                  decoration: BoxDecoration(
                    color: kCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kBorder),
                    boxShadow: [
                      BoxShadow(
                        color: kAccentYellow.withOpacity(.15),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Row(
                    children: [
                      _LoyaltyGauge(value: _loyalty / 100.0, size: 120, stroke: 16),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Sadakat Puanı',
                              style: TextStyle(color: kMuted, fontSize: 13, letterSpacing: .3),
                            ),
                            Text(
                              '$_loyalty / 100',
                              style: const TextStyle(
                                color: kText,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Randevuya gelinmediğinde berberiniz sizin sadakat puanınızda değişiklik yapabilir.',
                              style: TextStyle(color: kMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // --- Form kartı ---
                Container(
                  decoration: BoxDecoration(
                    color: kCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kBorder),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _name,
                          decoration: _input('Ad'),
                          validator: (v) => (v == null || v.isEmpty) ? 'Zorunlu' : null,
                          style: const TextStyle(color: kText),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _surname,
                          decoration: _input('Soyad'),
                          validator: (v) => (v == null || v.isEmpty) ? 'Zorunlu' : null,
                          style: const TextStyle(color: kText),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: _input('Telefon'),
                          validator: (v) {
                            if (v == null || v.isEmpty) return null;
                            final reg = RegExp(r'^[0-9]{10,11}$');
                            if (!reg.hasMatch(v)) return 'Geçerli telefon girin';
                            return null;
                          },
                          style: const TextStyle(color: kText),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _email,
                          readOnly: true,
                          decoration: _input('E-posta (değiştirilemez)'),
                          style: const TextStyle(color: kMuted),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _saving ? null : _save,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: Colors.black12),
                              ),
                              elevation: 2,
                            ),
                            child: _saving
                                ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(),
                            )
                                : const Text(
                              'Kaydet',
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gradient dairesel gösterge
class _LoyaltyGauge extends StatelessWidget {
  final double value; // 0..1
  final double size;
  final double stroke;

  const _LoyaltyGauge({required this.value, this.size = 120, this.stroke = 14});

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size.square(size), painter: _GaugePainter(progress: v, stroke: stroke)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${(v * 100).round()}%',
                style: const TextStyle(color: kText, fontWeight: FontWeight.w900, fontSize: 22),
              ),
              const SizedBox(height: 2),
              const Text(
                'SADAKAT', // TR
                style: TextStyle(color: kMuted, fontSize: 11, letterSpacing: 1.1),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double progress; // 0..1
  final double stroke;

  _GaugePainter({required this.progress, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.width / 2) - stroke / 2;

    // Track
    final bgPaint = Paint()
      ..color = kBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, bgPaint);

    // Gradient yay
    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * progress;
    final start = -math.pi / 2;

    final gradient = SweepGradient(
      startAngle: 0,
      endAngle: 2 * math.pi,
      colors: const [kAccentYellow, kAccentOrange],
    ).createShader(rect);

    final fgPaint = Paint()
      ..shader = gradient
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;

    canvas.drawArc(rect, start, sweep, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.progress != progress || old.stroke != stroke;
}
