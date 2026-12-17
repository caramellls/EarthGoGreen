import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_state.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'screens/auth_screen.dart';
import 'screens/shell_screen.dart';
import 'screens/splash_screen.dart';
import 'widgets/common.dart';
import 'widgets/connectivity_monitor.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EarthGoGreenApp());
}

class EarthGoGreenApp extends StatefulWidget {
  const EarthGoGreenApp({super.key});

  @override
  State<EarthGoGreenApp> createState() => _EarthGoGreenAppState();
}

class _EarthGoGreenAppState extends State<EarthGoGreenApp> {
  late final AppState _app;
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _app = AppState();
    _app.init();
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _app,
      child: ConnectivityMonitor(
        app: _app,
        messengerKey: _messengerKey,
        child: ListenableBuilder(
          listenable: _app,
          builder: (context, _) {
            return MaterialApp(
              scaffoldMessengerKey: _messengerKey,
              title: 'EarthGoGreen',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: _app.themeMode,
              themeAnimationDuration: AppMotion.slow,
              themeAnimationCurve: AppMotion.curve,
              locale: Locale(_app.language),
              supportedLocales: L10n.supportedLocales,
              localizationsDelegates: const [
                L10n.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              scrollBehavior: const AppScrollBehavior(),
              home: AnimatedSwitcher(
                duration: AppMotion.screen,
                switchInCurve: AppMotion.emphasized,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final scale = Tween<double>(
                    begin: 0.985,
                    end: 1,
                  ).animate(animation);
                  return FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: scale, child: child),
                  );
                },
                child: _app.booting
                    ? const SplashScreen(key: ValueKey('splash'))
                    : _app.isLoggedIn
                    ? const ShellScreen(key: ValueKey('shell'))
                    : const AuthScreen(key: ValueKey('auth')),
              ),
            );
          },
        ),
      ),
    );
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
