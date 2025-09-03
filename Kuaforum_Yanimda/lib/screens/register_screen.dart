// lib/screens/register_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'customer_dashboard_screen.dart';
import 'admin_dashboard_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _surname = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _extraCode = TextEditingController();

  bool _loading = false;
  bool _obscure = true;
  String? _error;

  // Yeni doğum tarihi alanı için
  final _birthdayController = TextEditingController();
  DateTime? _selectedBirthday;

  // Berber kayıtları için gizli kod
  static const barberSecret = "BRKYVZKF35";

  @override
  void dispose() {
    _name.dispose();
    _surname.dispose();
    _email.dispose();
    _password.dispose();
    _extraCode.dispose();
    _birthdayController.dispose();
    super.dispose();
  }

  // Doğum tarihi seçme metodu
  Future<void> _selectBirthday(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedBirthday ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(primary: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _selectedBirthday) {
      setState(() {
        _selectedBirthday = picked;
        _birthdayController.text = "${picked.day}/${picked.month}/${picked.year}";
      });
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });

    final email = _email.text.trim().toLowerCase();
    final pass = _password.text.trim();
    final first = _name.text.trim();
    final last = _surname.text.trim();
    final displayName = [first, last].where((s) => s.isNotEmpty).join(' ');

    try {
      // 1) Auth
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: pass);

      final user = cred.user;
      if (user == null) {
        throw FirebaseAuthException(code: 'user-null', message: 'Kullanıcı oluşturulamadı.');
      }
      await user.updateDisplayName(displayName);

      // 2) Berber flag (gizli kod)
      final isBarber = _extraCode.text.trim() == barberSecret;

      // 3) Firestore users/{email} - Doğum tarihini de ekliyoruz
      final db = FirebaseFirestore.instance;
      final userData = {
        'email': email,
        'Name': first,
        'Surname': last,
        'displayName': displayName,
        'Barber': isBarber,
        'Loyalty': isBarber ? 0 : 100,
        'createdAt': FieldValue.serverTimestamp(),
      };

      // Doğum tarihi seçilmişse ekle
      if (_selectedBirthday != null) {
        userData['birthday'] = Timestamp.fromDate(_selectedBirthday!);
      }

      await db.collection('users').doc(email).set(userData, SetOptions(merge: true));

      // 4) Berber ise barbers/{email} + örnek servis
      if (isBarber) {
        final barberRef = db.collection('barbers').doc(email);
        await barberRef.set({
          'displayName': displayName.isEmpty ? email.split('@').first : displayName,
          'about': 'Henüz biyografi yok.',
          'rating': 5.0,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        final services = barberRef.collection('services');
        final hasServices = await services.limit(1).get();
        if (hasServices.docs.isEmpty) {
          await services.add({
            'title': 'Saç Kesimi',
            'subtitle': 'Klasik kesim ve şekillendirme',
            'minutes': 30,
            'price': 300,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      if (!mounted) return;

      // 5) Yönlendirme: berber → AdminDashboard, müşteri → CustomerDashboard
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => isBarber
              ? const AdminDashboardScreen()
              : const CustomerDashboardScreen(),
        ),
            (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _authMessage(e));
    } catch (e) {
      setState(() => _error = 'Beklenmeyen hata: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use': return 'Bu e-posta zaten kayıtlı.';
      case 'invalid-email': return 'Geçerli bir e-posta girin.';
      case 'weak-password': return 'Şifre en az 6 karakter olmalı.';
      case 'network-request-failed': return 'Ağ hatası. Bağlantınızı kontrol edin.';
      default: return e.message ?? 'Kimlik doğrulama başarısız.';
    }
  }

  InputDecoration _input(String label, {Widget? suffix}) => InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    filled: true,
    fillColor: const Color(0xFF161616),
    labelStyle: const TextStyle(color: Colors.white70),
    enabledBorder: const OutlineInputBorder(
      borderSide: BorderSide(color: Color(0xFF2A2A2A)),
    ),
    focusedBorder: const OutlineInputBorder(
      borderSide: BorderSide(color: Colors.white, width: 1.6),
    ),
    suffixIcon: suffix,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  const Text(
                    'Kayıt Ol',
                    style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),

                  TextFormField(
                    controller: _name,
                    style: const TextStyle(color: Colors.white),
                    decoration: _input('Ad'),
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.givenName],
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Ad gerekli' : null,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _surname,
                    style: const TextStyle(color: Colors.white),
                    decoration: _input('Soyad'),
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.familyName],
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Soyad gerekli' : null,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _email,
                    style: const TextStyle(color: Colors.white),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: _input('E-posta'),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'E-posta gerekli';
                      if (!t.contains('@') || !t.contains('.')) return 'Geçerli bir e-posta girin';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _password,
                    style: const TextStyle(color: Colors.white),
                    obscureText: _obscure,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: _input(
                      'Şifre',
                      suffix: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off, color: Colors.white70),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 6) ? 'En az 6 karakter' : null,
                  ),
                  const SizedBox(height: 12),

                  // Yeni Doğum Tarihi Alanı
                  TextFormField(
                    controller: _birthdayController,
                    style: const TextStyle(color: Colors.white),
                    decoration: _input(
                      'Doğum Tarihi (opsiyonel)',
                      suffix: IconButton(
                        onPressed: () => _selectBirthday(context),
                        icon: const Icon(Icons.calendar_today, color: Colors.white70),
                      ),
                    ),
                    readOnly: true,
                    onTap: () => _selectBirthday(context),
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _extraCode,
                    style: const TextStyle(color: Colors.white),
                    decoration: _input('Berber Kodu (opsiyonel)'),
                    textInputAction: TextInputAction.done,
                  ),

                  const SizedBox(height: 16),

                  if (_error != null) ...[
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                    const SizedBox(height: 8),
                  ],

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _register,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _loading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Kayıt Ol', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}