import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../core/services/library_repository.dart';

class BookcaseDetailsScreen extends StatefulWidget {
  const BookcaseDetailsScreen({
    super.key,
    required this.repository,
    required this.bookcaseId,
    required this.displayMode,
  });

  final LibraryRepository repository;
  final String bookcaseId;
  final LibraryDisplayMode displayMode;

  @override
  State<BookcaseDetailsScreen> createState() => _BookcaseDetailsScreenState();
}

class _BookcaseDetailsScreenState extends State<BookcaseDetailsScreen> {
  late Future<LibraryData> _libraryFuture;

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
          updatedAt: _now(),
          lastModifiedBy: 'local-user',
        );
      }

      return currentShelf;
    }).toList();

    await _saveBookcase(
      libraryData,
      currentBookcase.copyWith(
        shelves: updatedShelves,
        updatedAt: _now(),
        lastModifiedBy: 'local-user',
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

    final updatedBook = book.copyWith(
      title: result.title,
      author: result.author,
      notes: result.notes,
      updatedAt: _now(),
      lastModifiedBy: 'local-user',
      deletedAt: null,
    );

    final updatedShelves = currentBookcase.shelves.map((currentShelf) {
      final withoutBook = currentShelf.books
          .where((currentBook) => currentBook.id != book.id)
          .toList();

      if (currentShelf.id == result.shelfId) {
        return currentShelf.copyWith(
          books: [
            ...withoutBook,
            updatedBook,
          ],
          updatedAt: _now(),
          lastModifiedBy: 'local-user',
        );
      }

      return currentShelf.copyWith(
        books: withoutBook,
        updatedAt: _now(),
        lastModifiedBy: 'local-user',
      );
    }).toList();

    await _saveBookcase(
      libraryData,
      currentBookcase.copyWith(
        shelves: updatedShelves,
        updatedAt: _now(),
        lastModifiedBy: 'local-user',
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
                  updatedAt: _now(),
                  lastModifiedBy: 'local-user',
                )
              : currentShelf,
        )
        .toList();

    await _saveBookcase(
      libraryData,
      bookcase.copyWith(
        shelves: updatedShelves,
        updatedAt: _now(),
        lastModifiedBy: 'local-user',
      ),
    );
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
              Text(
                '${bookcase.activeShelves.length} shelves',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Gerir shelves e começar a organizar livros.',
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
                    displayMode: widget.displayMode,
                    onAddBook: () =>
                        _addBook(bookcase, bookcase.activeShelves[index]),
                    onDeleteShelf: () =>
                        _deleteShelf(bookcase.activeShelves[index], index + 1),
                    onEditBook: (book) => _editBook(
                      bookcase,
                      bookcase.activeShelves[index],
                      book,
                    ),
                    onDeleteBook: (book) =>
                        _deleteBook(bookcase.activeShelves[index], book),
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
    required this.displayMode,
    required this.onAddBook,
    required this.onDeleteShelf,
    required this.onEditBook,
    required this.onDeleteBook,
  });

  final int shelfNumber;
  final LibraryShelf shelf;
  final LibraryDisplayMode displayMode;
  final VoidCallback onAddBook;
  final VoidCallback onDeleteShelf;
  final ValueChanged<Book> onEditBook;
  final ValueChanged<Book> onDeleteBook;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Shelf $shelfNumber',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: onDeleteShelf,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (shelf.activeBooks.isEmpty)
              const Text('Sem livros nesta shelf.')
            else
              for (final book in shelf.activeBooks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _BookTile(
                    book: book,
                    displayMode: displayMode,
                    onEdit: () => onEditBook(book),
                    onDelete: () => onDeleteBook(book),
                  ),
                ),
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

class _BookTile extends StatelessWidget {
  const _BookTile({
    required this.book,
    required this.displayMode,
    required this.onEdit,
    required this.onDelete,
  });

  final Book book;
  final LibraryDisplayMode displayMode;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final subtitle = book.notes == null || book.notes!.isEmpty
        ? book.author
        : '${book.author} · ${book.notes}';

    return switch (displayMode) {
      LibraryDisplayMode.cover => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: _BookCoverPlaceholder(title: book.title),
          title: Text(book.title),
          subtitle: Text(subtitle),
          trailing: _BookActions(onEdit: onEdit, onDelete: onDelete),
        ),
      LibraryDisplayMode.spine => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BookSpinePlaceholder(title: book.title),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(subtitle),
                  ],
                ),
              ),
            ),
            _BookActions(onEdit: onEdit, onDelete: onDelete),
          ],
        ),
    };
  }
}

class _BookActions extends StatelessWidget {
  const _BookActions({
    required this.onEdit,
    required this.onDelete,
  });

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_BookMenuAction>(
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
