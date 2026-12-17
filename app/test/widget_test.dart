import 'package:earthgogreen/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the sign-in screen when there is no saved session', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'id'});
    FlutterSecureStorage.setMockInitialValues({});

    await tester.pumpWidget(const EarthGoGreenApp());
    await tester.pumpAndSettle();

    expect(find.text('EarthGoGreen'), findsWidgets);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Belum punya akun? Daftar'), findsWidgets);
    expect(find.textContaining('demo@earthgogreen.app'), findsNothing);
  });
}
