import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../core/services/library_repository.dart';

class BookcaseDetailsScreen extends StatefulWidget {
  const BookcaseDetailsScreen({
    super.key,
    required this.repository,
    required this.bookcaseId,
  });

  final LibraryRepository repository;
  final String bookcaseId;

  @override
  State<BookcaseDetailsScreen> createState() => _BookcaseDetailsScreenState();
}

enum BookcaseDetailViewMode {
  list,
  cover,
  spine,
}

class _BookcaseDetailsScreenState extends State<BookcaseDetailsScreen> {
  late Future<LibraryData> _libraryFuture;
  BookcaseDetailViewMode _viewMode = BookcaseDetailViewMode.list;
  bool _isDraggingBook = false;
  String? _dragSourceShelfId;
  String? _draggedBookId;

  @override
  void initState() {
    super.initState();
    _libraryFuture = widget.repository.loadLibrary();
  }

  Future<void> _reloadLibrary() async {
    setState(() {
      _libraryFuture = widget.repository.loadLibrary();
    });
  }

  Future<void> _addShelf() async {
    final libraryData = await widget.repository.loadLibrary();
    final bookcase = _findBookcase(libraryData);

    if (bookcase == null) {
      return;
    }

    final timestamp = _now();
    final updatedBookcase = bookcase.copyWith(
      shelves: [
        ...bookcase.shelves,
        LibraryShelf(
          id: _generateId('shelf'),
          books: const [],
          position: _nextShelfPosition(bookcase),
          updatedAt: timestamp,
          lastModifiedBy: 'local-user',
        ),
      ],
      updatedAt: timestamp,
      lastModifiedBy: 'local-user',
    );

    await _saveBookcase(libraryData, updatedBookcase);
  }

  Future<void> _deleteShelf(LibraryShelf shelf, int shelfNumber) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apagar shelf'),
        content: Text('Queres apagar a shelf $shelfNumber?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );

    if (shouldDelete != true) {
      return;
    }

    final libraryData = await widget.repository.loadLibrary();
    final bookcase = _findBookcase(libraryData);

    if (bookcase == null) {
      return;
    }

    final updatedBookcase = bookcase.copyWith(
      shelves: bookcase.shelves
          .map(
            (currentShelf) => currentShelf.id == shelf.id
                ? currentShelf.copyWith(
                    deletedAt: _now(),
                    updatedAt: _now(),
                    lastModifiedBy: 'local-user',
                  )
                : currentShelf,
          )
          .toList(),
      updatedAt: _now(),
      lastModifiedBy: 'local-user',
    );

    await _saveBookcase(libraryData, updatedBookcase);
  }

  Future<void> _moveShelf({
    required LibraryShelf shelf,
    required int direction,
  }) async {
    final libraryData = await widget.repository.loadLibrary();
    final bookcase = _findBookcase(libraryData);
    if (bookcase == null) {
      return;
    }

    final orderedShelves = [...bookcase.activeShelves]
      ..sort((left, right) => left.position.compareTo(right.position));
    final currentIndex = orderedShelves.indexWhere((currentShelf) => currentShelf.id == shelf.id);
    final targetIndex = currentIndex + direction;

    if (currentIndex < 0 || targetIndex < 0 || targetIndex >= orderedShelves.length) {
      return;
    }

    final reorderedShelves = [...orderedShelves];
    final movedShelf = reorderedShelves.removeAt(currentIndex);
    reorderedShelves.insert(targetIndex, movedShelf);
    final timestamp = _now();
    final updatedVisibleShelves = reorderedShelves.asMap().entries.map((entry) {
      final currentShelf = entry.value;
      return currentShelf.copyWith(
        position: entry.key,
        updatedAt: timestamp,
        lastModifiedBy: 'local-user',
      );
    }).toList();

    final deletedShelves = bookcase.shelves.where((currentShelf) => currentShelf.isDeleted);

    await _saveBookcase(
      libraryData,
      bookcase.copyWith(
        shelves: [
          ...updatedVisibleShelves,
          ...deletedShelves,
        ],
        updatedAt: timestamp,
        lastModifiedBy: 'local-user',
      ),
    );
  }

  Future<void> _addBook(Bookcase sourceBookcase, LibraryShelf shelf) async {
    final result = await showDialog<_BookFormResult>(
      context: context,
      builder: (context) => _BookDialog(
        title: 'Novo livro',
        actionLabel: 'Adicionar',
        shelves: sourceBookcase.activeShelves,
        initialShelfId: shelf.id,
      ),
    );

    if (result == null) {
      return;
    }

    final libraryData = await widget.repository.loadLibrary();
    final currentBookcase = _findBookcase(libraryData);

    if (currentBookcase == null) {
      return;
    }

    final newBook = Book(
      id: _generateId('book'),
      title: result.title,
      author: result.author,
      position: _nextBookPosition(
        currentBookcase.shelves.firstWhere((currentShelf) => currentShelf.id == result.shelfId),
      ),
      updatedAt: _now(),
      notes: result.notes,
      lastModifiedBy: 'local-user',
    );

    final updatedShelves = currentBookcase.shelves.map((currentShelf) {
      if (currentShelf.id == result.shelfId) {
        return currentShelf.copyWith(
          books: [
            ...currentShelf.books,
            newBook,
          ],
        );
      }

      return currentShelf;
    }).toList();

    await _saveBookcase(
      libraryData,
      currentBookcase.copyWith(
        shelves: updatedShelves,
      ),
    );
  }

  Future<void> _editBook(Bookcase bookcase, LibraryShelf shelf, Book book) async {
    final result = await showDialog<_BookFormResult>(
      context: context,
      builder: (context) => _BookDialog(
        title: 'Editar livro',
        actionLabel: 'Guardar',
        shelves: bookcase.activeShelves,
        initialShelfId: shelf.id,
        initialBook: book,
      ),
    );

    if (result == null) {
      return;
    }

    final libraryData = await widget.repository.loadLibrary();
    final currentBookcase = _findBookcase(libraryData);

    if (currentBookcase == null) {
      return;
    }

    final contentChanged =
        book.title != result.title ||
        book.author != result.author ||
        (book.notes ?? '') != result.notes;
    final movedToAnotherShelf = result.shelfId != shelf.id;
    final updatedBook = book.copyWith(
      title: result.title,
      author: result.author,
      notes: result.notes,
      updatedAt: contentChanged ? _now() : book.updatedAt,
      lastModifiedBy: 'local-user',
      deletedAt: null,
    );

    final timestamp = _now();
    final destinationShelf = currentBookcase.shelves.firstWhere(
      (currentShelf) => currentShelf.id == result.shelfId,
    );
    final destinationPosition = movedToAnotherShelf
        ? _nextBookPosition(destinationShelf)
        : book.position;

    final updatedShelves = currentBookcase.shelves.map((currentShelf) {
      final withoutBook = currentShelf.books
          .where((currentBook) => currentBook.id != book.id)
          .toList();

      if (currentShelf.id == result.shelfId) {
        return currentShelf.copyWith(
          books: [
            ...withoutBook,
            updatedBook.copyWith(position: destinationPosition),
          ],
          updatedAt: movedToAnotherShelf ? timestamp : currentShelf.updatedAt,
          lastModifiedBy:
              movedToAnotherShelf ? 'local-user' : currentShelf.lastModifiedBy,
        );
      }

      if (currentShelf.id == shelf.id && movedToAnotherShelf) {
        return currentShelf.copyWith(
          books: withoutBook,
          updatedAt: timestamp,
          lastModifiedBy: 'local-user',
        );
      }

      return currentShelf.copyWith(books: withoutBook);
    }).toList();

    await _saveBookcase(
      libraryData,
      currentBookcase.copyWith(
        shelves: updatedShelves,
      ),
    );
  }

  Future<void> _deleteBook(LibraryShelf shelf, Book book) async {
    final libraryData = await widget.repository.loadLibrary();
    final bookcase = _findBookcase(libraryData);

    if (bookcase == null) {
      return;
    }

    final updatedShelves = bookcase.shelves
        .map(
          (currentShelf) => currentShelf.id == shelf.id
              ? currentShelf.copyWith(
                  books: currentShelf.books
                      .map(
                        (currentBook) => currentBook.id == book.id
                            ? currentBook.copyWith(
                                deletedAt: _now(),
                                updatedAt: _now(),
                                lastModifiedBy: 'local-user',
                              )
                            : currentBook,
                      )
                      .toList(),
                )
              : currentShelf,
        )
        .toList();

    await _saveBookcase(
      libraryData,
      bookcase.copyWith(
        shelves: updatedShelves,
      ),
    );
  }

  Future<void> _moveBook({
    required LibraryShelf shelf,
    required Book book,
    required int direction,
  }) async {
    final orderedBooks = [...shelf.activeBooks]
      ..sort((left, right) => left.position.compareTo(right.position));
    final currentIndex = orderedBooks.indexWhere((currentBook) => currentBook.id == book.id);
    final targetIndex = currentIndex + direction;

    if (currentIndex < 0 || targetIndex < 0 || targetIndex >= orderedBooks.length) {
      return;
    }

    final libraryData = await widget.repository.loadLibrary();
    final bookcase = _findBookcase(libraryData);
    if (bookcase == null) {
      return;
    }

    final reorderedBooks = [...orderedBooks];
    final movedBook = reorderedBooks.removeAt(currentIndex);
    reorderedBooks.insert(targetIndex, movedBook);
    final timestamp = _now();
    final updatedBooks = reorderedBooks.asMap().entries.map((entry) {
      final currentBook = entry.value;
      return currentBook.copyWith(
        position: entry.key,
        updatedAt: currentBook.updatedAt,
      );
    }).toList();

    final updatedShelves = bookcase.shelves.map((currentShelf) {
      if (currentShelf.id != shelf.id) {
        return currentShelf;
      }

      final deletedBooks = currentShelf.books.where((currentBook) => currentBook.isDeleted);
      return currentShelf.copyWith(
        books: [
          ...updatedBooks,
          ...deletedBooks,
        ],
        updatedAt: timestamp,
        lastModifiedBy: 'local-user',
      );
    }).toList();

    await _saveBookcase(
      libraryData,
      bookcase.copyWith(
        shelves: updatedShelves,
      ),
    );
  }

  Future<void> _moveBookToShelf({
    required String sourceShelfId,
    required String targetShelfId,
    required String bookId,
    int? targetIndex,
  }) async {
    final libraryData = await widget.repository.loadLibrary();
    final bookcase = _findBookcase(libraryData);
    if (bookcase == null) {
      return;
    }

    final sourceShelf = bookcase.shelves.firstWhere(
      (shelf) => shelf.id == sourceShelfId,
    );
    final targetShelf = bookcase.shelves.firstWhere(
      (shelf) => shelf.id == targetShelfId,
    );
    final book = sourceShelf.books.firstWhere(
      (currentBook) => currentBook.id == bookId,
    );
    final timestamp = _now();
    final sourceActiveBooks = [...sourceShelf.activeBooks]
      ..sort((left, right) => left.position.compareTo(right.position));
    final sourceIndex = sourceActiveBooks.indexWhere(
      (currentBook) => currentBook.id == bookId,
    );

    if (sourceIndex < 0) {
      return;
    }

    if (sourceShelfId == targetShelfId) {
      final desiredIndex = targetIndex ?? sourceIndex;
      if (desiredIndex == sourceIndex || desiredIndex == sourceIndex + 1) {
        return;
      }
    }

    final updatedShelves = bookcase.shelves.map((currentShelf) {
      if (currentShelf.id == sourceShelf.id &&
          currentShelf.id == targetShelf.id) {
        final candidateBooks = sourceActiveBooks
            .where((currentBook) => currentBook.id != bookId)
            .toList();
        final insertIndex = _normalizedInsertIndex(
          sourceShelfId: sourceShelfId,
          targetShelfId: targetShelfId,
          sourceIndex: sourceIndex,
          targetIndex: targetIndex,
          targetLength: sourceActiveBooks.length,
        );
        final reorderedBooks = [...candidateBooks];
        reorderedBooks.insert(insertIndex, book);
        final updatedBooks = reorderedBooks
            .asMap()
            .entries
            .map((entry) => entry.value.copyWith(position: entry.key))
            .toList();
        final deletedBooks = currentShelf.books.where(
          (currentBook) => currentBook.isDeleted,
        );
        return currentShelf.copyWith(
          books: [...updatedBooks, ...deletedBooks],
          updatedAt: timestamp,
          lastModifiedBy: 'local-user',
        );
      }

      if (currentShelf.id == sourceShelf.id) {
        final remainingActiveBooks = sourceActiveBooks
            .where((currentBook) => currentBook.id != bookId)
            .toList()
            .asMap()
            .entries
            .map((entry) => entry.value.copyWith(position: entry.key))
            .toList();
        final deletedBooks = currentShelf.books.where((currentBook) => currentBook.isDeleted);
        return currentShelf.copyWith(
          books: [
            ...remainingActiveBooks,
            ...deletedBooks,
          ],
          updatedAt: timestamp,
          lastModifiedBy: 'local-user',
        );
      }

      if (currentShelf.id == targetShelf.id) {
        final targetActiveBooks = [...targetShelf.activeBooks]
          ..sort((left, right) => left.position.compareTo(right.position));
        final insertIndex = _normalizedInsertIndex(
          sourceShelfId: sourceShelfId,
          targetShelfId: targetShelfId,
          sourceIndex: sourceIndex,
          targetIndex: targetIndex,
          targetLength: targetActiveBooks.length,
        );
        final candidateBooks = sourceShelfId == targetShelfId
            ? targetActiveBooks
                  .where((currentBook) => currentBook.id != bookId)
                  .toList()
            : targetActiveBooks;
        final reorderedBooks = [...candidateBooks];
        reorderedBooks.insert(insertIndex, book);
        final updatedTargetBooks = reorderedBooks
            .asMap()
            .entries
            .map((entry) => entry.value.copyWith(position: entry.key))
            .toList();
        final deletedBooks = currentShelf.books.where((currentBook) => currentBook.isDeleted);
        return currentShelf.copyWith(
          books: [
            ...updatedTargetBooks,
            ...deletedBooks,
          ],
          updatedAt: timestamp,
          lastModifiedBy: 'local-user',
        );
      }

      return currentShelf;
    }).toList();

    await _saveBookcase(
      libraryData,
      bookcase.copyWith(
        shelves: updatedShelves,
      ),
    );
  }

  int _normalizedInsertIndex({
    required String sourceShelfId,
    required String targetShelfId,
    required int sourceIndex,
    required int? targetIndex,
    required int targetLength,
  }) {
    final rawIndex = targetIndex ?? targetLength;
    if (sourceShelfId != targetShelfId) {
      return rawIndex.clamp(0, targetLength);
    }

    final adjustedLength = targetLength - 1;
    var adjustedIndex = rawIndex;
    if (rawIndex > sourceIndex) {
      adjustedIndex = rawIndex - 1;
    }

    return adjustedIndex.clamp(0, adjustedLength);
  }

  int _nextShelfPosition(Bookcase bookcase) {
    if (bookcase.shelves.isEmpty) {
      return 0;
    }

    return bookcase.shelves
            .map((shelf) => shelf.position)
            .reduce((left, right) => left > right ? left : right) +
        1;
  }

  int _nextBookPosition(LibraryShelf shelf) {
    if (shelf.books.isEmpty) {
      return 0;
    }

    return shelf.books
            .map((book) => book.position)
            .reduce((left, right) => left > right ? left : right) +
        1;
  }

  Future<void> _saveBookcase(
    LibraryData libraryData,
    Bookcase updatedBookcase,
  ) async {
    final updatedLibrary = libraryData.copyWith(
      bookcases: libraryData.bookcases
          .map(
            (bookcase) => bookcase.id == updatedBookcase.id
                ? updatedBookcase
                : bookcase,
          )
          .toList(),
    );

    await widget.repository.saveLibrary(updatedLibrary);
    await _reloadLibrary();
  }

  Bookcase? _findBookcase(LibraryData libraryData) {
    for (final bookcase in libraryData.activeBookcases) {
      if (bookcase.id == widget.bookcaseId) {
        return bookcase;
      }
    }

    return null;
  }

  String _generateId(String prefix) {
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}';
  }

  DateTime _now() {
    return DateTime.now().toUtc();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LibraryData>(
      future: _libraryFuture,
      builder: (context, snapshot) {
        final libraryData = snapshot.data ?? LibraryData.empty();
        final bookcase = _findBookcase(libraryData);

        if (bookcase == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Bookcase')),
            body: const Center(
              child: Text('Bookcase não encontrada.'),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(bookcase.name),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _addShelf,
            icon: const Icon(Icons.view_stream),
            label: const Text('Adicionar shelf'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Wrap(
                runSpacing: 12,
                spacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${bookcase.activeShelves.length} shelves',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  SegmentedButton<BookcaseDetailViewMode>(
                    segments: const [
                      ButtonSegment(
                        value: BookcaseDetailViewMode.list,
                        label: Text('List'),
                        icon: Icon(Icons.view_list),
                      ),
                      ButtonSegment(
                        value: BookcaseDetailViewMode.cover,
                        label: Text('Cover'),
                        icon: Icon(Icons.photo_library_outlined),
                      ),
                      ButtonSegment(
                        value: BookcaseDetailViewMode.spine,
                        label: Text('Spine'),
                        icon: Icon(Icons.view_week_outlined),
                      ),
                    ],
                    selected: {_viewMode},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _viewMode = selection.first;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _viewMode == BookcaseDetailViewMode.list
                    ? 'Gerir shelves e começar a organizar livros.'
                    : 'Navegar pelos livros shelf a shelf.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),
              if (bookcase.activeShelves.isEmpty)
                const _EmptyBookcaseState(),
              for (var index = 0; index < bookcase.activeShelves.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _ShelfCard(
                    shelfNumber: index + 1,
                    shelf: bookcase.activeShelves[index],
                    viewMode: _viewMode,
                    isDraggingBook: _isDraggingBook,
                    currentDragSourceShelfId: _dragSourceShelfId,
                    currentDraggedBookId: _draggedBookId,
                    canMoveUp: index > 0,
                    canMoveDown: index < bookcase.activeShelves.length - 1,
                    onAddBook: () =>
                        _addBook(bookcase, bookcase.activeShelves[index]),
                    onDeleteShelf: () =>
                        _deleteShelf(bookcase.activeShelves[index], index + 1),
                    onMoveShelfUp: () => _moveShelf(
                      shelf: bookcase.activeShelves[index],
                      direction: -1,
                    ),
                    onMoveShelfDown: () => _moveShelf(
                      shelf: bookcase.activeShelves[index],
                      direction: 1,
                    ),
                    onEditBook: (book) => _editBook(
                      bookcase,
                      bookcase.activeShelves[index],
                      book,
                    ),
                    onDeleteBook: (book) =>
                        _deleteBook(bookcase.activeShelves[index], book),
                    onMoveBookUp: (book) => _moveBook(
                      shelf: bookcase.activeShelves[index],
                      book: book,
                      direction: -1,
                    ),
                    onMoveBookDown: (book) => _moveBook(
                      shelf: bookcase.activeShelves[index],
                      book: book,
                      direction: 1,
                    ),
                    onBookDragStarted: (payload) {
                      setState(() {
                        _isDraggingBook = true;
                        _dragSourceShelfId = payload.sourceShelfId;
                        _draggedBookId = payload.bookId;
                      });
                    },
                    onBookDragEnded: () {
                      setState(() {
                        _isDraggingBook = false;
                        _dragSourceShelfId = null;
                        _draggedBookId = null;
                      });
                    },
                    onInsertDroppedBook: (payload, targetIndex) =>
                        _moveBookToShelf(
                          sourceShelfId: payload.sourceShelfId,
                          targetShelfId: bookcase.activeShelves[index].id,
                          bookId: payload.bookId,
                          targetIndex: targetIndex,
                        ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ShelfCard extends StatelessWidget {
  const _ShelfCard({
    required this.shelfNumber,
    required this.shelf,
    required this.viewMode,
    required this.isDraggingBook,
    required this.currentDragSourceShelfId,
    required this.currentDraggedBookId,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onAddBook,
    required this.onDeleteShelf,
    required this.onMoveShelfUp,
    required this.onMoveShelfDown,
    required this.onEditBook,
    required this.onDeleteBook,
    required this.onMoveBookUp,
    required this.onMoveBookDown,
    required this.onBookDragStarted,
    required this.onBookDragEnded,
    required this.onInsertDroppedBook,
  });

  final int shelfNumber;
  final LibraryShelf shelf;
  final BookcaseDetailViewMode viewMode;
  final bool isDraggingBook;
  final String? currentDragSourceShelfId;
  final String? currentDraggedBookId;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onAddBook;
  final VoidCallback onDeleteShelf;
  final VoidCallback onMoveShelfUp;
  final VoidCallback onMoveShelfDown;
  final ValueChanged<Book> onEditBook;
  final ValueChanged<Book> onDeleteBook;
  final ValueChanged<Book> onMoveBookUp;
  final ValueChanged<Book> onMoveBookDown;
  final ValueChanged<_DraggedBookPayload> onBookDragStarted;
  final VoidCallback onBookDragEnded;
  final Future<void> Function(_DraggedBookPayload payload, int targetIndex)
  onInsertDroppedBook;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ShelfHeaderActionsScope(
              canMoveUp: canMoveUp,
              canMoveDown: canMoveDown,
              onMoveUp: onMoveShelfUp,
              onMoveDown: onMoveShelfDown,
              onDelete: onDeleteShelf,
              childBuilder: (context, actions) => Row(
                children: [
                  Expanded(
                    child: Text(
                      'Shelf $shelfNumber',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  actions,
                ],
              ),
            ),
            const SizedBox(height: 12),
            switch (viewMode) {
              BookcaseDetailViewMode.list => _ShelfBookList(
                  shelf: shelf,
                  isDraggingBook: isDraggingBook,
                  currentDragSourceShelfId: currentDragSourceShelfId,
                  currentDraggedBookId: currentDraggedBookId,
                  onEditBook: onEditBook,
                  onDeleteBook: onDeleteBook,
                  onMoveBookUp: onMoveBookUp,
                  onMoveBookDown: onMoveBookDown,
                  onBookDragStarted: onBookDragStarted,
                  onBookDragEnded: onBookDragEnded,
                  onInsertDroppedBook: onInsertDroppedBook,
                ),
              BookcaseDetailViewMode.cover => _ShelfVisualBooksRow(
                  shelf: shelf,
                  books: shelf.activeBooks,
                  isDraggingBook: isDraggingBook,
                  currentDragSourceShelfId: currentDragSourceShelfId,
                  currentDraggedBookId: currentDraggedBookId,
                  onBookDragStarted: onBookDragStarted,
                  onBookDragEnded: onBookDragEnded,
                  onInsertDroppedBook: onInsertDroppedBook,
                  emptyLabel: 'Ainda não existem livros nesta shelf.',
                  itemBuilder: (book) => _VisualBookCoverTile(
                    book: book,
                    sourceShelfId: shelf.id,
                    onTap: () => onEditBook(book),
                    onDragStarted: onBookDragStarted,
                    onDragEnded: onBookDragEnded,
                  ),
                ),
              BookcaseDetailViewMode.spine => _ShelfVisualBooksRow(
                  shelf: shelf,
                  books: shelf.activeBooks,
                  isDraggingBook: isDraggingBook,
                  currentDragSourceShelfId: currentDragSourceShelfId,
                  currentDraggedBookId: currentDraggedBookId,
                  onBookDragStarted: onBookDragStarted,
                  onBookDragEnded: onBookDragEnded,
                  onInsertDroppedBook: onInsertDroppedBook,
                  emptyLabel: 'Ainda não existem livros nesta shelf.',
                  itemBuilder: (book) => _VisualBookSpineTile(
                    book: book,
                    sourceShelfId: shelf.id,
                    onTap: () => onEditBook(book),
                    onDragStarted: onBookDragStarted,
                    onDragEnded: onBookDragEnded,
                  ),
                ),
            },
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAddBook,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar livro'),
            ),
          ],
        ),
      ),
    );
  }

}

class _ShelfBookList extends StatelessWidget {
  const _ShelfBookList({
    required this.shelf,
    required this.isDraggingBook,
    required this.currentDragSourceShelfId,
    required this.currentDraggedBookId,
    required this.onEditBook,
    required this.onDeleteBook,
    required this.onMoveBookUp,
    required this.onMoveBookDown,
    required this.onBookDragStarted,
    required this.onBookDragEnded,
    required this.onInsertDroppedBook,
  });

  final LibraryShelf shelf;
  final bool isDraggingBook;
  final String? currentDragSourceShelfId;
  final String? currentDraggedBookId;
  final ValueChanged<Book> onEditBook;
  final ValueChanged<Book> onDeleteBook;
  final ValueChanged<Book> onMoveBookUp;
  final ValueChanged<Book> onMoveBookDown;
  final ValueChanged<_DraggedBookPayload> onBookDragStarted;
  final VoidCallback onBookDragEnded;
  final Future<void> Function(_DraggedBookPayload payload, int targetIndex)
      onInsertDroppedBook;

  @override
  Widget build(BuildContext context) {
    final draggedIndex = currentDragSourceShelfId == shelf.id
        ? shelf.activeBooks.indexWhere((book) => book.id == currentDraggedBookId)
        : -1;
    final showTopDropZone =
        shelf.activeBooks.isEmpty ||
        currentDragSourceShelfId != shelf.id ||
        draggedIndex != 0;
    final showBottomDropZone =
        shelf.activeBooks.isEmpty ||
        currentDragSourceShelfId != shelf.id ||
        draggedIndex != shelf.activeBooks.length - 1;

    if (shelf.activeBooks.isEmpty) {
      return _BookDropZone(
        visible: isDraggingBook,
        canAccept: true,
        targetShelfId: shelf.id,
        targetIndex: 0,
        onAccept: onInsertDroppedBook,
      );
    }

    return Column(
      children: [
        if (showTopDropZone)
          _BookDropZone(
            visible: isDraggingBook,
            targetShelfId: shelf.id,
            targetIndex: 0,
            canAccept: currentDragSourceShelfId != shelf.id || draggedIndex != 0,
            onAccept: onInsertDroppedBook,
          ),
        for (var index = 0; index < shelf.activeBooks.length; index++) ...[
          if (index > 0 && !_isNoOpDropZone(index, draggedIndex))
            _BookDropZone(
              visible: isDraggingBook,
              targetShelfId: shelf.id,
              targetIndex: index,
              canAccept: !_isNoOpDropZone(index, draggedIndex),
              onAccept: onInsertDroppedBook,
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _BookTile(
              book: shelf.activeBooks[index],
              sourceShelfId: shelf.id,
              canMoveUp: index > 0,
              canMoveDown: index < shelf.activeBooks.length - 1,
              onEdit: () => onEditBook(shelf.activeBooks[index]),
              onDelete: () => onDeleteBook(shelf.activeBooks[index]),
              onMoveUp: () => onMoveBookUp(shelf.activeBooks[index]),
              onMoveDown: () => onMoveBookDown(shelf.activeBooks[index]),
              onDragStarted: onBookDragStarted,
              onDragEnded: onBookDragEnded,
            ),
          ),
        ],
        if (showBottomDropZone)
          _BookDropZone(
            visible: isDraggingBook,
            targetShelfId: shelf.id,
            targetIndex: shelf.activeBooks.length,
            canAccept: currentDragSourceShelfId != shelf.id ||
                draggedIndex != shelf.activeBooks.length - 1,
            onAccept: onInsertDroppedBook,
          ),
      ],
    );
  }

  bool _isNoOpDropZone(int targetIndex, int draggedIndex) {
    if (draggedIndex < 0) {
      return false;
    }

    return targetIndex == draggedIndex || targetIndex == draggedIndex + 1;
  }
}

class _ShelfVisualBooksRow extends StatelessWidget {
  const _ShelfVisualBooksRow({
    required this.shelf,
    required this.books,
    required this.isDraggingBook,
    required this.currentDragSourceShelfId,
    required this.currentDraggedBookId,
    required this.onBookDragStarted,
    required this.onBookDragEnded,
    required this.onInsertDroppedBook,
    required this.emptyLabel,
    required this.itemBuilder,
  });

  final LibraryShelf shelf;
  final List<Book> books;
  final bool isDraggingBook;
  final String? currentDragSourceShelfId;
  final String? currentDraggedBookId;
  final ValueChanged<_DraggedBookPayload> onBookDragStarted;
  final VoidCallback onBookDragEnded;
  final Future<void> Function(_DraggedBookPayload payload, int targetIndex)
      onInsertDroppedBook;
  final String emptyLabel;
  final Widget Function(Book book) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final draggedIndex = currentDragSourceShelfId == shelf.id
        ? books.indexWhere((book) => book.id == currentDraggedBookId)
        : -1;
    final showLeadingDropZone =
        books.isEmpty ||
        currentDragSourceShelfId != shelf.id ||
        draggedIndex != 0;
    final showTrailingDropZone =
        books.isEmpty ||
        currentDragSourceShelfId != shelf.id ||
        draggedIndex != books.length - 1;

    if (books.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            emptyLabel,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          _HorizontalBookDropZone(
            visible: isDraggingBook,
            canAccept: true,
            targetIndex: 0,
            onAccept: onInsertDroppedBook,
          ),
        ],
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (showLeadingDropZone)
            _HorizontalBookDropZone(
              visible: isDraggingBook,
              targetIndex: 0,
              canAccept:
                  currentDragSourceShelfId != shelf.id || draggedIndex != 0,
              onAccept: onInsertDroppedBook,
            ),
          for (var index = 0; index < books.length; index++) ...[
            if (index > 0 && !_isNoOpDropZone(index, draggedIndex))
              _HorizontalBookDropZone(
                visible: isDraggingBook,
                targetIndex: index,
                canAccept: !_isNoOpDropZone(index, draggedIndex),
                onAccept: onInsertDroppedBook,
              ),
            itemBuilder(books[index]),
            if (index < books.length - 1) const SizedBox(width: 12),
          ],
          if (showTrailingDropZone)
            _HorizontalBookDropZone(
              visible: isDraggingBook,
              targetIndex: books.length,
              canAccept: currentDragSourceShelfId != shelf.id ||
                  draggedIndex != books.length - 1,
              onAccept: onInsertDroppedBook,
            ),
        ],
      ),
    );
  }

  bool _isNoOpDropZone(int targetIndex, int draggedIndex) {
    if (draggedIndex < 0) {
      return false;
    }

    return targetIndex == draggedIndex || targetIndex == draggedIndex + 1;
  }
}

class _ShelfHeaderActionsScope extends StatefulWidget {
  const _ShelfHeaderActionsScope({
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDelete,
    required this.childBuilder,
  });

  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDelete;
  final Widget Function(BuildContext context, Widget actions) childBuilder;

  @override
  State<_ShelfHeaderActionsScope> createState() => _ShelfHeaderActionsScopeState();
}

class _ShelfHeaderActionsScopeState extends State<_ShelfHeaderActionsScope> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final isTouch = switch (Theme.of(context).platform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };
    final showReorderButtons = isTouch || _hovered || _focused;

    return FocusableActionDetector(
      onShowFocusHighlight: (value) {
        setState(() {
          _focused = value;
        });
      },
      child: MouseRegion(
        onEnter: (_) {
          setState(() {
            _hovered = true;
          });
        },
        onExit: (_) {
          setState(() {
            _hovered = false;
          });
        },
        child: widget.childBuilder(
          context,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedOpacity(
                opacity: showReorderButtons ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: IgnorePointer(
                  ignoring: !showReorderButtons,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Mover shelf para cima',
                        onPressed: widget.canMoveUp ? widget.onMoveUp : null,
                        icon: const Icon(Icons.keyboard_arrow_up),
                      ),
                      IconButton(
                        tooltip: 'Mover shelf para baixo',
                        onPressed: widget.canMoveDown ? widget.onMoveDown : null,
                        icon: const Icon(Icons.keyboard_arrow_down),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Apagar shelf',
                onPressed: widget.onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookTile extends StatelessWidget {
  const _BookTile({
    required this.book,
    required this.sourceShelfId,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onEdit,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDragStarted,
    required this.onDragEnded,
  });

  final Book book;
  final String sourceShelfId;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final ValueChanged<_DraggedBookPayload> onDragStarted;
  final VoidCallback onDragEnded;

  @override
  Widget build(BuildContext context) {
    final subtitle = book.notes == null || book.notes!.isEmpty
        ? book.author
        : '${book.author} · ${book.notes}';

    return _BookTileActionsScope(
      dragPayload: _DraggedBookPayload(
        bookId: book.id,
        sourceShelfId: sourceShelfId,
        title: book.title,
      ),
      canMoveUp: canMoveUp,
      canMoveDown: canMoveDown,
      onMoveUp: onMoveUp,
      onMoveDown: onMoveDown,
      onEdit: onEdit,
      onDelete: onDelete,
      onDragStarted: onDragStarted,
      onDragEnded: onDragEnded,
      childBuilder: (context, actions) {
        return InkWell(
          onTap: onEdit,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BookCoverPlaceholder(title: book.title),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(subtitle),
                      ],
                    ),
                  ),
                ),
                actions,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BookTileActionsScope extends StatefulWidget {
  const _BookTileActionsScope({
    required this.dragPayload,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onDelete,
    required this.onDragStarted,
    required this.onDragEnded,
    required this.childBuilder,
  });

  final _DraggedBookPayload dragPayload;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<_DraggedBookPayload> onDragStarted;
  final VoidCallback onDragEnded;
  final Widget Function(BuildContext context, Widget actions) childBuilder;

  @override
  State<_BookTileActionsScope> createState() => _BookTileActionsScopeState();
}

class _BookTileActionsScopeState extends State<_BookTileActionsScope> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final isTouch = switch (Theme.of(context).platform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };
    final showMoveButtons = isTouch || _hovered || _focused;
    final child = widget.childBuilder(
      context,
      _BookActions(
        showMoveButtons: showMoveButtons,
        canMoveUp: widget.canMoveUp,
        canMoveDown: widget.canMoveDown,
        onMoveUp: widget.onMoveUp,
        onMoveDown: widget.onMoveDown,
        onEdit: widget.onEdit,
        onDelete: widget.onDelete,
      ),
    );

    return LongPressDraggable<_DraggedBookPayload>(
      data: widget.dragPayload,
      delay: const Duration(milliseconds: 500),
      onDragStarted: () => widget.onDragStarted(widget.dragPayload),
      onDragEnd: (_) => widget.onDragEnded(),
      onDraggableCanceled: (_, _) => widget.onDragEnded(),
      onDragCompleted: () => widget.onDragEnded(),
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.brown.shade200,
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26)],
          ),
          child: Text(
            widget.dragPayload.title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: child),
      child: FocusableActionDetector(
        onShowFocusHighlight: (value) {
          setState(() {
            _focused = value;
          });
        },
        child: MouseRegion(
          onEnter: (_) {
            setState(() {
              _hovered = true;
            });
          },
          onExit: (_) {
            setState(() {
              _hovered = false;
            });
          },
          child: child,
        ),
      ),
    );
  }
}

class _BookActions extends StatelessWidget {
  const _BookActions({
    required this.showMoveButtons,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onDelete,
  });

  final bool showMoveButtons;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedOpacity(
          opacity: showMoveButtons ? 1 : 0,
          duration: const Duration(milliseconds: 150),
          child: IgnorePointer(
            ignoring: !showMoveButtons,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Mover para cima',
                  onPressed: canMoveUp ? onMoveUp : null,
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
                IconButton(
                  tooltip: 'Mover para baixo',
                  onPressed: canMoveDown ? onMoveDown : null,
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
              ],
            ),
          ),
        ),
        PopupMenuButton<_BookMenuAction>(
          onSelected: (action) {
            switch (action) {
              case _BookMenuAction.edit:
                onEdit();
                break;
              case _BookMenuAction.delete:
                onDelete();
                break;
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: _BookMenuAction.edit,
              child: Text('Editar'),
            ),
            PopupMenuItem(
              value: _BookMenuAction.delete,
              child: Text('Apagar'),
            ),
          ],
        ),
      ],
    );
  }
}

class _VisualBookCoverTile extends StatelessWidget {
  const _VisualBookCoverTile({
    required this.book,
    required this.sourceShelfId,
    required this.onTap,
    required this.onDragStarted,
    required this.onDragEnded,
  });

  final Book book;
  final String sourceShelfId;
  final VoidCallback onTap;
  final ValueChanged<_DraggedBookPayload> onDragStarted;
  final VoidCallback onDragEnded;

  @override
  Widget build(BuildContext context) {
    return _VisualBookDragTile(
      dragPayload: _DraggedBookPayload(
        bookId: book.id,
        sourceShelfId: sourceShelfId,
        title: book.title,
      ),
      onTap: onTap,
      onDragStarted: onDragStarted,
      onDragEnded: onDragEnded,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BookCoverPlaceholder(title: book.title),
            const SizedBox(height: 8),
            SizedBox(
              width: 72,
              child: Text(
                book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisualBookSpineTile extends StatelessWidget {
  const _VisualBookSpineTile({
    required this.book,
    required this.sourceShelfId,
    required this.onTap,
    required this.onDragStarted,
    required this.onDragEnded,
  });

  final Book book;
  final String sourceShelfId;
  final VoidCallback onTap;
  final ValueChanged<_DraggedBookPayload> onDragStarted;
  final VoidCallback onDragEnded;

  @override
  Widget build(BuildContext context) {
    return _VisualBookDragTile(
      dragPayload: _DraggedBookPayload(
        bookId: book.id,
        sourceShelfId: sourceShelfId,
        title: book.title,
      ),
      onTap: onTap,
      onDragStarted: onDragStarted,
      onDragEnded: onDragEnded,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _BookSpinePlaceholder(title: book.title),
      ),
    );
  }
}

class _VisualBookDragTile extends StatelessWidget {
  const _VisualBookDragTile({
    required this.dragPayload,
    required this.onTap,
    required this.onDragStarted,
    required this.onDragEnded,
    required this.child,
  });

  final _DraggedBookPayload dragPayload;
  final VoidCallback onTap;
  final ValueChanged<_DraggedBookPayload> onDragStarted;
  final VoidCallback onDragEnded;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LongPressDraggable<_DraggedBookPayload>(
      data: dragPayload,
      delay: const Duration(milliseconds: 500),
      onDragStarted: () => onDragStarted(dragPayload),
      onDragEnd: (_) => onDragEnded(),
      onDraggableCanceled: (_, _) => onDragEnded(),
      onDragCompleted: () => onDragEnded(),
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.brown.shade200,
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26)],
          ),
          child: Text(
            dragPayload.title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: child),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: child,
      ),
    );
  }
}

class _DraggedBookPayload {
  const _DraggedBookPayload({
    required this.bookId,
    required this.sourceShelfId,
    required this.title,
  });

  final String bookId;
  final String sourceShelfId;
  final String title;
}

class _BookDropZone extends StatelessWidget {
  const _BookDropZone({
    required this.visible,
    required this.canAccept,
    required this.targetShelfId,
    required this.targetIndex,
    required this.onAccept,
  });

  final bool visible;
  final bool canAccept;
  final String targetShelfId;
  final int targetIndex;
  final Future<void> Function(_DraggedBookPayload payload, int targetIndex)
  onAccept;

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return const SizedBox.shrink();
    }

    return DragTarget<_DraggedBookPayload>(
      onWillAcceptWithDetails: (details) => canAccept,
      onAcceptWithDetails: (details) async {
        await onAccept(details.data, targetIndex);
      },
      builder: (context, candidateData, rejectedData) {
        final isActive = candidateData.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: isActive ? 72 : 10,
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            color: isActive
                ? Colors.blue.shade100
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? Colors.blue.shade300 : Colors.transparent,
            ),
          ),
        );
      },
    );
  }
}

class _HorizontalBookDropZone extends StatelessWidget {
  const _HorizontalBookDropZone({
    required this.visible,
    required this.canAccept,
    required this.targetIndex,
    required this.onAccept,
  });

  final bool visible;
  final bool canAccept;
  final int targetIndex;
  final Future<void> Function(_DraggedBookPayload payload, int targetIndex)
      onAccept;

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return const SizedBox.shrink();
    }

    return DragTarget<_DraggedBookPayload>(
      onWillAcceptWithDetails: (details) => canAccept,
      onAcceptWithDetails: (details) async {
        await onAccept(details.data, targetIndex);
      },
      builder: (context, candidateData, rejectedData) {
        final isActive = candidateData.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: isActive ? 56 : 10,
          height: 112,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isActive ? Colors.blue.shade100 : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? Colors.blue.shade300 : Colors.transparent,
            ),
          ),
        );
      },
    );
  }
}

class _BookCoverPlaceholder extends StatelessWidget {
  const _BookCoverPlaceholder({
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 64,
      decoration: BoxDecoration(
        color: Colors.brown.shade200,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Text(
          _initials(title),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _BookSpinePlaceholder extends StatelessWidget {
  const _BookSpinePlaceholder({
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 96,
      decoration: BoxDecoration(
        color: Colors.brown.shade400,
        borderRadius: BorderRadius.circular(6),
      ),
      alignment: Alignment.center,
      child: RotatedBox(
        quarterTurns: 3,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

String _initials(String title) {
  final parts = title.trim().split(RegExp(r'\s+'));
  return parts.take(2).map((part) => part[0]).join().toUpperCase();
}

class _EmptyBookcaseState extends StatelessWidget {
  const _EmptyBookcaseState();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('Ainda não existem shelves nesta bookcase.'),
            SizedBox(height: 8),
            Text('Usa o botão para adicionar a primeira shelf.'),
          ],
        ),
      ),
    );
  }
}

class _BookDialog extends StatefulWidget {
  const _BookDialog({
    required this.title,
    required this.actionLabel,
    required this.shelves,
    required this.initialShelfId,
    this.initialBook,
  });

  final String title;
  final String actionLabel;
  final List<LibraryShelf> shelves;
  final String initialShelfId;
  final Book? initialBook;

  @override
  State<_BookDialog> createState() => _BookDialogState();
}

class _BookDialogState extends State<_BookDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _authorController;
  late final TextEditingController _notesController;
  late String _selectedShelfId;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialBook?.title);
    _authorController = TextEditingController(text: widget.initialBook?.author);
    _notesController = TextEditingController(text: widget.initialBook?.notes);
    _selectedShelfId = widget.initialShelfId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _authorController,
              decoration: const InputDecoration(labelText: 'Autor'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notas'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedShelfId,
              decoration: const InputDecoration(labelText: 'Shelf'),
              items: [
                for (var index = 0; index < widget.shelves.length; index++)
                  DropdownMenuItem(
                    value: widget.shelves[index].id,
                    child: Text('Shelf ${index + 1}'),
                  ),
              ],
              onChanged: (value) {
                if (value == null) {
                  return;
                }

                setState(() {
                  _selectedShelfId = value;
                });
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final title = _titleController.text.trim();
            final author = _authorController.text.trim();

            if (title.isEmpty || author.isEmpty) {
              return;
            }

            Navigator.of(context).pop(
              _BookFormResult(
                title: title,
                author: author,
                notes: _notesController.text.trim(),
                shelfId: _selectedShelfId,
              ),
            );
          },
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}

class _BookFormResult {
  const _BookFormResult({
    required this.title,
    required this.author,
    required this.notes,
    required this.shelfId,
  });

  final String title;
  final String author;
  final String notes;
  final String shelfId;
}

enum _BookMenuAction {
  edit,
  delete,
}
