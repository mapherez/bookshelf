import 'package:flutter_test/flutter_test.dart';

import 'package:bookshelf/core/models/models.dart';

void main() {
  test('Book reads legacy cover field as coverAssetId', () {
    final book = Book.fromJson({
      'id': 'book-1',
      'title': 'Dune',
      'author': 'Frank Herbert',
      'updatedAt': '2026-03-12T10:00:00.000Z',
      'cover': 'cover_legacy',
    }, fallbackPosition: 0);

    expect(book.coverAssetId, 'cover_legacy');
  });

  test('Book serializes coverAssetId to the new field', () {
    final book = Book(
      id: 'book-1',
      title: 'Dune',
      author: 'Frank Herbert',
      position: 0,
      updatedAt: DateTime.utc(2026, 3, 12, 10),
      coverAssetId: 'cover_new',
    );

    final json = book.toJson();

    expect(json['coverAssetId'], 'cover_new');
    expect(json.containsKey('cover'), isFalse);
  });
}
