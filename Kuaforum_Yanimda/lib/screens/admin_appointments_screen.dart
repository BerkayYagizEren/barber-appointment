// lib/screens/admin_appointments_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// PROFİL EKRANINA GEÇİŞ İÇİN:
import 'customer_profile_admin_screen.dart';

/// ---- Global renk paleti ----
const Color kBg = Color(0xFF0D0D0D);
const Color kCard = Color(0xFF161616);
const Color kText = Colors.white;
const Color kMuted = Colors.white70;
const Color kBorder = Color(0xFF2A2A2A);
const Color kAccent = Color(0xFFE9D46B);

class AdminAppointmentsScreen extends StatefulWidget {
  const AdminAppointmentsScreen({
    super.key,
    required this.barberEmail,
    this.isOwner = false,
  });

  final String barberEmail;
  final bool isOwner;

  @override
  State<AdminAppointmentsScreen> createState() =>
      _AdminAppointmentsScreenState();
}

class _AdminAppointmentsScreenState extends State<AdminAppointmentsScreen> {
  final _db = FirebaseFirestore.instance;

  String _searchEmail = '';
  String _statusFilter = 'all';

  /// Yalnızca güncellenen satırı kilitlemek için
  final Set<String> _busyIds = {};

  /// Loyalty sorgularını tekrar tekrar yapmamak için memoization
  final Map<String, Future<int?>> _loyaltyFutures = {};

  final _dateFmt = DateFormat('d.MM.yyyy');
  final _timeFmt = DateFormat('HH:mm');

  // Ekranda Türkçe göstermek için (veride EN kalsın)
  String _trStatus(String s) {
    switch (s) {
      case 'approved':
        return 'Onaylı';
      case 'rejected':
        return 'Reddedilen';
      case 'pending':
        return 'Bekleyen';
      default:
        return s;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _db
        .collection('users')
        .doc(widget.barberEmail)
        .collection('appointments')
        .orderBy('startAt', descending: true)
        .snapshots();

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 16,
        title: const Text(
          'Randevular',
          style: TextStyle(
            color: kText,
            fontWeight: FontWeight.w800,
            fontSize: 22,
            letterSpacing: .2,
          ),
        ),
        iconTheme: const IconThemeData(color: kText),
      ),
      body: Column(
        children: [
          // Search
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Container(
              decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kBorder),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(.15),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.search, color: kMuted, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      style: const TextStyle(color: kText, fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: 'Müşteri e-posta ile ara…',
                        hintStyle: TextStyle(color: kMuted),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onChanged: (v) =>
                          setState(() => _searchEmail = v.trim().toLowerCase() ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Segment Filter
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                _Segment(
                  label: 'Tümü',
                  selected: _statusFilter == 'all',
                  onTap: () => setState(() => _statusFilter = 'all'),
                ),
                const SizedBox(width: 8),
                _Segment(
                  label: 'Bekleyen',
                  selected: _statusFilter == 'pending',
                  onTap: () => setState(() => _statusFilter = 'pending'),
                ),
                const SizedBox(width: 8),
                _Segment(
                  label: 'Onaylı',
                  selected: _statusFilter == 'approved',
                  onTap: () => setState(() => _statusFilter = 'approved'),
                ),
                const SizedBox(width: 8),
                _Segment(
                  label: 'Reddedilen',
                  selected: _statusFilter == 'rejected',
                  onTap: () => setState(() => _statusFilter = 'rejected'),
                ),
              ],
            ),
          ),

          // List
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(color: kAccent));
                }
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

                var docs = snap.data?.docs ?? [];

                // client-side filter: status + search
                docs = docs.where((e) {
                  final d = e.data();
                  final status = (d['status'] ?? 'pending').toString();
                  final customer =
                  (d['customerEmail'] ?? '').toString().toLowerCase();
                  final okStatus =
                      _statusFilter == 'all' || status == _statusFilter;
                  final okSearch =
                      _searchEmail.isEmpty || customer.contains(_searchEmail);
                  return okStatus && okSearch;
                }).toList();

                if (docs.isEmpty) {
                  return const Center(
                    child: Text('Kayıt bulunamadı',
                        style: TextStyle(color: kMuted)),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final doc = docs[i];
                    final d = doc.data();

                    final status = (d['status'] ?? 'pending').toString();

                    // start/end güvenli dönüşüm
                    final DateTime start = (d['startAt'] is Timestamp)
                        ? (d['startAt'] as Timestamp).toDate()
                        : DateTime.tryParse('${d['startAt']}') ??
                        DateTime.now();
                    final DateTime end = (d['endAt'] is Timestamp)
                        ? (d['endAt'] as Timestamp).toDate()
                        : DateTime.tryParse('${d['endAt']}') ?? start;

                    // totalMinutes yoksa services toplamından hesapla
                    int totalMin = 0;
                    if (d['totalMinutes'] is num) {
                      totalMin = (d['totalMinutes'] as num).toInt();
                    } else if (d['services'] is List) {
                      for (final e in (d['services'] as List)) {
                        final m = (e is Map && e['minutes'] is num)
                            ? (e['minutes'] as num).toInt()
                            : int.tryParse('${(e as Map?)?['minutes']}') ?? 0;
                        totalMin += m;
                      }
                    }

                    // services chip'leri
                    final List services = (d['services'] as List?) ?? [];
                    final serviceChips = services.map<Widget>((e) {
                      final map = (e is Map) ? e : <String, dynamic>{};
                      final title = (map['title'] ?? '').toString();
                      final minutes =
                      (map['minutes'] ?? map['durationMin'] ?? 0)
                          .toString();
                      return _ServiceChip(title: title, minutes: minutes);
                    }).toList();

                    final rowBusy = _busyIds.contains(doc.id);
                    final customerEmail = (d['customerEmail'] ?? '').toString();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: kCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: kBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(.2),
                            blurRadius: 18,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header line
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: kBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: kBorder),
                                ),
                                child: const Icon(
                                  Icons.event_available_rounded,
                                  size: 20,
                                  color: kAccent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        if (customerEmail.isEmpty) return;
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                CustomerProfileAdminScreen(
                                                  customerEmail: customerEmail,
                                                ),
                                          ),
                                        );
                                      },
                                      child: Text(
                                        customerEmail.isEmpty
                                            ? '—'
                                            : customerEmail,
                                        style: const TextStyle(
                                          color: kText,
                                          fontWeight: FontWeight.w700,
                                          decoration:
                                          TextDecoration.underline,
                                          decorationColor: kMuted,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_dateFmt.format(start)}  •  ${_timeFmt.format(start)} – ${_timeFmt.format(end)}',
                                      style: const TextStyle(
                                          color: kMuted, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              // Sağ: Status + Loyalty + Profil butonu
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _StatusChip(status: _trStatus(status)),
                                  const SizedBox(height: 6),
                                  _buildLoyaltyChip(customerEmail),
                                  const SizedBox(height: 8),
                                  if (customerEmail.isNotEmpty)
                                    IconButton(
                                      tooltip: 'Müşteri profili',
                                      icon: const Icon(Icons.person,
                                          color: kMuted, size: 20),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                CustomerProfileAdminScreen(
                                                  customerEmail: customerEmail,
                                                ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Services chips
                          if (serviceChips.isNotEmpty)
                            Wrap(
                              runSpacing: 8,
                              spacing: 8,
                              children: serviceChips,
                            ),

                          const SizedBox(height: 10),

                          // Footer: duration + actions (Wrap = taşma yok)
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: kBg,
                                  border: Border.all(color: kBorder),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.timer_outlined,
                                        color: kMuted, size: 16),
                                    const SizedBox(width: 6),
                                    Text('$totalMin dk',
                                        style: const TextStyle(
                                            color: kMuted)),
                                  ],
                                ),
                              ),

                              // Reject
                              _ActionButton(
                                label: 'Reddet',
                                icon: Icons.close,
                                foreground: Colors.redAccent,
                                enabled: status == 'pending' && !rowBusy,
                                onTap: () => _changeStatus(
                                  id: doc.id,
                                  data: d,
                                  newStatus: 'rejected',
                                ),
                              ),

                              // Approve
                              _ActionButton.filled(
                                label: 'Onayla',
                                icon: Icons.check,
                                enabled: status == 'pending' && !rowBusy,
                                onTap: () => _changeStatus(
                                  id: doc.id,
                                  data: d,
                                  newStatus: 'approved',
                                ),
                              ),
                            ],
                          ),
                        ],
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

  /// Loyalty chip'ini oluşturan helper (Future cache'li)
  Widget _buildLoyaltyChip(String email) {
    if (email.isEmpty) {
      return const SizedBox.shrink();
    }
    final fut = _loyaltyFutures[email] ??=
        _db.collection('users').doc(email).get().then((doc) {
          final data = doc.data();
          final l = data?['Loyalty'];
          if (l is int) return l.clamp(0, 100);
          if (l is num) return l.toInt().clamp(0, 100);
          return null;
        });

    return FutureBuilder<int?>(
      future: fut,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white10,
              border: Border.all(color: Colors.white24),
              borderRadius: BorderRadius.circular(100),
            ),
            child: const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final val = snap.data;
        if (val == null) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3CD), // amber açık tonu
            border: Border.all(color: const Color(0xFFFFE08A)),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.workspace_premium,
                  size: 14, color: Colors.black87),
              const SizedBox(width: 6),
              Text('Sadakat $val',
                  style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        );
      },
    );
  }

  Future<void> _changeStatus({
    required String id,
    required Map<String, dynamic> data,
    required String newStatus, // 'approved' | 'rejected'
  }) async {
    final customerEmail = (data['customerEmail'] ?? '').toString();
    final note = await _askNote(newStatus);
    if (note == null) return;

    setState(() => _busyIds.add(id));
    try {
      final patch = <String, dynamic>{
        'status': newStatus,
        'decidedAt': FieldValue.serverTimestamp(),
        'decidedBy': widget.barberEmail,
        if (note.isNotEmpty) 'decisionNote': note,
      };

      // 1) Global
      await _db
          .collection('appointments')
          .doc(id)
          .set(patch, SetOptions(merge: true));

      // 2) Barber side
      await _db
          .collection('users')
          .doc(widget.barberEmail)
          .collection('appointments')
          .doc(id)
          .set(patch, SetOptions(merge: true));

      // 3) Customer side
      if (customerEmail.isNotEmpty) {
        await _db
            .collection('users')
            .doc(customerEmail)
            .collection('appointments')
            .doc(id)
            .set(patch, SetOptions(merge: true));
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(newStatus == 'approved'
            ? 'Randevu onaylandı'
            : 'Randevu reddedildi'),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Güncelleme başarısız: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busyIds.remove(id));
      }
    }
  }

  Future<String?> _askNote(String status) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kCard,
        title: Text(
          status == 'approved' ? 'Randevuyu onayla?' : 'Randevuyu reddet?',
          style: const TextStyle(color: kText),
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          style: const TextStyle(color: kText),
          decoration: const InputDecoration(
            hintText: 'Opsiyonel not…',
            hintStyle: TextStyle(color: kMuted),
            enabledBorder:
            UnderlineInputBorder(borderSide: BorderSide(color: kBorder)),
            focusedBorder:
            UnderlineInputBorder(borderSide: BorderSide(color: kAccent)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('İptal', style: TextStyle(color: kMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Tamam', style: TextStyle(color: kAccent)),
          ),
        ],
      ),
    );
  }
}

/// --- UI bits ---

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 38,
        decoration: BoxDecoration(
          color: selected ? Colors.white : kCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? Colors.white10 : kBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.black : kText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status; // TR gösterim

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(.16),
        border: Border.all(color: color.withOpacity(.45)),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        status,
        style: TextStyle(
            color: color, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  static Color _statusColor(String s) {
    switch (s) {
      case 'Onaylı':
        return Colors.greenAccent.shade200;
      case 'Reddedilen':
        return Colors.redAccent.shade200;
      case 'Bekleyen':
      default:
        return Colors.amberAccent.shade200;
    }
  }
}

class _ServiceChip extends StatelessWidget {
  const _ServiceChip({required this.title, required this.minutes});

  final String title;
  final String minutes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: kBg,
        border: Border.all(color: kBorder),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cut, size: 14, color: kMuted),
          const SizedBox(width: 6),
          Text(title, style: const TextStyle(color: kText)),
          const SizedBox(width: 8),
          Text('• $minutes dk',
              style: const TextStyle(color: kMuted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.enabled,
    required this.onTap,
  }) : filled = false;

  const _ActionButton.filled({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onTap,
  })  : foreground = Colors.black,
        filled = true;

  final String label;
  final IconData icon;
  final Color foreground;
  final bool enabled;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: filled ? Colors.black : foreground),
        const SizedBox(width: 6),
        Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: filled ? Colors.black : foreground,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );

    if (filled) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40, minWidth: 110),
        child: ElevatedButton(
          onPressed: enabled ? onTap : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            disabledBackgroundColor: Colors.white10,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: child,
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40, minWidth: 110),
      child: OutlinedButton(
        onPressed: enabled ? onTap : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(color: enabled ? foreground : Colors.white24),
          disabledForegroundColor: Colors.white24,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: child,
      ),
    );
  }
}
