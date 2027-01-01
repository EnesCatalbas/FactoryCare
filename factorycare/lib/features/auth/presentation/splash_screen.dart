// P-3.5 – Açılış, giriş, kayıt, parola sıfırlama
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_exception.dart';
import '../providers/auth_providers.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/feedback_widgets.dart';

/// Screen 1 — Splash. Resolves the session and also hosts the safe,
/// non-protected states: loading, error, missing profile and disabled profile.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final controller = ref.read(sessionProvider.notifier);

    Widget body;
    switch (session) {
      case SessionError(:final message):
        body = _Info(
          icon: Icons.cloud_off,
          title: 'Oturum açılamadı',
          message: message,
          error: _error,
          actions: [
            BusyButton(
              busy: _busy,
              onPressed: () => _run(controller.reload),
              label: 'Tekrar dene',
            ),
            TextButton(
              onPressed: _busy ? null : () => _run(controller.signOut),
              child: const Text('Çıkış yap'),
            ),
          ],
        );
      case SessionProfileMissing():
        body = _Info(
          icon: Icons.person_off_outlined,
          title: 'Profiliniz bulunamadı',
          message:
              'Hesabınız var ancak kullanıcı profiliniz oluşturulmamış. '
              'Operatör profilinizi şimdi oluşturabilir veya çıkış yapabilirsiniz.',
          error: _error,
          actions: [
            BusyButton(
              busy: _busy,
              onPressed: () => _run(controller.createMissingProfile),
              label: 'Profili oluştur',
            ),
            TextButton(
              onPressed: _busy ? null : () => _run(controller.signOut),
              child: const Text('Çıkış yap'),
            ),
          ],
        );
      case SessionBlocked(:final message):
        body = _Info(
          icon: Icons.block,
          title: 'Erişim kapalı',
          message: message,
          error: _error,
          actions: [
            BusyButton(
              busy: _busy,
              onPressed: () => _run(controller.signOut),
              label: 'Çıkış yap',
            ),
          ],
        );
      case SessionLoading() || SessionSignedOut() || SessionReady():
        body = const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandEmblem(size: 96),
            SizedBox(height: 24),
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Oturum kontrol ediliyor...'),
          ],
        );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: body),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
    this.error,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? error;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(icon, size: 64, color: theme.colorScheme.error),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (error != null) ...[
            const SizedBox(height: 12),
            ErrorBanner(error!),
          ],
          const SizedBox(height: 16),
          ...actions,
        ],
      ),
    );
  }
}
