import 'bookcase.dart';

class LibraryData {
  const LibraryData({
    required this.bookcases,
  });

  final List<Bookcase> bookcases;

  List<Bookcase> get activeBookcases =>
      bookcases.where((bookcase) => !bookcase.isDeleted).toList();

  factory LibraryData.empty() {
    return const LibraryData(bookcases: []);
  }

  factory LibraryData.fromJson(Map<String, dynamic> json) {
    final bookcasesJson = json['bookcases'] as List<dynamic>? ?? <dynamic>[];

    return LibraryData(
      bookcases: bookcasesJson
          .map(
            (bookcaseJson) => Bookcase.fromJson(
              bookcaseJson as Map<String, dynamic>,
            ),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'bookcases': bookcases.map((bookcase) => bookcase.toJson()).toList(),
    };
  }

  LibraryData copyWith({
    List<Bookcase>? bookcases,
  }) {
    return LibraryData(
      bookcases: bookcases ?? this.bookcases,
    );
  }
}
