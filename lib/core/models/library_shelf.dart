import 'book.dart';

class LibraryShelf {
  const LibraryShelf({
    required this.id,
    required this.books,
  });

  final String id;
  final List<Book> books;

  factory LibraryShelf.fromJson(Map<String, dynamic> json) {
    final booksJson = json['books'] as List<dynamic>? ?? <dynamic>[];

    return LibraryShelf(
      id: json['id'] as String,
      books: booksJson
          .map((bookJson) => Book.fromJson(bookJson as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'books': books.map((book) => book.toJson()).toList(),
    };
  }

  LibraryShelf copyWith({
    String? id,
    List<Book>? books,
  }) {
    return LibraryShelf(
      id: id ?? this.id,
      books: books ?? this.books,
    );
  }
}
