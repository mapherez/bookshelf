import '../models/models.dart';
import 'library_repository.dart';

class LocalLibraryRepository implements LibraryRepository {
  const LocalLibraryRepository();

  @override
  Future<LibraryData> loadLibrary() async {
    return _sampleLibrary;
  }

  @override
  Future<void> saveLibrary(LibraryData libraryData) async {}
}

const LibraryData _sampleLibrary = LibraryData(
  bookcases: [
    Bookcase(
      id: 'bookcase-living-room',
      name: 'Sala',
      shelves: [
        LibraryShelf(
          id: 'shelf-living-room-1',
          books: [
            Book(
              id: 'book-dune',
              title: 'Dune',
              author: 'Frank Herbert',
            ),
            Book(
              id: 'book-foundation',
              title: 'Foundation',
              author: 'Isaac Asimov',
            ),
          ],
        ),
        LibraryShelf(
          id: 'shelf-living-room-2',
          books: [
            Book(
              id: 'book-sapiens',
              title: 'Sapiens',
              author: 'Yuval Noah Harari',
            ),
          ],
        ),
      ],
    ),
    Bookcase(
      id: 'bookcase-office',
      name: 'Escritório',
      shelves: [
        LibraryShelf(
          id: 'shelf-office-1',
          books: [
            Book(
              id: 'book-clean-code',
              title: 'Clean Code',
              author: 'Robert C. Martin',
            ),
          ],
        ),
      ],
    ),
  ],
);
