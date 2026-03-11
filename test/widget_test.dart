import 'package:flutter_test/flutter_test.dart';

import 'package:bookshelf/app/app.dart';

void main() {
  testWidgets('Home screen shows library title', (tester) async {
    await tester.pumpWidget(const PersonalLibraryApp());
    await tester.pump();

    expect(find.text('Personal Library Manager'), findsOneWidget);
    expect(find.text('Sala'), findsOneWidget);
  });
}
