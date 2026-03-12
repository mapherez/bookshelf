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
          position: 0,
          updatedAt: _seedTimestamp,
          lastModifiedBy: 'seed',
          books: [
            Book(
              id: 'book-dune',
              title: 'Dune',
              author: 'Frank Herbert',
              position: 0,
              updatedAt: _seedTimestamp,
              lastModifiedBy: 'seed',
            ),
            Book(
              id: 'book-foundation',
              title: 'Foundation',
              author: 'Isaac Asimov',
              position: 1,
              updatedAt: _seedTimestamp,
              lastModifiedBy: 'seed',
            ),
          ],
        ),
        LibraryShelf(
          id: 'shelf-living-room-2',
          position: 1,
          updatedAt: _seedTimestamp,
          lastModifiedBy: 'seed',
          books: [
            Book(
              id: 'book-sapiens',
              title: 'Sapiens',
              author: 'Yuval Noah Harari',
              position: 0,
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
          position: 0,
          updatedAt: _seedTimestamp,
          lastModifiedBy: 'seed',
          books: [
            Book(
              id: 'book-clean-code',
              title: 'Clean Code',
              author: 'Robert C. Martin',
              position: 0,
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
