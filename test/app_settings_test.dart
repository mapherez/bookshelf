import 'package:flutter_test/flutter_test.dart';

import 'package:bookshelf/core/models/models.dart';

void main() {
  test('AppSettings defaults to cover mode when displayMode is missing', () {
    final settings = AppSettings.fromJson({
      'schemaVersion': 1,
    });

    expect(settings.displayMode, LibraryDisplayMode.cover);
  });

  test('AppSettings serializes display mode by name', () {
    const settings = AppSettings(
      schemaVersion: 1,
      displayMode: LibraryDisplayMode.spine,
    );

    final json = settings.toJson();

    expect(json['displayMode'], 'spine');
  });
}
