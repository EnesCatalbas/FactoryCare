import 'package:flutter/material.dart';

import 'app/firebase_startup.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FactoryCareApp());
}

class FactoryCareApp extends StatelessWidget {
  const FactoryCareApp({
    super.key,
    this.firebaseInitializer = initializeFirebase,
  });

  final Future<void> Function() firebaseInitializer;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FactoryCare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
      ),
      home: FirebaseStartupGate(
        initializer: firebaseInitializer,
        child: const PlaceholderScreen(),
      ),
    );
  }
}

class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.precision_manufacturing,
                    size: 72, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text('FactoryCare', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  'Fabrika bakım ve arıza yönetimi',
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
