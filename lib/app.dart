import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/providers/appearance_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/splash/presentation/pages/splash_page.dart';
import 'features/subscriptions/presentation/providers/subscription_processor_provider.dart';

class VexaApp extends ConsumerWidget {
  const VexaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    // The accent is read statically (`AppColors.accent`) all over the tree,
    // so a change re-runs every build below this one. Navigation and state
    // are kept; only the paint changes.
    ref.watch(accentProvider);
    ref.listen(accentProvider, (prev, next) {
      if (prev?.color == next.color) return;
      void rebuild(Element el) {
        el.markNeedsBuild();
        el.visitChildren(rebuild);
      }

      (context as Element).visitChildren(rebuild);
    });
    // Inicializar procesamiento automático de suscripciones
    ref.watch(subscriptionAutoProcessProvider);

    return MaterialApp(
      title: 'Vexa Finance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('es'), Locale('en')],
      locale: const Locale('es'),
      home: const SplashPage(),
    );
  }
}
