// P-11.5 – Kullanıcı düzenleme
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../auth/models/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../../machines/providers/machine_providers.dart';
import '../data/user_admin_validation.dart';
import '../models/user_admin.dart';
import '../../work_orders/providers/work_order_providers.dart';
import '../providers/user_admin_providers.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 8 (edit) — Admin assigns one of the four roles, activates/deactivates
/// and edits allowed profile fields. Email never changes.
class UserEditScreen extends ConsumerWidget {
  const UserEditScreen({super.key, required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isAdminProvider)) {
      return AccessDeniedView(onBack: () => context.go('/dashboard'));
    }
    return ref
        .watch(userDetailProvider(uid))
        .when(
          loading: () => const LoadingView(message: 'Kullanıcı yükleniyor...'),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(userDetailProvider(uid)),
            onBack: () => context.go('/users'),
          ),
          data: (u) => u == null
              ? EmptyView(
                  icon: Icons.person_off_outlined,
                  message: 'Kullanıcı bulunamadı.',
                  actionLabel: 'Kullanıcı listesine dön',
                  onAction: () => context.go('/users'),
                )
              : _Form(key: ValueKey(u.updatedAt), user: u),
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({super.key, required this.user});
  final AppUser user;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.displayName);
  late final _phone = TextEditingController(text: widget.user.phone ?? '');
  late final _job = TextEditingController(text: widget.user.jobTitle ?? '');
  late String _roleId = widget.user.roleId;
  late bool _active = widget.user.isActive;
  String? _factoryId;
  String? _departmentId;
  bool _busy = false;
  String? _error;
  Map<String, String> _server = {};

  @override
  void initState() {
    super.initState();
    _factoryId = widget.user.factoryId;
    _departmentId = widget.user.departmentId;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _job]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _server = {});
    if (!_formKey.currentState!.validate()) return;
    final session = ref.read(sessionProvider);
    if (session is! SessionReady) return;
    final u = widget.user;
    if (_roleId != u.roleId &&
        !await _confirm(
          'Rol değişikliği',
          '${u.displayName}: ${roleLabel(u.roleId)} → ${roleLabel(_roleId)}. '
              'Kullanıcının erişimi hemen değişir.',
          'Rolü değiştir',
        )) {
      return;
    }
    if (u.isActive &&
        !_active &&
        !await _confirm(
          'Kullanıcı pasifleştirilsin mi?',
          '${u.displayName} artık uygulamayı kullanamaz ve yeni iş atanamaz. Geçmiş kayıtlar korunur.',
          'Pasifleştir',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(userAdminRepositoryProvider)
          .updateUser(
            u.uid,
            AdminUserInput(
              displayName: _name.text,
              roleId: _roleId,
              status: _active ? 'active' : 'inactive',
              departmentId: _departmentId,
              factoryId: _factoryId,
              phone: _phone.text,
              jobTitle: _job.text,
            ),
            actorUid: session.user.uid,
            expectedUpdatedAt: u.updatedAt,
          );
      ref.invalidate(userDetailProvider(u.uid));
      ref.invalidate(activeTechniciansProvider);
      if (mounted) {
        showSuccessSnackBar(context, 'Kullanıcı güncellendi.');
        context.go('/users/${u.uid}');
      }
    } on ValidationException catch (e) {
      if (mounted) {
        setState(() => _server = e.fieldErrors);
        _formKey.currentState!.validate();
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final session = ref.watch(sessionProvider);
    final isSelf = session is SessionReady && session.user.uid == u.uid;
    final catalog = ref.watch(referenceCatalogProvider).value;
    final factories = catalog?.factories ?? const [];
    final departments = catalog?.departments ?? const [];

    return ActionBarLayout(
      action: BusyButton(busy: _busy, onPressed: _save, label: 'Kaydet'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : () => context.go('/users/${u.uid}'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Kullanıcı detayı'),
          ),
        ),
        Text(
          'Kullanıcıyı düzenle',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: Spacing.xs),
        Text(u.email),
        const SizedBox(height: Spacing.md),
        if (_error != null) ...[
          ErrorBanner(_error!),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              // Reloads the stored user; the form restarts with current data.
              onPressed: _busy
                  ? null
                  : () => ref.invalidate(userDetailProvider(u.uid)),
              icon: const Icon(Icons.refresh),
              label: const Text('Güncel bilgileri yükle'),
            ),
          ),
          const SizedBox(height: Spacing.sm),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FormSection('Kişisel bilgiler'),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Ad soyad *'),
                validator: (v) =>
                    _check('displayName', UserValidators.displayName(v)),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _job,
                decoration: const InputDecoration(labelText: 'Görev'),
                validator: (v) =>
                    _check('jobTitle', UserValidators.jobTitle(v)),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telefon'),
                validator: (v) => _check('phone', UserValidators.phone(v)),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Organizasyon'),
              DropdownButtonFormField<String?>(
                key: ValueKey('factory-$_factoryId-${factories.length}'),
                isExpanded: true,
                initialValue: factories.any((f) => f.id == _factoryId)
                    ? _factoryId
                    : null,
                decoration: const InputDecoration(labelText: 'Fabrika'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Seçilmedi'),
                  ),
                  for (final f in factories)
                    DropdownMenuItem<String?>(
                      value: f.id,
                      child: Text(f.display),
                    ),
                ],
                onChanged: (v) => setState(() => _factoryId = v),
              ),
              const SizedBox(height: Spacing.md),
              DropdownButtonFormField<String?>(
                key: ValueKey('dept-$_departmentId-${departments.length}'),
                isExpanded: true,
                initialValue: departments.any((d) => d.id == _departmentId)
                    ? _departmentId
                    : null,
                decoration: const InputDecoration(labelText: 'Bölüm'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Seçilmedi'),
                  ),
                  for (final d in departments)
                    DropdownMenuItem<String?>(
                      value: d.id,
                      child: Text(d.display),
                    ),
                ],
                onChanged: (v) => setState(() => _departmentId = v),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Yetki'),
              DropdownButtonFormField<String>(
                key: ValueKey('role-$_roleId'),
                isExpanded: true,
                initialValue: _roleId,
                decoration: InputDecoration(
                  labelText: 'Rol *',
                  helperText: isSelf
                      ? 'Kendi rolünüzü değiştiremezsiniz.'
                      : null,
                ),
                items: [
                  for (final r in RoleIds.all)
                    DropdownMenuItem(value: r, child: Text(roleLabel(r))),
                ],
                onChanged: isSelf
                    ? null
                    : (v) => setState(() => _roleId = v ?? _roleId),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hesap aktif'),
                subtitle: Text(
                  isSelf
                      ? 'Kendi hesabınızı pasifleştiremezsiniz.'
                      : 'Pasif kullanıcı uygulamayı kullanamaz ve iş atanamaz.',
                ),
                value: _active,
                onChanged: isSelf ? null : (v) => setState(() => _active = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
