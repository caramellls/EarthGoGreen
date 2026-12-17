import 'package:earthgogreen/core/api_client.dart';
import 'package:earthgogreen/core/app_state.dart';
import 'package:earthgogreen/core/l10n.dart';
import 'package:earthgogreen/core/models.dart';
import 'package:earthgogreen/core/theme.dart';
import 'package:earthgogreen/screens/support_screen.dart';
import 'package:earthgogreen/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SupportApi extends ApiClient {
  _SupportApi() : super(baseUrl: 'http://127.0.0.1:1');

  Map<String, dynamic>? lastPayload;

  @override
  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    bool auth = true,
  }) async {
    lastPayload = Map<String, dynamic>.from(body! as Map);
    return {'status': 'received', 'ticket_id': '20261215-010203-abcd1234'};
  }
}

Widget _app(AppState state) {
  return AppScope(
    state: state,
    child: MaterialApp(
      locale: const Locale('id'),
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      home: const SupportScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'validates and sends a support report with email and description',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'id'});
      tester.view.physicalSize = const Size(1440, 3200);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = _SupportApi();
      final app = AppState(api: api);
      app.user = const UserModel(
        id: 'user-1',
        email: 'adit@example.com',
        name: 'Adit',
        locale: 'id',
        pointsBalance: 0,
        streakDays: 0,
      );
      addTearDown(app.dispose);

      await tester.pumpWidget(_app(app));
      await tester.pumpAndSettle();

      // Email akun terisi otomatis.
      expect(find.text('adit@example.com'), findsOneWidget);

      // Deskripsi terlalu pendek ditolak sebelum dikirim.
      await tester.enterText(find.byType(TextField).at(1), 'singkat');
      await tester.scrollUntilVisible(
        find.text('Kirim laporan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Kirim laporan'));
      await tester.pumpAndSettle();
      expect(find.text('Deskripsi minimal 10 karakter.'), findsOneWidget);
      expect(api.lastPayload, isNull);

      await tester.enterText(
        find.byType(TextField).at(1),
        'Scan gagal terus saat memakai kamera di Android 14.',
      );
      await tester.scrollUntilVisible(
        find.text('Kirim laporan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Kirim laporan'));
      await tester.pumpAndSettle();

      expect(find.text('Laporan terkirim'), findsOneWidget);
      expect(find.textContaining('20261215-010203-abcd1234'), findsOneWidget);
      expect(api.lastPayload?['email'], 'adit@example.com');
      expect(
        api.lastPayload?['description'],
        'Scan gagal terus saat memakai kamera di Android 14.',
      );
      expect(api.lastPayload?['locale'], 'id');
      expect(api.lastPayload?['platform'], isNotEmpty);
    },
  );
}
