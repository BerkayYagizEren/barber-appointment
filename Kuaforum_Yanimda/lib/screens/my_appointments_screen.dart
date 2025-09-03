// lib/screens/my_appointments_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// ---- Palet ----
const kBg = Color(0xFF0D0D0D);
const kCard = Color(0xFF161616);
const kBorder = Color(0xFF2A2A2A);
const kText = Colors.white;
const kMuted = Colors.white70;
const kAccent = Color(0xFFE9D46B);

enum _Filter { upcoming, past, pending, all }

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  _Filter _filter = _Filter.upcoming;
  bool _posting = false; // dialog sırasında disable için

  @override
  Widget build(BuildContext context) {
    final email = _auth.currentUser!.email!;
    final stream = _db
        .collection('users')
        .doc(email)
        .collection('appointments')
        .orderBy('startAt', descending: true)
        .snapshots();

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white), // geri butonu beyaz
        title: const Text('Randevularım', style: TextStyle(color: kText)),
        actions: [
          PopupMenuButton<_Filter>(
            icon: const Icon(Icons.filter_list, color: kText),
            color: kCard,
            onSelected: (v) => setState(() => _filter = v),
            itemBuilder: (context) => [
              _menu('Gelecek', _Filter.upcoming, Icons.schedule),
              _menu('Geçmiş', _Filter.past, Icons.history),
              _menu('Beklemede', _Filter.pending, Icons.hourglass_top),
              _menu('Tümü', _Filter.all, Icons.all_inclusive),
            ],
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Veriler alınamadı: ${snap.error}',
                  style: const TextStyle(color: kMuted),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('Randevunuz yok.', style: TextStyle(color: kMuted)),
            );
          }

          final now = DateTime.now();

          // map + sort
          final items = docs
              .map((e) {
            final d = e.data();
            final startTs = d['startAt'];
            final endTs = d['endAt'];
            final start = startTs is Timestamp
                ? startTs.toDate()
                : DateTime.fromMillisecondsSinceEpoch(0);
            final end = endTs is Timestamp ? endTs.toDate() : start;
            return (id: e.id, data: d, start: start, end: end);
          })
              .toList()
            ..sort((a, b) => b.start.compareTo(a.start));

          // filtre
          final filtered = items.where((it) {
            final status = (it.data['status'] ?? '').toString();
            if (_filter == _Filter.pending) return status == 'pending';
            if (_filter == _Filter.upcoming) return it.end.isAfter(now);
            if (_filter == _Filter.past) return it.end.isBefore(now);
            return true;
          }).toList();

          if (filtered.isEmpty) {
            return const Center(
              child: Text('Seçilen filtrede kayıt yok.', style: TextStyle(color: kMuted)),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final it = filtered[i];
              final d = it.data;
              final start = it.start;
              final end = it.end;
              final status = (d['status'] ?? 'pending').toString();
              final note = (d['decisionNote'] ?? '').toString();

              final barberEmail = (d['barberEmail'] ?? '').toString();
              final barberName = (d['barberName'] ?? barberEmail).toString();

              // Yorum için görünürlük
              final canReview = end.isBefore(DateTime.now()) && status != 'rejected';

              return Container(
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kBorder),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Üst kısım
                    Row(
                      children: [
                        const Icon(Icons.event_available_outlined, color: kAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                barberName,
                                style: const TextStyle(color: kText, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_fmtDate(start)}  •  ${_fmtTime(start)} – ${_fmtTime(end)}',
                                style: const TextStyle(color: kMuted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        _StatusChip(status: status),
                      ],
                    ),

                    // admin notu (sadece reddedildiyse)
                    if (status == 'rejected' && note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Icon(Icons.info_outline, color: kMuted, size: 16),
                          SizedBox(width: 6),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 22),
                        child: Text(note, style: const TextStyle(color: kMuted, fontSize: 12)),
                      ),
                    ],

                    // Yorum yaz butonu
                    if (canReview && barberEmail.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: _posting
                              ? null
                              : () => _openReviewDialog(
                            barberEmail: barberEmail,
                            barberName: barberName,
                          ),
                          icon: const Icon(Icons.rate_review_outlined, color: kAccent),
                          label: const Text('Yorum Yaz', style: TextStyle(color: kText)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: kAccent),
                            foregroundColor: kText,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  PopupMenuItem<_Filter> _menu(String title, _Filter v, IconData icon) => PopupMenuItem(
    value: v,
    child: Row(
      children: [
        Icon(icon, color: kMuted),
        const SizedBox(width: 10),
        Text(title, style: const TextStyle(color: kText)),
      ],
    ),
  );

  String _fmtDate(DateTime d) => '${d.day}.${d.month}.${d.year}';
  String _fmtTime(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// --- Review Dialog & Kaydetme ---
  Future<void> _openReviewDialog({
    required String barberEmail,
    required String barberName,
  }) async {
    final user = _auth.currentUser!;
    int stars = 5;
    final controller = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          backgroundColor: kCard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text('$barberName için Yorum', style: const TextStyle(color: kText)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // yıldız seçimi
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final filled = i < stars;
                  return IconButton(
                    onPressed: () => setS(() => stars = i + 1),
                    icon: Icon(
                      filled ? Icons.star_rounded : Icons.star_border_rounded,
                      color: filled ? Colors.amber : kMuted,
                      size: 28,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                maxLines: 4,
                style: const TextStyle(color: kText),
                decoration: const InputDecoration(
                  hintText: 'Yorumunuzu yazın…',
                  hintStyle: TextStyle(color: kMuted),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: kBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: kAccent),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal', style: TextStyle(color: kMuted)),
            ),
            TextButton(
              onPressed: _posting
                  ? null
                  : () async {
                await _submitReview(
                  barberEmail: barberEmail,
                  barberName: barberName,
                  userEmail: user.email ?? '',
                  userName: user.displayName ?? (user.email?.split('@').first ?? 'Kullanıcı'),
                  text: controller.text.trim(),
                  stars: stars,
                );
                if (mounted) Navigator.pop(context);
              },
              child: const Text('Gönder', style: TextStyle(color: kAccent)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitReview({
    required String barberEmail,
    required String barberName,
    required String userEmail,
    required String userName,
    required String text,
    required int stars,
  }) async {
    if (stars < 1) stars = 1;
    if (stars > 5) stars = 5;

    setState(() => _posting = true);
    try {
      final now = DateTime.now();
      await _db.collection('barbers').doc(barberEmail).collection('reviews').add({
        'userEmail': userEmail,
        'userName': userName,
        'text': text,
        'stars': stars,
        'createdAt': FieldValue.serverTimestamp(),
        'when': '${now.day}.${now.month}.${now.year}',
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yorum gönderildi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Yorum gönderilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    final label = _statusLabel(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(.35)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 12)),
    );
  }

  static Color _statusColor(String s) {
    switch (s) {
      case 'approved':
        return Colors.greenAccent.shade200;
      case 'rejected':
        return Colors.redAccent.shade200;
      case 'done':
        return Colors.lightBlueAccent.shade200;
      case 'pending':
      default:
        return Colors.amberAccent.shade200;
    }
  }

  static String _statusLabel(String s) {
    switch (s) {
      case 'approved':
        return 'Onaylandı';
      case 'rejected':
        return 'Reddedildi';
      case 'done':
        return 'Tamamlandı';
      case 'pending':
      default:
        return 'Beklemede';
    }
  }
}
