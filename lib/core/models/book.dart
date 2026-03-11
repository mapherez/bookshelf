class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    this.coverPath,
    this.notes,
  });

  final String id;
  final String title;
  final String author;
  final String? coverPath;
  final String? notes;

  factory Book.fromJson(Map<String, dynamic> json) {
    return Book(
      id: json['id'] as String,
      title: json['title'] as String,
      author: json['author'] as String,
      coverPath: json['cover'] as String?,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'cover': coverPath,
      'notes': notes,
    };
  }

  Book copyWith({
    String? id,
    String? title,
    String? author,
    String? coverPath,
    String? notes,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      coverPath: coverPath ?? this.coverPath,
      notes: notes ?? this.notes,
    );
  }
}
