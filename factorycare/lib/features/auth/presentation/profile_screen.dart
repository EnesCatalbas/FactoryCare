// P-3.6 – Profil ve ayarlar
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/auth_exception.dart';
import '../providers/auth_providers.dart';
import '../validators.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/initials_avatar.dart';

/// Screen 6 — User Profile. Only displayName, phone and jobTitle are editable;
/// e-mail, role and status are read-only (and Rules enforce it).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _job;
  bool _busy = false;
  bool _saved = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    final u = s is SessionReady ? s.user : null;
    _name = TextEditingController(text: u?.displayName ?? '');
    _phone = TextEditingController(text: u?.phone ?? '');
    _job = TextEditingController(text: u?.jobTitle ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _job.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _saved = false;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .updateProfile(
            displayName: _name.text,
            phone: _phone.text,
            jobTitle: _job.text,
          );
      if (mounted) setState(() => _saved = true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (session is! SessionReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final user = session.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profilim'),
        leading: BackButton(onPressed: () => context.go('/dashboard')),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      ErrorBanner(_error!),
                      const SizedBox(height: 12),
                    ],
                    if (_saved) ...[
                      const SuccessBanner('Profiliniz güncellendi.'),
                      const SizedBox(height: 12),
                    ],
                    Center(child: InitialsAvatar(user.displayName, radius: 36)),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Ad soyad'),
                      validator: AuthValidators.name,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefon (isteğe bağlı)',
                      ),
                      validator: AuthValidators.optionalPhone,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _job,
                      decoration: const InputDecoration(
                        labelText: 'Ünvan (isteğe bağlı)',
                      ),
                      validator: AuthValidators.optionalJobTitle,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.email_outlined),
                            title: const Text('E-posta'),
                            subtitle: Text(user.email),
                          ),
                          ListTile(
                            leading: const Icon(Icons.badge_outlined),
                            title: const Text('Rol'),
                            subtitle: Text(user.roleLabel),
                          ),
                          ListTile(
                            leading: const Icon(Icons.verified_user_outlined),
                            title: const Text('Durum'),
                            subtitle: Text(
                              user.isActive ? 'Aktif' : 'Devre dışı',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    BusyButton(busy: _busy, onPressed: _save, label: 'Kaydet'),
                    const Divider(height: 32),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: _busy
                          ? null
                          : () => ref.read(sessionProvider.notifier).signOut(),
                      icon: const Icon(Icons.logout),
                      label: const Text('Çıkış yap'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
