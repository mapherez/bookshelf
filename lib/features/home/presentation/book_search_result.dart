import '../../../core/models/models.dart';

class BookSearchResult {
  const BookSearchResult({
    required this.bookcase,
    required this.shelf,
    required this.shelfIndex,
    required this.book,
  });

  final Bookcase bookcase;
  final LibraryShelf shelf;
  final int shelfIndex;
  final Book book;

  String get locationLabel {
    return 'Shelf ${shelfIndex + 1} - ${bookcase.name}';
  }
}
