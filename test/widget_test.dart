import 'package:flutter_test/flutter_test.dart';

import 'package:bookshelf/app/app.dart';
import 'package:bookshelf/core/services/in_memory_library_repository.dart';

void main() {
  testWidgets('Home screen shows library title', (tester) async {
    await tester.pumpWidget(
      PersonalLibraryApp(repository: InMemoryLibraryRepository()),
    );
    await tester.pump();

    expect(find.text('Personal Library Manager'), findsOneWidget);
    expect(find.text('Sala'), findsOneWidget);
  });
}
