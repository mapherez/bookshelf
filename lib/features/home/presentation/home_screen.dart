import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../core/services/file_library_repository.dart';
import '../../../core/services/library_repository.dart';

class HomeScreen extends StatelessWidget {
  HomeScreen({
    super.key,
    required this.repository,
  });

  final LibraryRepository repository;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LibraryData>(
      future: repository.loadLibrary(),
      builder: (context, snapshot) {
        final libraryData = snapshot.data ?? LibraryData.empty();
        final libraryPathFuture = repository is FileLibraryRepository
            ? (repository as FileLibraryRepository).getLibraryRootPath()
            : Future<String>.value('In-memory preview');

        return Scaffold(
          appBar: AppBar(
            title: const Text('Bookshelf'),
            centerTitle: false,
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Personal Library Manager',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(
                'Estrutura inicial pronta: modelos, persistência local em JSON e home screen ligada ao repositório.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 12),
              FutureBuilder<String>(
                future: libraryPathFuture,
                builder: (context, pathSnapshot) {
                  final pathLabel =
                      pathSnapshot.data ?? 'A preparar armazenamento local...';

                  return Text(
                    'Storage: $pathLabel',
                    style: Theme.of(context).textTheme.bodyMedium,
                  );
                },
              ),
              const SizedBox(height: 24),
              for (final bookcase in libraryData.bookcases)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _BookcaseCard(bookcase: bookcase),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () {},
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}

class _BookcaseCard extends StatelessWidget {
  const _BookcaseCard({
    required this.bookcase,
  });

  final Bookcase bookcase;

  @override
  Widget build(BuildContext context) {
    final totalBooks = bookcase.shelves.fold<int>(
      0,
      (count, shelf) => count + shelf.books.length,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(bookcase.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('${bookcase.shelves.length} shelves · $totalBooks books'),
            const SizedBox(height: 16),
            for (var index = 0; index < bookcase.shelves.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ShelfPreview(
                  shelfIndex: index,
                  shelf: bookcase.shelves[index],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ShelfPreview extends StatelessWidget {
  const _ShelfPreview({
    required this.shelfIndex,
    required this.shelf,
  });

  final int shelfIndex;
  final LibraryShelf shelf;

  @override
  Widget build(BuildContext context) {
    final preview = shelf.books.isEmpty
        ? 'Sem livros'
        : shelf.books.map((book) => book.title).join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.brown.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text('Shelf ${shelfIndex + 1}: $preview'),
    );
  }
}
