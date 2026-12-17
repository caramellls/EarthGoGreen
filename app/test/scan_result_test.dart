import 'dart:convert';
import 'dart:typed_data';

import 'package:earthgogreen/core/api_client.dart';
import 'package:earthgogreen/core/app_state.dart';
import 'package:earthgogreen/core/l10n.dart';
import 'package:earthgogreen/core/models.dart';
import 'package:earthgogreen/core/theme.dart';
import 'package:earthgogreen/screens/scan_result_screen.dart';
import 'package:earthgogreen/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineApi extends ApiClient {
  _OfflineApi() : super(baseUrl: 'http://127.0.0.1:1');

  @override
  Future<Uint8List> fetchBytes(String path) async {
    throw const ApiException(0, 'NETWORK', 'offline');
  }
}

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

LText _l(String id, String en) => LText(id: id, en: en);

ScanObjectModel _object({
  required String id,
  required String en,
  String category = 'anorganik_daur_ulang',
  String recyclability = 'recyclable',
  String text = '',
  ScanBoundingBoxModel? box,
}) {
  return ScanObjectModel(
    item: _l(id, en),
    category: category,
    confidence: 0.9,
    recyclability: recyclability,
    material: _l('PET', 'PET'),
    recyclabilityNote: _l('Bisa didaur ulang.', 'Recyclable.'),
    detectedText: text,
    textConfidence: text.isEmpty ? 0 : 0.85,
    boundingBox: box,
  );
}

ScanResultModel _result(List<ScanObjectModel> objects) {
  return ScanResultModel(
    id: 'scan-1',
    status: 'completed',
    category: 'anorganik_daur_ulang',
    imageUrl: '/api/v1/scans/scan-1/image',
    source: 'gemini',
    createdAt: DateTime.utc(2026, 12, 15),
    item: _l('Botol plastik', 'Plastic bottle'),
    confidence: 0.9,
    reason: _l('Botol bening.', 'Clear bottle.'),
    material: _l('PET', 'PET'),
    detectedText: 'PET 1 | ALUMINIUM 330ml',
    objects: objects,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses multi-object scan results with OCR and bounding boxes', () {
    final model = ScanResultModel.fromJson({
      'id': 'scan-1',
      'status': 'completed',
      'category': 'anorganik_daur_ulang',
      'confidence': 0.91,
      'image_url': '/api/v1/scans/scan-1/image',
      'source': 'gemini',
      'created_at': '2026-12-15T10:00:00Z',
      'detected_text': 'PET 1 | ALUMINIUM 330ml',
      'objects': [
        {
          'item': {'id': 'Botol', 'en': 'Bottle'},
          'category': 'anorganik_daur_ulang',
          'confidence': 0.93,
          'material': {'id': 'PET', 'en': 'PET'},
          'recyclability': 'recyclable',
          'recyclability_note': {'id': 'Daur ulang', 'en': 'Recycle'},
          'detected_text': 'PET 1 600ml',
          'text_confidence': 0.88,
          'bounding_box': {'x': 0.1, 'y': 0.2, 'width': 0.3, 'height': 0.4},
        },
        {
          'item': {'id': 'Kaleng', 'en': 'Can'},
          'category': 'anorganik_daur_ulang',
          'confidence': 0.8,
          'recyclability': 'recyclable',
          'detected_text': 'ALUMINIUM 330ml',
          'text_confidence': 0.7,
        },
      ],
    });

    expect(model.objects, hasLength(2));
    expect(model.objects.first.detectedText, 'PET 1 600ml');
    expect(model.objects.first.textConfidence, closeTo(0.88, 0.001));
    expect(model.objects.first.recyclability, 'recyclable');
    expect(model.objects.first.boundingBox?.width, closeTo(0.3, 0.001));
    expect(model.objects.first.boundingBox?.isValid, isTrue);
    expect(model.objects[1].boundingBox, isNull);
  });

  testWidgets('renders per-object cards and toggles bounding boxes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'id'});
    tester.view.physicalSize = const Size(1440, 3200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = AppState(api: _OfflineApi());
    addTearDown(app.dispose);

    await tester.pumpWidget(
      AppScope(
        state: app,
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
          home: ScanResultScreen(
            result: _result([
              _object(
                id: 'Botol plastik',
                en: 'Plastic bottle',
                text: 'PET 1 600ml',
                box: const ScanBoundingBoxModel(
                  x: 0.1,
                  y: 0.1,
                  width: 0.4,
                  height: 0.5,
                ),
              ),
              _object(
                id: 'Kaleng aluminium',
                en: 'Aluminium can',
                text: 'ALUMINIUM 330ml',
              ),
            ]),
            localImage: _pixel,
          ),
        ),
      ),
    );
    await tester.pump();
    // Dekode gambar berjalan di engine nyata, bukan fake async.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scan-bbox-0')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Objek terdeteksi (2)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Objek terdeteksi (2)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('PET 1 600ml'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(
      find.textContaining('ALUMINIUM 330ml'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Botol plastik'), findsWidgets);
    expect(find.textContaining('PET 1 600ml'), findsWidgets);
    expect(find.textContaining('ALUMINIUM 330ml'), findsWidgets);
    expect(find.text('Dapat didaur ulang'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Sembunyikan kotak'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Sembunyikan kotak'));
    await tester.pumpAndSettle();
    expect(find.text('Tampilkan kotak'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scan-bbox-0')), findsNothing);
  });
}
