import 'package:earthgogreen/core/l10n.dart';
import 'package:earthgogreen/core/theme.dart';
import 'package:earthgogreen/screens/security_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Locale locale) {
  return MaterialApp(
    locale: locale,
    supportedLocales: L10n.supportedLocales,
    localizationsDelegates: const [
      L10n.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: AppTheme.light(),
    home: const SecurityScreen(),
  );
}

void main() {
  testWidgets('explains camera and location permissions in Indonesian', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(const Locale('id')));
    await tester.pumpAndSettle();

    expect(find.text('Keamanan & Izin'), findsOneWidget);
    expect(find.text('Kamera'), findsOneWidget);
    expect(find.text('Lokasi saat dipakai'), findsOneWidget);
    expect(find.textContaining('Gunakan lokasi saya'), findsOneWidget);
    expect(find.text('Internet'), findsOneWidget);
    expect(find.textContaining('Android Keystore'), findsOneWidget);
  });

  testWidgets('explains camera and location permissions in English', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Security & Permissions'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Location while in use'), findsOneWidget);
    expect(find.textContaining('Use my location'), findsOneWidget);
    expect(find.text('Internet'), findsOneWidget);
    expect(find.textContaining('No background tracking'), findsOneWidget);
  });
}
