import 'library_shelf.dart';

class Bookcase {
  const Bookcase({
    required this.id,
    required this.name,
    required this.shelves,
  });

  final String id;
  final String name;
  final List<LibraryShelf> shelves;

  factory Bookcase.fromJson(Map<String, dynamic> json) {
    final shelvesJson = json['shelves'] as List<dynamic>? ?? <dynamic>[];

    return Bookcase(
      id: json['id'] as String,
      name: json['name'] as String,
      shelves: shelvesJson
          .map(
            (shelfJson) =>
                LibraryShelf.fromJson(shelfJson as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'shelves': shelves.map((shelf) => shelf.toJson()).toList(),
    };
  }

  Bookcase copyWith({
    String? id,
    String? name,
    List<LibraryShelf>? shelves,
  }) {
    return Bookcase(
      id: id ?? this.id,
      name: name ?? this.name,
      shelves: shelves ?? this.shelves,
    );
  }
}
