import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookshelf/app/app.dart';
import 'package:bookshelf/core/models/models.dart';
import 'package:bookshelf/core/services/in_memory_library_repository.dart';

void main() {
  testWidgets('Home screen shows library title', (tester) async {
    await tester.pumpWidget(
      PersonalLibraryApp(repository: InMemoryLibraryRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Personal Library Manager'), findsOneWidget);
    expect(find.text('Sala'), findsOneWidget);
  });

  testWidgets('User can create a new bookcase', (tester) async {
    await tester.pumpWidget(
      PersonalLibraryApp(repository: InMemoryLibraryRepository(initialData: LibraryData.empty())),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Hall');
    await tester.tap(find.text('Criar'));
    await tester.pumpAndSettle();

    expect(find.text('Hall'), findsOneWidget);
  });

  testWidgets('User can open a bookcase details screen', (tester) async {
    await tester.pumpWidget(
      PersonalLibraryApp(repository: InMemoryLibraryRepository()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sala'));
    await tester.pumpAndSettle();

    expect(find.text('Gerir shelves e começar a organizar livros.'), findsOneWidget);
    expect(find.text('Shelf 1'), findsOneWidget);
  });
}
