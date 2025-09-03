// lib/screens/book_appointment_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BookAppointmentScreen extends StatefulWidget {
  const BookAppointmentScreen({super.key});

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  // ---- Inline palet ----
  static const kBg = Color(0xFF0D0D0D);
  static const kCard = Color(0xFF161616);
  static const kBorder = Color(0xFF2A2A2A);
  static const kText = Colors.white;
  static const kMuted = Colors.white70;
  static const kAccent = Color(0xFFE9D46B);

  // state
  String? _selectedBarberEmail;
  String? _selectedBarberName;
  final Map<String, bool> _pickedServices = {};
  int _totalMinutes = 0;

  DateTime? _pickedDate;
  TimeOfDay? _pickedTime;
  bool _saving = false;

  // arama için controller
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose(); // ✅ hafıza sızıntısı olmasın
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white), // ✅ geri ok beyaz
        title: const Text('Randevu Al', style: TextStyle(color: kText)),
      ),
      body: Column(
        children: [
          // --- arama barı ---
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: kText),
              decoration: InputDecoration(
                hintText: "Berber ara (isim ile)...",
                hintStyle: const TextStyle(color: kMuted),
                prefixIcon: const Icon(Icons.search, color: kMuted),
                filled: true,
                fillColor: kCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: kBorder),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _db.collection('users').where('Barber', isEqualTo: true).snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('Kayıtlı berber bulunamadı.', style: TextStyle(color: kMuted)),
                  );
                }

                final query = _searchCtrl.text.trim().toLowerCase();
                final filtered = docs.where((d) {
                  final data = d.data();
                  final name =
                  '${(data['Name'] ?? data['firstName'] ?? '')} ${(data['Surname'] ?? data['lastName'] ?? '')}'
                      .trim()
                      .toLowerCase();
                  return query.isEmpty || name.contains(query);
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text("Aramanıza uygun berber yok.", style: TextStyle(color: kMuted)),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final d = filtered[i].data();
                    final email = filtered[i].id;
                    final name =
                    '${(d['Name'] ?? d['firstName'] ?? '')} ${(d['Surname'] ?? d['lastName'] ?? '')}'.trim();
                    final rating =
                    (d['Rating'] is num) ? (d['Rating'] as num).toDouble() : 5.0;

                    return InkWell(
                      onTap: () => _openServicesPicker(
                        email: email,
                        barberName: name.isEmpty ? email : name,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: kCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: kBorder),
                          boxShadow: [
                            BoxShadow(
                                color: kAccent.withOpacity(.08),
                                blurRadius: 18,
                                spreadRadius: 1)
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            CircleAvatar(
                                radius: 22,
                                backgroundColor: kBg,
                                child: const Icon(Icons.content_cut, color: kAccent)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name.isEmpty ? email : name,
                                        style: const TextStyle(
                                            color: kText, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(email,
                                        style: const TextStyle(
                                            color: kMuted, fontSize: 12)),
                                  ]),
                            ),
                            const Icon(Icons.star_rate_rounded,
                                color: Colors.amber, size: 20),
                            Text(rating.toStringAsFixed(1),
                                style: const TextStyle(
                                    color: kText, fontWeight: FontWeight.w600)),
                          ],
                        ),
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

  // ---- Servis seçici (bottom sheet) ----
  Future<void> _openServicesPicker({
    required String email,
    required String barberName,
  }) async {
    setState(() {
      _selectedBarberEmail = email;
      _selectedBarberName = barberName;
      _pickedServices.clear();
      _totalMinutes = 0;
      _pickedDate = null;
      _pickedTime = null;
    });

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setBS) {
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: 12 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 45,
                  height: 5,
                  decoration: BoxDecoration(
                    color: kBorder,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Servis Seç • $_selectedBarberName',
                  style: const TextStyle(
                      color: kText, fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _db
                        .collection('barbers')
                        .doc(_selectedBarberEmail)
                        .collection('services')
                        .snapshots(),
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final services = snap.data?.docs ?? [];
                      if (services.isEmpty) {
                        return const Center(
                          child: Text('Servis bulunamadı.',
                              style: TextStyle(color: kMuted)),
                        );
                      }
                      return ListView.separated(
                        shrinkWrap: true,
                        itemCount: services.length,
                        separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final s = services[i];
                          final data = s.data();
                          final title = (data['title'] ?? '').toString();
                          final subtitle =
                          (data['subtitle'] ?? '').toString();
                          final minutes = (data['minutes'] is num)
                              ? (data['minutes'] as num).toInt()
                              : 30;
                          final price = (data['price'] ?? 0).toString();

                          final selected = _pickedServices[s.id] == true;
                          return InkWell(
                            onTap: () {
                              setBS(() {
                                _pickedServices[s.id] = !selected;
                                _totalMinutes = _calcTotalMinutes(services);
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: selected ? kBg : kCard,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: selected ? kAccent : kBorder),
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                    color:
                                    selected ? kAccent : kMuted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: const TextStyle(
                                            color: kText,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Text(
                                          '$subtitle • ${minutes}dk • ₺$price',
                                          style: const TextStyle(
                                              color: kMuted, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: kBg,
                          border: Border.all(color: kBorder),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Toplam Süre: ${_formatMinutes(_totalMinutes)}',
                          style: const TextStyle(
                              color: kText, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: (_totalMinutes <= 0 || _saving)
                            ? null
                            : () {
                          Navigator.pop(ctx);
                          _pickDateTimeAndSave();
                        },
                        icon: const Icon(Icons.arrow_forward,
                            color: Colors.black),
                        label: const Text(
                          'İleri',
                          style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          minimumSize:
                          const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side:
                            const BorderSide(color: Colors.black12),
                          ),
                        ),
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        });
      },
    );
  }

  int _calcTotalMinutes(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> services) {
    int total = 0;
    for (final s in services) {
      if (_pickedServices[s.id] == true) {
        final m = (s.data()['minutes'] is num)
            ? (s.data()['minutes'] as num).toInt()
            : 30;
        total += m;
      }
    }
    return total;
  }

  String _formatMinutes(int m) {
    final h = m ~/ 60;
    final min = m % 60;
    if (h == 0) return '${min}dk';
    if (min == 0) return '${h}sa';
    return '${h}sa ${min}dk';
  }

  // ---- Tarih/Saat seç ve kaydet ----
  Future<void> _pickDateTimeAndSave() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(primary: kAccent),
        ),
        child: child!,
      ),
    );
    if (date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          timePickerTheme: const TimePickerThemeData(
            backgroundColor: kCard,
            dialBackgroundColor: kBg,
            dialHandColor: kAccent,
            dialTextColor: Colors.white,
            hourMinuteTextColor: Colors.white,
            entryModeIconColor: kAccent,
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: kAccent),
          ),
        ),
        child: child!,
      ),
    );
    if (time == null) return;

    setState(() {
      _pickedDate = date;
      _pickedTime = time;
    });

    await _tryCreateAppointment();
  }

  // Çakışma kontrolü + yazma
// Çakışma kontrolü + yazma
  Future<void> _tryCreateAppointment() async {
    if (_selectedBarberEmail == null ||
        _totalMinutes <= 0 ||
        _pickedDate == null ||
        _pickedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen berber, servis ve saat seçin.'),
        ),
      );
      return;
    }

    final start = DateTime(
      _pickedDate!.year,
      _pickedDate!.month,
      _pickedDate!.day,
      _pickedTime!.hour,
      _pickedTime!.minute,
    );
    final end = start.add(Duration(minutes: _totalMinutes));

    final dayStart =
    DateTime(_pickedDate!.year, _pickedDate!.month, _pickedDate!.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    try {
      // ✅ Sadece barberEmail filtresi, index gerekmez
      final q = await _db
          .collection('appointments')
          .where('barberEmail', isEqualTo: _selectedBarberEmail)
          .get();

      // ✅ Tarih aralığını Flutter içinde filtreliyoruz
      final docs = q.docs.where((doc) {
        final data = doc.data();
        final ts = data['startAt'] as Timestamp?;
        if (ts == null) return false;
        final startAt = ts.toDate();
        return startAt.isAfter(dayStart) && startAt.isBefore(dayEnd);
      }).toList();

      bool overlaps(Timestamp s, Timestamp e) {
        final sdt = s.toDate();
        final edt = e.toDate();
        return start.isBefore(edt) && end.isAfter(sdt);
      }

      for (final doc in docs) {
        final d = doc.data();
        final status = (d['status'] ?? 'pending').toString();
        if (status == 'canceled' || status == 'rejected') continue;
        if (overlaps(d['startAt'] as Timestamp, d['endAt'] as Timestamp)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Seçilen saat aralığı bu berber için dolu.')),
          );
          return;
        }
      }

      await _createInBothSides(start: start, end: end);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Hata: $e')));
    }
  }


  Future<void> _createInBothSides({
    required DateTime start,
    required DateTime end,
  }) async {
    if (_saving) return; // ✅ çift tıklamayı önle
    final customer = _auth.currentUser!;
    final customerEmail = customer.email!;
    setState(() => _saving = true);

    try {
      final pickedIds =
      _pickedServices.entries.where((e) => e.value).map((e) => e.key).toList();
      final List<Map<String, dynamic>> svcList = [];
      for (final id in pickedIds) {
        final ds = await _db
            .collection('barbers')
            .doc(_selectedBarberEmail)
            .collection('services')
            .doc(id)
            .get();
        if (ds.exists) {
          final d = ds.data()!;
          svcList.add({
            'id': ds.id,
            'title': d['title'],
            'subtitle': d['subtitle'],
            'minutes': (d['minutes'] is num)
                ? (d['minutes'] as num).toInt()
                : 30,
            'price': d['price'],
          });
        }
      }

      final payload = {
        'barberEmail': _selectedBarberEmail,
        'barberName': _selectedBarberName ?? _selectedBarberEmail,
        'customerEmail': customerEmail,
        'customerName':
        customer.displayName ?? customerEmail.split('@').first,
        'services': svcList,
        'totalMinutes': _totalMinutes,
        'startAt': Timestamp.fromDate(start),
        'endAt': Timestamp.fromDate(end),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      };

      final ref = await _db.collection('appointments').add(payload);
      final id = ref.id;

      await _db
          .collection('users')
          .doc(_selectedBarberEmail)
          .collection('appointments')
          .doc(id)
          .set(payload);
      await _db
          .collection('users')
          .doc(customerEmail)
          .collection('appointments')
          .doc(id)
          .set(payload);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Randevu talebiniz oluşturuldu.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Hata: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
