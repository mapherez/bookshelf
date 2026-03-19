import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookshelf/app/app.dart';
import 'package:bookshelf/core/models/models.dart';
import 'package:bookshelf/core/services/in_memory_app_settings_repository.dart';
import 'package:bookshelf/core/services/in_memory_cover_storage_service.dart';
import 'package:bookshelf/core/services/in_memory_library_repository.dart';

Future<void> setFullHdSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1920, 1080));
}

Finder bookcaseTile(String name) {
  return find.ancestor(
    of: find.text(name),
    matching: find.byType(InkWell),
  );
}

void main() {
  testWidgets('Home screen shows library title', (tester) async {
    await setFullHdSurface(tester);

    await tester.pumpWidget(
      PersonalLibraryApp(
        repository: InMemoryLibraryRepository(),
        settingsRepository: InMemoryAppSettingsRepository(),
        coverStorageService: InMemoryCoverStorageService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Personal Library Manager'), findsOneWidget);
    expect(find.text('Sala'), findsOneWidget);
    expect(find.text('Sync'), findsOneWidget);
  });

  testWidgets('User can create a new bookcase', (tester) async {
    await setFullHdSurface(tester);

    await tester.pumpWidget(
      PersonalLibraryApp(
        repository: InMemoryLibraryRepository(
          initialData: LibraryData.empty(),
        ),
        settingsRepository: InMemoryAppSettingsRepository(),
        coverStorageService: InMemoryCoverStorageService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Hall');
    await tester.tap(find.text('Criar'));
    await tester.pumpAndSettle();

    expect(find.text('Hall'), findsOneWidget);
  });

  testWidgets('User can open a bookcase details screen', (tester) async {
    await setFullHdSurface(tester);

    await tester.pumpWidget(
      PersonalLibraryApp(
        repository: InMemoryLibraryRepository(),
        settingsRepository: InMemoryAppSettingsRepository(),
        coverStorageService: InMemoryCoverStorageService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(bookcaseTile('Sala'));
    await tester.tap(bookcaseTile('Sala'));
    await tester.pumpAndSettle();

    expect(
      find.text('Gerir shelves e começar a organizar livros.'),
      findsOneWidget,
    );
    expect(find.text('Shelf 1'), findsOneWidget);
  });

  testWidgets('User can add a book inside a shelf', (tester) async {
    await setFullHdSurface(tester);

    await tester.pumpWidget(
      PersonalLibraryApp(
        repository: InMemoryLibraryRepository(),
        settingsRepository: InMemoryAppSettingsRepository(),
        coverStorageService: InMemoryCoverStorageService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(bookcaseTile('Sala'));
    await tester.tap(bookcaseTile('Sala'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Adicionar livro').first);
    await tester.tap(find.text('Adicionar livro').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Neuromancer');
    await tester.enterText(find.byType(TextField).at(1), 'William Gibson');
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();

    expect(find.text('Neuromancer'), findsOneWidget);
  });

  testWidgets('User can search books from home', (tester) async {
    await setFullHdSurface(tester);

    await tester.pumpWidget(
      PersonalLibraryApp(
        repository: InMemoryLibraryRepository(),
        settingsRepository: InMemoryAppSettingsRepository(),
        coverStorageService: InMemoryCoverStorageService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'dune');
    await tester.pumpAndSettle();

    expect(find.text('Resultados'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Frank Herbert · Shelf 1 · Sala'), findsOneWidget);
  });

  testWidgets('User can switch visual mode', (tester) async {
    final settingsRepository = InMemoryAppSettingsRepository();

    await setFullHdSurface(tester);

    await tester.pumpWidget(
      PersonalLibraryApp(
        repository: InMemoryLibraryRepository(),
        settingsRepository: settingsRepository,
        coverStorageService: InMemoryCoverStorageService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Spine'));
    await tester.pumpAndSettle();

    expect(find.text('Modo visual'), findsOneWidget);
    expect(find.text('Sala'), findsOneWidget);
    expect(
      (await settingsRepository.loadSettings()).displayMode,
      LibraryDisplayMode.spine,
    );
  });

  testWidgets('Saved visual mode is loaded on startup', (tester) async {
    await setFullHdSurface(tester);

    await tester.pumpWidget(
      PersonalLibraryApp(
        repository: InMemoryLibraryRepository(),
        settingsRepository: InMemoryAppSettingsRepository(
          initialSettings: const AppSettings(
            schemaVersion: 1,
            displayMode: LibraryDisplayMode.spine,
          ),
        ),
        coverStorageService: InMemoryCoverStorageService(),
      ),
    );
    await tester.pumpAndSettle();

    final segmentedButton = tester.widget<SegmentedButton<LibraryDisplayMode>>(
      find.byType(SegmentedButton<LibraryDisplayMode>),
    );

    expect(segmentedButton.selected, {LibraryDisplayMode.spine});
  });
}
