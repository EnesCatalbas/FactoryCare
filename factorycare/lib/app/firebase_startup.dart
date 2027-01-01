// P-2.1 – Firebase başlatma ve koleksiyon adları
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../core/text/turkish.dart';
import 'app_theme.dart';

/// Initializes Firebase from the owner-provided native Android configuration
/// (`android/app/google-services.json`). Throws if it is missing or invalid.
Future<void> initializeFirebase() async {
  await Firebase.initializeApp();
}

/// Runs [initializer] and shows [child] once it succeeds. On failure it shows
/// a visible, actionable error with a retry button; it never falls back to
/// mock data.
class FirebaseStartupGate extends StatefulWidget {
  const FirebaseStartupGate({
    super.key,
    required this.child,
    this.initializer = initializeFirebase,
  });

  final Widget child;
  final Future<void> Function() initializer;

  @override
  State<FirebaseStartupGate> createState() => _FirebaseStartupGateState();
}

class _FirebaseStartupGateState extends State<FirebaseStartupGate> {
  late Future<void> _init = widget.initializer();

  void _retry() {
    final next = widget.initializer();
    setState(() {
      _init = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _init,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: appLocale,
            supportedLocales: appSupportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            theme: buildAppTheme(),
            home: const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          debugPrint('Firebase initialization failed: ${snapshot.error}');
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: appLocale,
            supportedLocales: appSupportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            theme: buildAppTheme(),
            home: Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_off,
                          size: 64,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Firebase başlatılamadı',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Firebase yapılandırması eksik veya bağlantı kurulamadı. '
                          'google-services.json dosyasını ve internet bağlantınızı '
                          'kontrol edip tekrar deneyin.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _retry,
                          child: const Text('Tekrar dene'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return widget.child;
      },
    );
  }
}
