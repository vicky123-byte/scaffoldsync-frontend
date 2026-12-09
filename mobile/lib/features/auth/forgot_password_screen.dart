import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscure = true;
  bool _sendingOtp = false;
  bool _loading = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _otp.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Masukkan email akun Anda terlebih dahulu.');
      return;
    }
    setState(() {
      _sendingOtp = true;
      _error = null;
      _info = null;
    });

    final res = await ApiClient.instance.post('/otp/send', {
      'email': _email.text.trim().toLowerCase(),
      'type': 'reset_password',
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

  Future<void> _resetPassword() async {
    if (_email.text.trim().isEmpty ||
        _otp.text.trim().length != 6 ||
        _password.text.length < 6) {
      setState(() => _error = 'Lengkapi email, OTP 6 digit, dan kata sandi baru.');
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Konfirmasi kata sandi tidak cocok.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await ApiClient.instance.post('/reset-password', {
      'email': _email.text.trim().toLowerCase(),
      'otp_code': _otp.text.trim(),
      'password': _password.text,
      'password_confirmation': _confirm.text,
    });

    if (!mounted) return;
    setState(() => _loading = false);

    if (!res.ok) {
      setState(() => _error = res.message);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Kata sandi berhasil diperbarui. Silakan masuk.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa Kata Sandi')),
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
                    'Atur Ulang Kata Sandi',
                    style: TextStyle(
                      color: AppTheme.ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Minta kode OTP ke email Anda untuk membuat kata sandi baru.',
                    style: TextStyle(color: AppTheme.muted, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Alamat Email',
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
                      labelText: 'Kode OTP (6 Digit)',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Kata Sandi Baru (min. 6 karakter)',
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
                    controller: _confirm,
                    obscureText: _obscure,
                    decoration: const InputDecoration(
                      labelText: 'Ulangi Kata Sandi Baru',
                      prefixIcon: Icon(Icons.lock_reset),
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
                    onPressed: _loading ? null : _resetPassword,
                    child: Text(
                        _loading ? 'Menyimpan...' : 'Simpan Kata Sandi Baru'),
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