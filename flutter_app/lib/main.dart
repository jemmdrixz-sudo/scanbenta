import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'screens/app_shell.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = ScanBentaStore();
  await store.load();
  runApp(ScanBentaApp(store: store));
}

class ScanBentaApp extends StatelessWidget {
  const ScanBentaApp({required this.store, super.key});

  final ScanBentaStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScanBenta',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AppShell(store: store),
    );
  }
}