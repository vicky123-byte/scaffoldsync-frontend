import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../shell/role_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nama = TextEditingController();
  final _email = TextEditingController();
  final _telepon = TextEditingController();
  final _perusahaan = TextEditingController();
  final _alamat = TextEditingController();
  final _password = TextEditingController();
  final _otp = TextEditingController();

  bool _obscure = true;
  bool _sendingOtp = false;
  bool _loading = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _nama.dispose();
    _email.dispose();
    _telepon.dispose();
    _perusahaan.dispose();
    _alamat.dispose();
    _password.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Masukkan alamat email terlebih dahulu.');
      return;
    }
    setState(() {
      _sendingOtp = true;
      _error = null;
      _info = null;
    });

    final res = await ApiClient.instance.post('/otp/send', {
      'email': _email.text.trim().toLowerCase(),
      'type': 'register',
      'portal': 'mobile',
    });

    if (!mounted) return;
    setState(() {
      _sendingOtp = false;
      if (res.ok) {
        _info = res.message;
      } else {
        _error = res.message;
      }
    });
  }

  Future<void> _register() async {
    if (_nama.text.trim().isEmpty ||
        _email.text.trim().isEmpty ||
        _password.text.isEmpty ||
        _otp.text.trim().length != 6) {
      setState(() =>
          _error = 'Nama, email, kata sandi, dan kode OTP 6 digit wajib diisi.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await ApiClient.instance.post('/register', {
      'nama': _nama.text.trim(),
      'email': _email.text.trim().toLowerCase(),
      'password': _password.text,
      'otp_code': _otp.text.trim(),
      'no_telepon': _telepon.text.trim(),
      'perusahaan': _perusahaan.text.trim(),
      'alamat': _alamat.text.trim(),
    });

    if (!mounted) return;
    setState(() => _loading = false);

    if (!res.ok) {
      setState(() => _error = res.message);
      return;
    }

    final user = Map<String, dynamic>.from(res.data['user'] ?? {});
    ApiClient.instance.token = res.data['access_token']?.toString();
    ApiClient.instance.currentUser = user;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => RoleShell(
          role: user['role']?.toString() ?? 'pelanggan',
          email: user['email']?.toString() ?? _email.text.trim(),
        ),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buat Akun Pelanggan')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Daftar Akun Baru',
                    style: TextStyle(
                      color: AppTheme.ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Lengkapi data diri dan verifikasi kode OTP dari email Anda.',
                    style: TextStyle(color: AppTheme.muted, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _nama,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap *',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Alamat Email *',
                            prefixIcon: Icon(Icons.mail_outline),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _sendingOtp ? null : _sendOtp,
                        child: Text(_sendingOtp ? '...' : 'Kirim OTP'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _otp,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: 'Kode OTP (6 Digit) *',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Kata Sandi (min. 6 karakter) *',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _telepon,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. Telepon / WhatsApp',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _perusahaan,
                    decoration: const InputDecoration(
                      labelText: 'Nama Perusahaan / Proyek',
                      prefixIcon: Icon(Icons.business_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _alamat,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Alamat',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                  ),
                  if (_info != null) ...[
                    const SizedBox(height: 10),
                    Text(_info!,
                        style: const TextStyle(
                            color: Colors.green, fontSize: 12)),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!,
                        style:
                            const TextStyle(color: Colors.red, fontSize: 12)),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _loading ? null : _register,
                    child: Text(_loading ? 'Mendaftarkan...' : 'Daftar Sekarang'),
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