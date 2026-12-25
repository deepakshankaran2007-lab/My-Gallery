
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_gallery/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('My Gallery app launches', (WidgetTester tester) async {
    await tester.pumpWidget(const MyGalleryApp());
    await tester.pump();

    expect(find.byType(MyGalleryApp), findsOneWidget);
  });
}
