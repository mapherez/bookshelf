class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.position,
    required this.updatedAt,
    this.isbn,
    this.coverAssetId,
    this.notes,
    this.lastModifiedBy,
    this.deletedAt,
  });

  final String id;
  final String title;
  final String author;
  final int position;
  final DateTime updatedAt;
  final String? isbn;
  final String? coverAssetId;
  final String? notes;
  final String? lastModifiedBy;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  factory Book.fromJson(
    Map<String, dynamic> json, {
    required int fallbackPosition,
  }) {
    return Book(
      id: json['id'] as String,
      title: json['title'] as String,
      author: json['author'] as String,
      position: (json['position'] as num?)?.toInt() ?? fallbackPosition,
      updatedAt: _readDateTime(json['updatedAt']) ?? DateTime.now().toUtc(),
      isbn: json['isbn'] as String?,
      coverAssetId:
          json['coverAssetId'] as String? ?? json['cover'] as String?,
      notes: json['notes'] as String?,
      lastModifiedBy: json['lastModifiedBy'] as String?,
      deletedAt: _readDateTime(json['deletedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'position': position,
      'updatedAt': updatedAt.toIso8601String(),
      'isbn': isbn,
      'coverAssetId': coverAssetId,
      'notes': notes,
      'lastModifiedBy': lastModifiedBy,
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }

  Book copyWith({
    String? id,
    String? title,
    String? author,
    int? position,
    DateTime? updatedAt,
    Object? isbn = _unset,
    Object? coverAssetId = _unset,
    Object? notes = _unset,
    Object? lastModifiedBy = _unset,
    Object? deletedAt = _unset,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      position: position ?? this.position,
      updatedAt: updatedAt ?? this.updatedAt,
      isbn: identical(isbn, _unset) ? this.isbn : isbn as String?,
      coverAssetId: identical(coverAssetId, _unset)
          ? this.coverAssetId
          : coverAssetId as String?,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      lastModifiedBy: identical(lastModifiedBy, _unset)
          ? this.lastModifiedBy
          : lastModifiedBy as String?,
      deletedAt: identical(deletedAt, _unset)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}

const _unset = Object();

DateTime? _readDateTime(Object? value) {
  final raw = value as String?;
  return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
}
