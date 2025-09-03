// lib/screens/barber_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BarberProfileScreen extends StatefulWidget {
  const BarberProfileScreen({
    super.key,
    required this.barberEmail,
    this.isOwner = false,
  });

  final String barberEmail;
  final bool isOwner;

  @override
  State<BarberProfileScreen> createState() => _BarberProfileScreenState();
}

class _BarberProfileScreenState extends State<BarberProfileScreen>
    with SingleTickerProviderStateMixin {
  late final FirebaseFirestore _db;
  late final DocumentReference<Map<String, dynamic>> _profileDoc;
  late final CollectionReference<Map<String, dynamic>> _servicesCol;
  late final CollectionReference<Map<String, dynamic>> _reviewsCol;

  late final TabController _tab;
  final _formKey = GlobalKey<FormState>();

  final _bg = const Color(0xFF0D0D0D);
  final _card = const Color(0xFF161616);
  final _text = Colors.white;
  final _muted = Colors.white70;
  final _border = const Color(0xFF2A2A2A);
  final _accent = const Color(0xFFE9D46B);

  @override
  void initState() {
    super.initState();
    _db = FirebaseFirestore.instance;
    _profileDoc = _db.collection('barbers').doc(widget.barberEmail);
    _servicesCol = _profileDoc.collection('services');
    _reviewsCol = _profileDoc.collection('reviews');

    _tab = TabController(length: 3, vsync: this)..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showReviewFab = !widget.isOwner && _tab.index == 1; // YORUMLAR
    final showServiceFab = widget.isOwner && _tab.index == 2;  // HİZMETLER

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        titleSpacing: 0,
        iconTheme: const IconThemeData(
          color: Colors.white, // geri ok beyaz
        ),
        // ---- BAŞLIK: profil + reviews ortalaması ----
        title: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _profileDoc.snapshots(),
          builder: (context, profSnap) {
            final profile = profSnap.data?.data() ?? {};
            final name = (profile['displayName'] ?? 'Berber').toString();

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              // son 200 yorumu dinle, ortalama al
              stream: _reviewsCol.orderBy('createdAt', descending: true).limit(200).snapshots(),
              builder: (context, revSnap) {
                double? avg;
                if (revSnap.hasData) {
                  final docs = revSnap.data!.docs;
                  if (docs.isNotEmpty) {
                    int total = 0, count = 0;
                    for (final d in docs) {
                      final v = d.data()['stars'];
                      if (v is num) {
                        total += v.toInt();
                        count++;
                      }
                    }
                    if (count > 0) {
                      avg = total / count;
                    }
                  }
                }

                return Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: _card,
                      radius: 20,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'B',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _text,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.star, color: _accent, size: 16),
                              const SizedBox(width: 4),
                              Text(
                                avg == null ? '—' : avg!.toStringAsFixed(1),
                                style: TextStyle(color: _muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
        bottom: TabBar(
          controller: _tab,
          labelColor: _accent,
          unselectedLabelColor: _muted,
          indicatorColor: _accent,
          tabs: const [
            Tab(text: 'HAKKINDA'),
            Tab(text: 'YORUMLAR'),
            Tab(text: 'HİZMETLER'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _buildInfoTab(),
          _buildReviewsTab(),
          _buildServicesTab(),
        ],
      ),
      floatingActionButton: showServiceFab
          ? FloatingActionButton(
        backgroundColor: _accent,
        onPressed: () => _openServiceDialog(),
        child: const Icon(Icons.add, color: Colors.black),
      )
          : showReviewFab
          ? FloatingActionButton(
        backgroundColor: _accent,
        onPressed: _openAddReviewDialog,
        child: const Icon(Icons.rate_review, color: Colors.black),
      )
          : null,
    );
  }

  // ---------- HAKKINDA ----------
  Widget _buildInfoTab() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profileDoc.snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snap.data?.data() ?? {};
        final about = (data['about'] ?? 'Henüz biyografi eklenmemiş.').toString();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionTitle('HAKKINDA'),
            const SizedBox(height: 8),
            _cardWrap(
              child: Text(
                about,
                style: TextStyle(color: _text, height: 1.5, fontSize: 15),
              ),
            ),
            if (widget.isOwner) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent),
                  ),
                  onPressed: () => _editAbout(about),
                  icon: const Icon(Icons.edit),
                  label: const Text('HAKKINDA DÜZENLE'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  // ---------- YORUMLAR ----------
  Widget _buildReviewsTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _reviewsCol.orderBy('createdAt', descending: true).limit(100).snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snap.data?.docs ?? [];
        if (items.isEmpty) {
          return Center(
            child: Text('Henüz yorum yok', style: TextStyle(color: _muted)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            final r = items[i].data();
            final name = (() {
              final candidate = (r['userName'] ?? '').toString().trim();
              if (candidate.isNotEmpty) return candidate;
              return (r['userEmail'] ?? 'Kullanıcı').toString();
            })();
            final text = (r['text'] ?? '').toString();
            final stars = (r['stars'] is num) ? (r['stars'] as num).toInt() : 5;
            final when = (r['when'] ?? '').toString();

            return _cardWrap(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: _accent,
                    foregroundColor: Colors.black,
                    child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'K'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: TextStyle(
                                  color: _text,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(
                                5,
                                    (idx) => Icon(
                                  Icons.star,
                                  size: 16,
                                  color: idx < stars ? _accent : Colors.white12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(when, style: TextStyle(color: _muted, fontSize: 12)),
                        const SizedBox(height: 8),
                        Text(text, style: TextStyle(color: _text, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ---------- HİZMETLER ----------
  Widget _buildServicesTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _servicesCol.orderBy('title').snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final services = snap.data?.docs ?? [];

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (services.isEmpty)
              Center(child: Text('Henüz hizmet eklenmemiş', style: TextStyle(color: _muted))),
            ...services.map((d) {
              final data = d.data();
              final title = (data['title'] ?? '').toString();
              final subtitle = (data['subtitle'] ?? '').toString();
              final minutes = (data['minutes'] is num) ? (data['minutes'] as num).toInt() : 0;
              final price = (data['price'] ?? 0).toString();

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _cardWrap(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                color: _text,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Text(
                            '\$$price',
                            style: TextStyle(
                              color: _accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          if (widget.isOwner)
                            PopupMenuButton<String>(
                              color: _card,
                              icon: const Icon(Icons.more_vert, color: Colors.white),
                              onSelected: (v) {
                                if (v == 'edit') _openServiceDialog(doc: d);
                                if (v == 'delete') _deleteService(d.id);
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Düzenle', style: TextStyle(color: _text)),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Sil', style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (subtitle.isNotEmpty)
                        Text(subtitle, style: TextStyle(color: _muted, height: 1.4)),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          border: Border.all(color: _border),
                          borderRadius: BorderRadius.circular(8),
                          color: _bg,
                        ),
                        child: Text('$minutes dakika', style: TextStyle(color: _text)),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  // ---------- Dialoglar & Aksiyonlar ----------

  Future<void> _editAbout(String currentAbout) async {
    final c = TextEditingController(text: currentAbout);
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Hakkında Düzenle'),
        content: TextField(
          controller: c,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Biyografinizi yazın...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            child: const Text('Kaydet'),
            onPressed: () async {
              try {
                await _profileDoc.set({
                  'about': c.text.trim(),
                  'updatedAt': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true));
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Kaydedildi')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Hata: $e')),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openServiceDialog({
    QueryDocumentSnapshot<Map<String, dynamic>>? doc,
  }) async {
    final isEdit = doc != null;
    final data = doc?.data();
    final titleC = TextEditingController(text: (data?['title'] ?? '').toString());
    final subtitleC = TextEditingController(text: (data?['subtitle'] ?? '').toString());
    final minutesC = TextEditingController(text: (data?['minutes']?.toString() ?? ''));
    final priceC = TextEditingController(text: (data?['price']?.toString() ?? ''));

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(isEdit ? 'Hizmeti Düzenle' : 'Hizmet Ekle',
            style: TextStyle(color: _text)),
        content: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(title: 'Başlık', controller: titleC, validator: _req),
                const SizedBox(height: 10),
                _field(title: 'Açıklama', controller: subtitleC, maxLines: 2),
                const SizedBox(height: 10),
                _field(
                  title: 'Süre (dakika)',
                  controller: minutesC,
                  keyboard: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Zorunlu alan';
                    final n = int.tryParse(v);
                    if (n == null || n <= 0) return 'Geçerli sayı girin';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                _field(
                  title: 'Ücret',
                  controller: priceC,
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Zorunlu alan';
                    final p = double.tryParse(v.replaceAll(',', '.'));
                    if (p == null || p < 0) return 'Geçerli ücret girin';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () async {
              if (!_formKey.currentState!.validate()) return;
              final payload = {
                'title': titleC.text.trim(),
                'subtitle': subtitleC.text.trim(),
                'minutes': int.parse(minutesC.text.trim()),
                'price': double.parse(priceC.text.trim().replaceAll(',', '.')),
                'updatedAt': FieldValue.serverTimestamp(),
              };
              if (isEdit) {
                await _servicesCol.doc(doc!.id).update(payload);
              } else {
                await _servicesCol.add({...payload, 'createdAt': FieldValue.serverTimestamp()});
              }
              if (mounted) Navigator.pop(context);
            },
            child: Text(isEdit ? 'Kaydet' : 'Ekle'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteService(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Hizmet silinsin mi?'),
        content: const Text('Bu işlem geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _servicesCol.doc(id).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hizmet silindi')),
        );
      }
    }
  }

  Future<void> _openAddReviewDialog() async {
    final stars = ValueNotifier<int>(5);
    final textC = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Yorum yap', style: TextStyle(color: _text)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<int>(
              valueListenable: stars,
              builder: (_, v, __) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                      (i) => IconButton(
                    onPressed: () => stars.value = i + 1,
                    icon: Icon(Icons.star, color: i < v ? _accent : Colors.white24),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: textC,
              maxLines: 4,
              style: TextStyle(color: _text),
              decoration: const InputDecoration(
                hintText: 'Yorumunuz…',
                hintStyle: TextStyle(color: Colors.white70),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () async {
              await _addReview(stars.value, textC.text.trim());
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Gönder'),
          ),
        ],
      ),
    );
  }

  Future<void> _addReview(int stars, String text) async {
    final user = FirebaseAuth.instance.currentUser!;
    final now = DateTime.now();
    final when = '${now.day}.${now.month}.${now.year}';

    String userName = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : '';

    if (userName.isEmpty) {
      try {
        final u = await _db.collection('users').doc(user.email!).get();
        final m = u.data() ?? {};
        final dn = (m['displayName'] ?? '').toString().trim();
        final name = (m['Name'] ?? m['firstName'] ?? '').toString().trim();
        final sur = (m['Surname'] ?? m['lastName'] ?? '').toString().trim();
        userName = dn.isNotEmpty ? dn : [name, sur].where((s) => s.isNotEmpty).join(' ').trim();
      } catch (_) {}
    }
    if (userName.isEmpty) userName = user.email ?? 'Kullanıcı';

    await _reviewsCol.add({
      'userEmail': user.email,
      'userName': userName,
      'stars': stars,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'when': when,
    });
  }

  // ---------- helpers ----------
  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Zorunlu alan' : null;

  Widget _field({
    required String title,
    required TextEditingController controller,
    String? Function(String?)? validator,
    TextInputType? keyboard,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboard,
      maxLines: maxLines,
      style: TextStyle(color: _text),
      decoration: InputDecoration(
        labelText: title,
        labelStyle: TextStyle(color: _muted),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: _border)),
        focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: _accent)),
      ),
    );
  }

  Widget _sectionTitle(String t) => Text(
    t,
    style: TextStyle(color: _muted, fontWeight: FontWeight.bold, letterSpacing: 1.2),
  );

  Widget _cardWrap({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _border),
    ),
    child: child,
  );
}
