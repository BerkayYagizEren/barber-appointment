// lib/screens/customer_profile_admin_screen.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// ---- Palet (AdminAppointments ile uyumlu) ----
const Color kBg = Color(0xFF0D0D0D);
const Color kCard = Color(0xFF161616);
const Color kText = Colors.white;
const Color kMuted = Colors.white70;
const Color kBorder = Color(0xFF2A2A2A);
const Color kAccent = Color(0xFFE9D46B);

class CustomerProfileAdminScreen extends StatefulWidget {
  const CustomerProfileAdminScreen({super.key, required this.customerEmail});
  final String customerEmail;

  @override
  State<CustomerProfileAdminScreen> createState() => _CustomerProfileAdminScreenState();
}

class _CustomerProfileAdminScreenState extends State<CustomerProfileAdminScreen> {
  final _db = FirebaseFirestore.instance;

  bool _loading = true;
  bool _saving = false;
  int _loyalty = 100;

  // salt okunur alanlar
  String _name = '';
  String _surname = '';
  String _phone = '';
  String _email = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final doc = await _db.collection('users').doc(widget.customerEmail).get();
      final data = doc.data() ?? {};
      setState(() {
        _email = widget.customerEmail;
        _name = (data['Name'] ?? data['firstName'] ?? '').toString();
        _surname = (data['Surname'] ?? data['lastName'] ?? '').toString();
        _phone = (data['Phone'] ?? '').toString();
        final l = data['Loyalty'];
        _loyalty = (l is int) ? l.clamp(0, 100) : (l is num ? l.toInt().clamp(0, 100) : 100);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil alınamadı: $e')),
      );
    }
  }

  Future<void> _saveLoyalty() async {
    setState(() => _saving = true);
    try {
      await _db.collection('users').doc(widget.customerEmail).set(
        {'Loyalty': _loyalty},
        SetOptions(merge: true),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sadakat puanı güncellendi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaydedilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: kBg,
        body: Center(child: CircularProgressIndicator(color: kAccent)),
      );
    }

    final fullName = [_name, _surname].where((e) => e.trim().isNotEmpty).join(' ').trim();
    final initials = _initials(fullName.isNotEmpty ? fullName : _email);

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white), // ← geri düğmesi beyaz
        title: const Text('Müşteri Profili', style: TextStyle(color: kText)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                // Header card
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: kCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kBorder),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: kBg,
                        child: Text(
                          initials,
                          style: const TextStyle(color: kAccent, fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fullName.isEmpty ? '—' : fullName,
                                style: const TextStyle(color: kText, fontWeight: FontWeight.w700, fontSize: 16)),
                            const SizedBox(height: 4),
                            Text(_email, style: const TextStyle(color: kMuted, fontSize: 12)),
                            if (_phone.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(_phone, style: const TextStyle(color: kMuted, fontSize: 12)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Sadakat kartı (tek düzenlenebilir alan)
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: kCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kBorder),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Sadakat', style: TextStyle(color: kMuted, fontSize: 12, letterSpacing: .4)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _Gauge(value: _loyalty / 100.0, size: 110, stroke: 14),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '$_loyalty ',
                                        style: const TextStyle(
                                          color: kText,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 22,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: '/ 100',
                                        style: TextStyle(color: kMuted, fontSize: 14),
                                      ),
                                    ],
                                  ),
                                ),
                                Slider(
                                  value: _loyalty.toDouble(),
                                  min: 0,
                                  max: 100,
                                  divisions: 100,
                                  label: _loyalty.toString(),
                                  activeColor: kAccent,
                                  onChanged: (v) => setState(() => _loyalty = v.round()),
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: OutlinedButton.icon(
                                    onPressed: _saving ? null : _saveLoyalty,
                                    icon: _saving
                                        ? const SizedBox(
                                        width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                        : const Icon(Icons.save_outlined, color: kText),
                                    label: Text(
                                      _saving ? 'Kaydediliyor...' : 'Kaydet',
                                      style: const TextStyle(color: kText),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: kAccent),
                                      foregroundColor: kText,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Not: Bu ekranda yalnızca sadakat puanı güncellenebilir. Diğer bilgiler müşterinin kendi profilinden değiştirilebilir.',
                        style: TextStyle(color: kMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _initials(String nameOrEmail) {
    final base = nameOrEmail.trim();
    if (base.contains(' ')) {
      final parts = base.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
      if (parts.length >= 2) return (parts.first[0] + parts.last[0]).toUpperCase();
      return parts.first[0].toUpperCase();
    }
    if (base.contains('@')) return base.split('@').first.substring(0, 1).toUpperCase();
    return base.substring(0, 1).toUpperCase();
  }
}

/// Basit dairesel gauge (kAccent ile)
class _Gauge extends StatelessWidget {
  const _Gauge({required this.value, this.size = 110, this.stroke = 14});
  final double value; // 0..1
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GaugePainter(progress: v, stroke: stroke),
        child: Center(
          child: Text(
            '${(v * 100).round()}%',
            style: const TextStyle(color: kText, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double progress;
  final double stroke;
  _GaugePainter({required this.progress, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (size.width / 2) - stroke / 2;

    final track = Paint()
      ..color = kBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(c, r, track);

    final sweep = 2 * math.pi * progress;
    final start = -math.pi / 2;

    final arc = Paint()
      ..color = kAccent
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), start, sweep, false, arc);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.progress != progress || old.stroke != stroke;
}
