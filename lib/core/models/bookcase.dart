import 'library_shelf.dart';

class Bookcase {
  const Bookcase({
    required this.id,
    required this.name,
    required this.shelves,
    required this.updatedAt,
    this.lastModifiedBy,
    this.deletedAt,
  });

  final String id;
  final String name;
  final List<LibraryShelf> shelves;
  final DateTime updatedAt;
  final String? lastModifiedBy;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
  List<LibraryShelf> get activeShelves =>
      shelves.where((shelf) => !shelf.isDeleted).toList()
        ..sort((left, right) => left.position.compareTo(right.position));
  int get totalActiveBooks =>
      activeShelves.fold<int>(0, (count, shelf) => count + shelf.activeBooks.length);

  factory Bookcase.fromJson(Map<String, dynamic> json) {
    final shelvesJson = json['shelves'] as List<dynamic>? ?? <dynamic>[];

    return Bookcase(
      id: json['id'] as String,
      name: json['name'] as String,
      shelves: shelvesJson.asMap().entries.map((entry) {
        return LibraryShelf.fromJson(
          entry.value as Map<String, dynamic>,
          fallbackPosition: entry.key,
        );
      }).toList(),
      updatedAt: _readDateTime(json['updatedAt']) ?? DateTime.now().toUtc(),
      lastModifiedBy: json['lastModifiedBy'] as String?,
      deletedAt: _readDateTime(json['deletedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'shelves': shelves.map((shelf) => shelf.toJson()).toList(),
      'updatedAt': updatedAt.toIso8601String(),
      'lastModifiedBy': lastModifiedBy,
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }

  Bookcase copyWith({
    String? id,
    String? name,
    List<LibraryShelf>? shelves,
    DateTime? updatedAt,
    String? lastModifiedBy,
    DateTime? deletedAt,
  }) {
    return Bookcase(
      id: id ?? this.id,
      name: name ?? this.name,
      shelves: shelves ?? this.shelves,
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
