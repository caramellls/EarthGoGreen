import 'package:earthgogreen/core/api_client.dart';
import 'package:earthgogreen/core/app_state.dart';
import 'package:earthgogreen/core/l10n.dart';
import 'package:earthgogreen/core/models.dart';
import 'package:earthgogreen/core/offline_content.dart';
import 'package:earthgogreen/core/theme.dart';
import 'package:earthgogreen/screens/data_sources_screen.dart';
import 'package:earthgogreen/screens/education_screen.dart';
import 'package:earthgogreen/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineApi extends ApiClient {
  _OfflineApi() : super(baseUrl: 'http://127.0.0.1:1');

  @override
  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) async {
    throw const ApiException(0, 'NETWORK', 'offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses the national waste snapshot', () {
    final model = NationalWasteModel.fromJson({
      'scraped_at': '2026-12-09T13:47:36Z',
      'source': {
        'name': 'SIPSN',
        'url': 'https://sampahnasional.kemenlh.go.id/',
        'site_label': 'Data Terverifikasi Update 2026',
      },
      'national': {
        'population': 275657261,
        'tpa_count': 504,
        'regencies_total': 514,
        'regencies_with_data': 510,
        'waste_generated_tpd': 144157.2,
        'waste_managed_tpd': 35585.3,
        'waste_unmanaged_tpd': 108571.8,
        'managed_percent': 24.7,
        'verified_regencies': 488,
        'sanction_progress_percent': 49.0,
      },
      'provinces': [
        {
          'name': 'Jawa Barat',
          'waste_tpd': 25658.3,
          'managed_tpd': 3330.5,
          'managed_percent': 13.0,
          'regencies': 27,
        },
      ],
    });

    expect(model.wasteGeneratedTpd, 144157.2);
    expect(model.wasteManagedTpd, 35585.3);
    expect(model.managedPercent, 24.7);
    expect(model.regenciesWithData, 510);
    expect(model.provinces.single.name, 'Jawa Barat');
    expect(model.sourceUrl, 'https://sampahnasional.kemenlh.go.id/');
    expect(model.scrapedAt, isNotNull);
  });

  test('parses a scan idea with tools, materials, and steps', () {
    final result = ScanResultModel.fromJson({
      'id': 'scan-1',
      'status': 'completed',
      'item': {'id': 'Botol PET', 'en': 'PET bottle'},
      'category': 'anorganik_daur_ulang',
      'confidence': 0.91,
      'reason': {'id': 'Alasan', 'en': 'Reason'},
      'material': {'id': 'Plastik PET', 'en': 'PET plastic'},
      'detected_text': 'PET 1',
      'image_url': '/image',
      'source': 'gemini',
      'created_at': '2026-12-12T10:00:00Z',
      'ideas': [
        {
          'id': 'idea-1',
          'title': {'id': 'Pot tanaman', 'en': 'Planter'},
          'description': {'id': 'Deskripsi', 'en': 'Description'},
          'difficulty': 'mudah',
          'tools': [
            {'id': 'Gunting', 'en': 'Scissors'},
          ],
          'materials': [
            {'id': 'Botol', 'en': 'Bottle'},
          ],
          'steps': [
            {
              'title': {'id': 'Potong', 'en': 'Cut'},
              'description': {'id': 'Potong botol.', 'en': 'Cut the bottle.'},
            },
          ],
          'safety': {'id': 'Hati-hati.', 'en': 'Be careful.'},
        },
      ],
    });

    expect(result.material?.get('id'), 'Plastik PET');
    expect(result.detectedText, 'PET 1');
    expect(result.ideas.single.hasGuide, isTrue);
    expect(result.ideas.single.tools.single.get('en'), 'Scissors');
    expect(result.ideas.single.steps.single.title.get('id'), 'Potong');
    expect(result.ideas.single.safety?.get('en'), 'Be careful.');
  });

  test('parses a waste bank location', () {
    final bank = BankModel.fromJson({
      'id': 'bank-1',
      'name': 'Bank Sampah Melati',
      'address': 'Jl. Melati No. 12',
      'city': 'Jakarta Selatan',
      'province': 'DKI Jakarta',
      'latitude': -6.2615,
      'longitude': 106.8106,
      'phone': '0812-1111-2222',
      'opening_hours': 'Senin–Sabtu 08.00–16.00',
      'is_verified': true,
      'distance_km': 2.4,
    });

    expect(bank.name, 'Bank Sampah Melati');
    expect(
      bank.locationText,
      'Jl. Melati No. 12, Jakarta Selatan, DKI Jakarta',
    );
    expect(bank.distanceKm, 2.4);
    expect(bank.isVerified, isTrue);
  });

  test('parses a reference source with figures and links', () {
    final model = ReferenceSourceModel.fromJson({
      'id': 'klh-statistik-2024',
      'scope': 'national',
      'year': '2024',
      'name': {'id': 'Buku Statistik KLH/BPLH 2024', 'en': 'KLH/BPLH Yearbook'},
      'publisher': {'id': 'KLH', 'en': 'Ministry of Environment'},
      'summary': {'id': 'Ringkasan', 'en': 'Summary'},
      'license': {'id': 'Publikasi pemerintah', 'en': 'Government publication'},
      'note': {'id': 'Catatan', 'en': 'Note'},
      'figures': [
        {
          'value': 20.33,
          'unit': {'id': 'juta ton', 'en': 'million tonnes'},
          'label': {'id': 'Sampah dikelola', 'en': 'Waste managed'},
        },
      ],
      'links': [
        {
          'label': {'id': 'Unduh PDF', 'en': 'Download PDF'},
          'url': 'https://example.com/report.pdf',
        },
      ],
    });

    expect(model.isNational, isTrue);
    expect(model.name.get('en'), 'KLH/BPLH Yearbook');
    expect(model.figures.single.value, 20.33);
    expect(model.figures.single.unit.get('en'), 'million tonnes');
    expect(model.note!.get('id'), 'Catatan');
    expect(model.primaryUrl, 'https://example.com/report.pdf');
  });

  testWidgets('bundled learn data loads', (tester) async {
    await OfflineContent.instance.ensureLoaded();

    final national = OfflineContent.instance.nationalWaste();
    final sources = OfflineContent.instance.referenceSources();

    expect(national, isNotNull);
    expect(national!.wasteGeneratedTpd, greaterThan(0));
    expect(national.provinces, isNotEmpty);
    expect(sources, hasLength(8));
    expect(sources.where((source) => source.isNational), hasLength(5));
    expect(sources.where((source) => !source.isNational), hasLength(3));
  });

  testWidgets('renders the data & sources screen at phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id'),
        supportedLocales: L10n.supportedLocales,
        localizationsDelegates: const [
          L10n.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const DataSourcesScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Data & Sumber'), findsWidgets);
    expect(find.text('RINGKASAN NASIONAL'), findsOneWidget);
    expect(find.text('Catatan kualitas data'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Referensi & sumber data'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Referensi & sumber data'), findsOneWidget);
  });

  testWidgets('shows the learn data card on the education screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'id'});
    tester.view.physicalSize = const Size(1080, 2220);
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
          home: const EducationScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('DATA & SUMBER'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('DATA & SUMBER'), findsOneWidget);
    expect(find.text('144.157'), findsOneWidget);
    expect(find.textContaining('Lihat data & sumber'), findsOneWidget);
  });
}
