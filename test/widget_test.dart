import 'package:flutter_test/flutter_test.dart';
import 'package:billionaire/main.dart';

void main() {
  testWidgets('BILLIONAIRE home screen renders', (tester) async {
    await tester.pumpWidget(const App());
    expect(find.text('BILLIONAIRE'), findsOneWidget);
    expect(find.text('The hunt begins.'), findsOneWidget);
  });
}
