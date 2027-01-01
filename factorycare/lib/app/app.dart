// P-2.1 – Firebase başlatma ve koleksiyon adları
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/text/turkish.dart';
import 'app_theme.dart';
import 'firebase_startup.dart';
import 'router.dart';

/// Root widget. Firebase must initialize before any provider touches Auth or
/// Firestore, so the router app is only built once the startup gate succeeds.
class FactoryCareApp extends StatelessWidget {
  const FactoryCareApp({
    super.key,
    this.firebaseInitializer = initializeFirebase,
  });

  final Future<void> Function() firebaseInitializer;

  @override
  Widget build(BuildContext context) {
    return FirebaseStartupGate(
      initializer: firebaseInitializer,
      child: const _RouterApp(),
    );
  }
}

class _RouterApp extends ConsumerWidget {
  const _RouterApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'FactoryCare',
      debugShowCheckedModeBanner: false,
      locale: appLocale,
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      theme: buildAppTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
