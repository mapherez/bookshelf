import '../models/models.dart';

final DateTime _seedTimestamp = DateTime.utc(2026, 3, 11, 0, 0, 0);

final LibraryData sampleLibraryData = LibraryData(
  bookcases: [
    Bookcase(
      id: 'bookcase-living-room',
      name: 'Sala',
      updatedAt: _seedTimestamp,
      lastModifiedBy: 'seed',
      shelves: [
        LibraryShelf(
          id: 'shelf-living-room-1',
          updatedAt: _seedTimestamp,
          lastModifiedBy: 'seed',
          books: [
            Book(
              id: 'book-dune',
              title: 'Dune',
              author: 'Frank Herbert',
              updatedAt: _seedTimestamp,
              lastModifiedBy: 'seed',
            ),
            Book(
              id: 'book-foundation',
              title: 'Foundation',
              author: 'Isaac Asimov',
              updatedAt: _seedTimestamp,
              lastModifiedBy: 'seed',
            ),
          ],
        ),
        LibraryShelf(
          id: 'shelf-living-room-2',
          updatedAt: _seedTimestamp,
          lastModifiedBy: 'seed',
          books: [
            Book(
              id: 'book-sapiens',
              title: 'Sapiens',
              author: 'Yuval Noah Harari',
              updatedAt: _seedTimestamp,
              lastModifiedBy: 'seed',
            ),
          ],
        ),
      ],
    ),
    Bookcase(
      id: 'bookcase-office',
      name: 'Escritório',
      updatedAt: _seedTimestamp,
      lastModifiedBy: 'seed',
      shelves: [
        LibraryShelf(
          id: 'shelf-office-1',
          updatedAt: _seedTimestamp,
          lastModifiedBy: 'seed',
          books: [
            Book(
              id: 'book-clean-code',
              title: 'Clean Code',
              author: 'Robert C. Martin',
              updatedAt: _seedTimestamp,
              lastModifiedBy: 'seed',
            ),
          ],
        ),
      ],
    ),
  ],
);

final LibraryDocument sampleLibraryDocument = LibraryDocument(
  schemaVersion: 1,
  libraryData: sampleLibraryData,
  syncMetadata: SyncMetadata.initial(
    deviceId: 'seed-device',
    now: _seedTimestamp,
  ),
);
