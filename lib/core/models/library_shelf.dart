import 'book.dart';

class LibraryShelf {
  const LibraryShelf({
    required this.id,
    required this.books,
    required this.position,
    required this.updatedAt,
    this.lastModifiedBy,
    this.deletedAt,
  });

  final String id;
  final List<Book> books;
  final int position;
  final DateTime updatedAt;
  final String? lastModifiedBy;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
  List<Book> get activeBooks => books
      .where((book) => !book.isDeleted)
      .toList()
    ..sort((left, right) => left.position.compareTo(right.position));

  factory LibraryShelf.fromJson(
    Map<String, dynamic> json, {
    required int fallbackPosition,
  }) {
    final booksJson = json['books'] as List<dynamic>? ?? <dynamic>[];

    return LibraryShelf(
      id: json['id'] as String,
      books: booksJson.asMap().entries.map((entry) {
        return Book.fromJson(
          entry.value as Map<String, dynamic>,
          fallbackPosition: entry.key,
        );
      }).toList(),
      position: (json['position'] as num?)?.toInt() ?? fallbackPosition,
      updatedAt: _readDateTime(json['updatedAt']) ?? DateTime.now().toUtc(),
      lastModifiedBy: json['lastModifiedBy'] as String?,
      deletedAt: _readDateTime(json['deletedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'books': books.map((book) => book.toJson()).toList(),
      'position': position,
      'updatedAt': updatedAt.toIso8601String(),
      'lastModifiedBy': lastModifiedBy,
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }

  LibraryShelf copyWith({
    String? id,
    List<Book>? books,
    int? position,
    DateTime? updatedAt,
    String? lastModifiedBy,
    DateTime? deletedAt,
  }) {
    return LibraryShelf(
      id: id ?? this.id,
      books: books ?? this.books,
      position: position ?? this.position,
      updatedAt: updatedAt ?? this.updatedAt,
      lastModifiedBy: lastModifiedBy ?? this.lastModifiedBy,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
}

DateTime? _readDateTime(Object? value) {
  final raw = value as String?;
  return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
}
