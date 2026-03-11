class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.updatedAt,
    this.coverPath,
    this.notes,
    this.lastModifiedBy,
    this.deletedAt,
  });

  final String id;
  final String title;
  final String author;
  final DateTime updatedAt;
  final String? coverPath;
  final String? notes;
  final String? lastModifiedBy;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  factory Book.fromJson(Map<String, dynamic> json) {
    return Book(
      id: json['id'] as String,
      title: json['title'] as String,
      author: json['author'] as String,
      updatedAt: _readDateTime(json['updatedAt']) ?? DateTime.now().toUtc(),
      coverPath: json['cover'] as String?,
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
      'updatedAt': updatedAt.toIso8601String(),
      'cover': coverPath,
      'notes': notes,
      'lastModifiedBy': lastModifiedBy,
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }

  Book copyWith({
    String? id,
    String? title,
    String? author,
    DateTime? updatedAt,
    String? coverPath,
    String? notes,
    String? lastModifiedBy,
    DateTime? deletedAt,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      updatedAt: updatedAt ?? this.updatedAt,
      coverPath: coverPath ?? this.coverPath,
      notes: notes ?? this.notes,
      lastModifiedBy: lastModifiedBy ?? this.lastModifiedBy,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
}

DateTime? _readDateTime(Object? value) {
  final raw = value as String?;
  return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
}
