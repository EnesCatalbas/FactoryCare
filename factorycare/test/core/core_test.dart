import 'package:factorycare/app/router.dart';
import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/core/widgets/feedback_widgets.dart';
import 'package:factorycare/core/widgets/state_views.dart';
import 'package:factorycare/features/auth/data/auth_exception.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/auth/providers/auth_providers.dart';
import 'package:factorycare/app/app_theme.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MaterialApp(
  theme: buildAppTheme(),
  home: Scaffold(body: child),
);

class _ListNotifier extends AsyncNotifier<List<int>> {
  @override
  Future<List<int>> build() async => [1];

  void failRefresh() => state = AsyncError<List<int>>(
    const AppException(AppErrorKind.network, 'Ağ hatası.'),
    StackTrace.empty,
  );
}

final _listProvider = AsyncNotifierProvider<_ListNotifier, List<int>>(
  _ListNotifier.new,
);

AppUser userWith(String role) => AppUser(
  uid: 'u',
  displayName: 'A',
  email: 'a@b.co',
  roleId: role,
  status: 'active',
);

void main() {
  group('typed errors', () {
    AppErrorKind kind(String code) => mapFirestoreError(
      FirebaseException(plugin: 'cloud_firestore', code: code),
    ).kind;

    test('Firestore codes map to kinds', () {
      expect(kind('permission-denied'), AppErrorKind.permissionDenied);
      expect(kind('unauthenticated'), AppErrorKind.unauthenticated);
      expect(kind('unavailable'), AppErrorKind.network);
      expect(kind('deadline-exceeded'), AppErrorKind.network);
      expect(kind('not-found'), AppErrorKind.notFound);
      expect(kind('failed-precondition'), AppErrorKind.unknown);
    });

    test('AC-4.3 permission errors are never masked as other kinds', () {
      final e = mapFirestoreError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      expect(e.message, 'Bu işlem için yetkiniz yok.');
    });

    test('unknown errors do not leak technical text', () {
      final e = mapFirestoreError(StateError('secret internals'));
      expect(e.kind, AppErrorKind.unknown);
      expect(e.message, isNot(contains('secret')));
    });

    test('AuthException is an AppException with a derived kind', () {
      expect(const AuthException('network', 'x').kind, AppErrorKind.network);
      expect(
        const AuthException('permission-denied', 'x').kind,
        AppErrorKind.permissionDenied,
      );
      expect(
        const AuthException('invalid-credential', 'x').kind,
        AppErrorKind.unauthenticated,
      );
      expect(
        mapFirestoreError(const AuthException('network', 'x')).message,
        'x',
      );
    });
  });

  group('role-aware destinations', () {
    List<String> labels(String role) =>
        AppDestinations.forRole(role).map((d) => d.label).toList();

    test(
      'AC-4.2 operator sees only dashboard, machines, faults and own reports',
      () {
        expect(labels(RoleIds.operator), [
          'Panel',
          'Makineler',
          'Arızalar',
          'Raporlar',
        ]);
      },
    );

    test('technician sees operational destinations but no administration', () {
      final l = labels(RoleIds.technician);
      expect(
        l,
        containsAll([
          'İş Emirleri',
          'Bakım Planları',
          'Yedek Parça ve Stok',
          'Raporlar',
        ]),
      );
      expect(l, isNot(contains('Kullanıcılar')));
      expect(l, isNot(contains('Roller ve İzinler')));
    });

    test('AC-4.2 manager cannot manage users or roles', () {
      final l = labels(RoleIds.maintenanceManager);
      expect(l, isNot(contains('Kullanıcılar')));
      expect(l, isNot(contains('Roller ve İzinler')));
    });

    test('AC-4.2 admin sees everything', () {
      expect(labels(RoleIds.admin).length, AppDestinations.all.length);
    });

    test(
      'every destination is visible to at least one of the four roles only',
      () {
        for (final d in AppDestinations.all) {
          expect(d.roles.difference(RoleIds.all.toSet()), isEmpty);
          expect(d.roles, isNotEmpty);
        }
      },
    );

    test('bottom bar never exceeds five destinations', () {
      for (final r in RoleIds.all) {
        expect(AppDestinations.primaryForRole(r).length, lessThanOrEqualTo(5));
        expect(
          AppDestinations.primaryForRole(r).length,
          greaterThanOrEqualTo(2),
        );
      }
    });

    test('canAccess gates destinations and sub-routes, not shared screens', () {
      expect(AppDestinations.canAccess(RoleIds.operator, '/users'), isFalse);
      expect(
        AppDestinations.canAccess(RoleIds.operator, '/work-orders/abc'),
        isFalse,
      );
      expect(AppDestinations.canAccess(RoleIds.operator, '/machines'), isTrue);
      expect(AppDestinations.canAccess(RoleIds.admin, '/users'), isTrue);
      expect(AppDestinations.canAccess(RoleIds.operator, '/profile'), isTrue);
      expect(AppDestinations.canAccess(RoleIds.operator, '/settings'), isTrue);
    });

    test(
      'route guard sends a ready user without role access to access-denied',
      () {
        expect(
          sessionRedirect(SessionReady(userWith('operator')), '/users'),
          '/access-denied',
        );
        expect(
          sessionRedirect(SessionReady(userWith('operator')), '/access-denied'),
          isNull,
        );
        expect(
          sessionRedirect(SessionReady(userWith('admin')), '/users'),
          isNull,
        );
        expect(
          sessionRedirect(SessionReady(userWith('technician')), '/work-orders'),
          isNull,
        );
        expect(sessionRedirect(const SessionSignedOut(), '/users'), '/login');
      },
    );
  });

  group('shared state widgets', () {
    testWidgets('LoadingView shows a progress indicator', (tester) async {
      await tester.pumpWidget(host(const LoadingView()));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Yükleniyor...'), findsOneWidget);
    });

    testWidgets('EmptyView shows a CTA only when one is given', (tester) async {
      await tester.pumpWidget(host(const EmptyView(message: 'Kayıt yok.')));
      expect(find.text('Kayıt yok.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);

      var tapped = false;
      await tester.pumpWidget(
        host(
          EmptyView(
            message: 'Kayıt yok.',
            actionLabel: 'Yeni ekle',
            onAction: () => tapped = true,
          ),
        ),
      );
      await tester.tap(find.text('Yeni ekle'));
      expect(tapped, isTrue);
    });

    testWidgets('ErrorView offers retry for network errors', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        host(
          ErrorView(
            error: const AppException(AppErrorKind.network, 'Bağlantı yok.'),
            onRetry: () => retried = true,
          ),
        ),
      );
      expect(find.text('Bağlantı yok.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      expect(retried, isTrue);
    });

    testWidgets(
      'ErrorView explains permission errors and offers a safe way back, not retry',
      (tester) async {
        var back = false;
        await tester.pumpWidget(
          host(
            ErrorView(
              error: FirebaseException(
                plugin: 'cloud_firestore',
                code: 'permission-denied',
              ),
              onRetry: () {},
              onBack: () => back = true,
            ),
          ),
        );
        expect(find.text('Erişim reddedildi'), findsOneWidget);
        expect(find.text('Tekrar dene'), findsNothing);
        await tester.tap(find.text('Panele dön'));
        expect(back, isTrue);
      },
    );

    testWidgets('AsyncValueView: loading, error, empty, data', (tester) async {
      Widget view(AsyncValue<List<int>> v) => host(
        AsyncValueView<List<int>>(
          value: v,
          isEmpty: (d) => d.isEmpty,
          emptyMessage: 'Liste boş.',
          onRetry: () {},
          builder: (d) => Text('veri:${d.length}'),
        ),
      );
      await tester.pumpWidget(view(const AsyncLoading()));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpWidget(
        view(
          AsyncError(
            const AppException(AppErrorKind.network, 'Ağ hatası.'),
            StackTrace.empty,
          ),
        ),
      );
      expect(find.text('Ağ hatası.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);

      await tester.pumpWidget(view(const AsyncData(<int>[])));
      expect(find.text('Liste boş.'), findsOneWidget);

      await tester.pumpWidget(view(const AsyncData([1, 2])));
      expect(find.text('veri:2'), findsOneWidget);
    });

    testWidgets(
      'failed refresh keeps old data but warns that it may be stale',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        await container.read(_listProvider.future);
        container.read(_listProvider.notifier).failRefresh();
        final value = container.read(_listProvider);
        expect(value.hasValue && value.hasError, isTrue);

        await tester.pumpWidget(
          host(
            AsyncValueView<List<int>>(
              value: value,
              builder: (d) => Text('veri:${d.length}'),
            ),
          ),
        );
        expect(find.text('veri:1'), findsOneWidget);
        expect(find.textContaining('eski olabilir'), findsOneWidget);
      },
    );

    testWidgets(
      'runWithFeedback reports success only after the action succeeds',
      (tester) async {
        late BuildContext ctx;
        await tester.pumpWidget(
          host(
            Builder(
              builder: (c) {
                ctx = c;
                return const SizedBox();
              },
            ),
          ),
        );

        var ok = false;
        await tester.runAsync(() async {
          ok = await runWithFeedback(
            ctx,
            () async {},
            successMessage: 'Kaydedildi.',
          );
        });
        await tester.pump();
        expect(ok, isTrue);
        expect(find.text('Kaydedildi.'), findsOneWidget);
      },
    );

    testWidgets(
      'AC-4.3 runWithFeedback never shows success when the write fails',
      (tester) async {
        late BuildContext ctx;
        await tester.pumpWidget(
          host(
            Builder(
              builder: (c) {
                ctx = c;
                return const SizedBox();
              },
            ),
          ),
        );

        var ok = true;
        await tester.runAsync(() async {
          ok = await runWithFeedback(
            ctx,
            () async => throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            ),
            successMessage: 'Kaydedildi.',
          );
        });
        await tester.pump();
        expect(ok, isFalse);
        expect(find.text('Kaydedildi.'), findsNothing);
        expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
      },
    );
  });

  group('theme', () {
    test('AC-16.1 uses the documented palette', () {
      final t = buildAppTheme();
      expect(t.useMaterial3, isTrue);
      expect(t.colorScheme.primary, AppColors.primary);
      expect(t.colorScheme.error, AppColors.critical);
      expect(t.scaffoldBackgroundColor, AppColors.background);
      expect(t.extension<StatusColors>()!.success, AppColors.success);
    });
  });
}
