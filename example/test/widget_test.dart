import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';

void main() {
  testWidgets('Example App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const AurumPlayerExampleApp());
    expect(find.text('Aurum Video Player'), findsOneWidget);
  });
}
