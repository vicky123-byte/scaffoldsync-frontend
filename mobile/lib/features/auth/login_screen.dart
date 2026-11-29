import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../shell/role_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _captchaAnswer = TextEditingController();

  String _captchaToken = '';
  String _captchaQuestion = 'Memuat soal...';
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCaptcha();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _captchaAnswer.dispose();
    super.dispose();
  }

  Future<void> _loadCaptcha() async {
    _captchaAnswer.clear();
    final res = await ApiClient.instance.get('/captcha');
    if (!mounted) return;
    if (res.ok && res.data is Map) {
      setState(() {
        _captchaToken = res.data['captcha_token']?.toString() ?? '';
        _captchaQuestion =
            res.data['captcha_question']?.toString() ?? 'Gagal memuat';
      });
    } else {
      setState(() {
        _captchaQuestion = 'Server offline';
      });
    }
  }

  Future<Position?> _getPosition() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _login() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Email dan kata sandi wajib diisi.');
      return;
    }
    if (_captchaAnswer.text.trim().isEmpty) {
      setState(() => _error = 'Jawaban CAPTCHA wajib diisi.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final pos = await _getPosition();
    final deviceLabel = kIsWeb
        ? 'Flutter Web'
        : 'Flutter ${defaultTargetPlatform.name}';

    final res = await ApiClient.instance.post('/login', {
      'email': _email.text.trim().toLowerCase(),
      'password': _password.text,
      'captcha_token': _captchaToken,
      'captcha_answer': _captchaAnswer.text.trim(),
      'portal': 'mobile',
      if (pos != null) 'latitude': pos.latitude,
      if (pos != null) 'longitude': pos.longitude,
      'device_info': deviceLabel,
    });

    if (!mounted) return;
    setState(() => _loading = false);

    if (!res.ok) {
      setState(() => _error = res.message);
      _loadCaptcha();
      return;
    }

    final user = Map<String, dynamic>.from(res.data['user'] ?? {});
    final serverRole = user['role']?.toString() ?? 'pelanggan';

    ApiClient.instance.token = res.data['access_token']?.toString();
    ApiClient.instance.currentUser = user;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => RoleShell(
          role: serverRole,
          email: user['email']?.toString() ?? _email.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE5EAF1)),
                      ),
                      child: Image.asset(
                        'assets/logo-scaffoldsync.png',
                        width: 240,
                        height: 70,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'SELAMAT DATANG',
                    style: TextStyle(
                      color: AppTheme.muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Masuk ke ScaffoldSync',
                    style: TextStyle(
                      color: AppTheme.ink,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Masukkan alamat email dan kata sandi akun Anda untuk melanjutkan.',
                    style: TextStyle(color: AppTheme.muted, height: 1.4),
                  ),
                  const SizedBox(height: 22),
                  const Text('Alamat email',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.mail_outline),
                      hintText: 'nama@email.com',
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Kata sandi',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.lock_outline),
                      hintText: 'Masukkan kata sandi',
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Verifikasi Keamanan (CAPTCHA)',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 13),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          _captchaQuestion,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _captchaAnswer,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(hintText: 'Hasil'),
                        ),
                      ),
                      IconButton(
                        onPressed: _loadCaptcha,
                        icon: const Icon(Icons.refresh),
                        tooltip: 'Muat ulang CAPTCHA',
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!,
                        style:
                            const TextStyle(color: Colors.red, fontSize: 12)),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _loading ? null : _login,
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(_loading ? 'Memeriksa...' : 'Masuk'),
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
