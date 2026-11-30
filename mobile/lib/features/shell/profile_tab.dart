import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../auth/login_screen.dart';
import 'shell_widgets.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({
    super.key,
    required this.roleName,
    required this.email,
    required this.onRefresh,
  });

  final String roleName;
  final String email;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      title: 'Profil Saya',
      subtitle: 'Informasi akun yang sedang aktif.',
      onRefresh: onRefresh,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 33,
                  backgroundColor: const Color(0xFFE7F0F8),
                  child: Text(
                    roleName.substring(0, 1),
                    style: const TextStyle(
                      fontSize: 24,
                      color: AppTheme.blue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  ApiClient.instance.currentUser?['nama']?.toString() ??
                      roleName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(email,
                    style:
                        const TextStyle(color: AppTheme.muted, fontSize: 11)),
                const SizedBox(height: 10),
                StatusBadge(roleName),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () async {
            await ApiClient.instance.post('/logout', {});
            ApiClient.instance.token = null;
            ApiClient.instance.currentUser = null;
            if (!context.mounted) return;
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const LoginScreen()),
              (route) => false,
            );
          },
          icon: const Icon(Icons.logout),
          label: const Text('Keluar dari akun'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.redAccent,
            side: const BorderSide(color: Color(0xFFF0CACA)),
          ),
        ),
      ],
    );
  }
}