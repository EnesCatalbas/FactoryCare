// P-3.5 – Açılış, giriş, kayıt, parola sıfırlama
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/auth_exception.dart';
import '../providers/auth_providers.dart';
import '../validators.dart';
import '../../../core/widgets/feedback_widgets.dart';
import 'auth_widgets.dart';

/// Screen 4 — Forgot Password. The success message is identical whether or not
/// the e-mail belongs to an account.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _sent = false;
    });
    try {
      await ref.read(sessionProvider.notifier).sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Parolamı unuttum',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorBanner(_error!),
                const SizedBox(height: 12),
              ],
              if (_sent) ...[
                const SuccessBanner(
                  'Bu e-posta adresi kayıtlıysa parola sıfırlama bağlantısı gönderildi. '
                  'Gelen kutunuzu ve istenmeyen klasörünü kontrol edin.',
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: 'E-posta'),
                validator: AuthValidators.email,
              ),
              const SizedBox(height: 16),
              BusyButton(
                busy: _busy,
                onPressed: _submit,
                label: 'Bağlantı gönder',
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : () => context.go('/login'),
          child: const Text('Girişe dön'),
        ),
      ],
    );
  }
}
