import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rummy/main.dart';

void main() {
  testWidgets('Rummy v2 renders auth screen when logged out', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const RummyApp());
    await tester.pumpAndSettle();
    expect(find.text('রামি'), findsOneWidget);
    expect(find.text('লগইন'), findsWidgets);
    expect(find.text('নতুন অ্যাকাউন্ট'), findsWidgets);
  });
}
