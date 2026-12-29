import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router/app_router.dart';
import 'app/theme/scwms_theme.dart';
import 'core/auth/auth_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: ScwmsApp()));
}

class ScwmsApp extends ConsumerWidget {
  const ScwmsApp({super.key});

  ThemeMode _resolveThemeMode(String? raw) {
    return switch ((raw ?? 'LIGHT').toUpperCase()) {
      'DARK' => ThemeMode.dark,
      'SYSTEM' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final prefTheme = ref.watch(
      authControllerProvider.select((s) => s.preferences?.theme),
    );
    return MaterialApp.router(
      title: 'SCWMS — Supply Chain & Warehouse Management System',
      debugShowCheckedModeBanner: false,
      theme: ScwmsTheme.light(),
      darkTheme: ScwmsTheme.dark(),
      themeMode: _resolveThemeMode(prefTheme),
      routerConfig: router,
    );
  }
}
