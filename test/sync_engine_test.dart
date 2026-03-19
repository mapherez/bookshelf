import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:bookshelf/core/models/models.dart';
import 'package:bookshelf/core/services/in_memory_app_settings_repository.dart';
import 'package:bookshelf/core/services/in_memory_cover_storage_service.dart';
import 'package:bookshelf/core/services/in_memory_fake_remote_store.dart';
import 'package:bookshelf/core/services/in_memory_library_repository.dart';
import 'package:bookshelf/core/services/library_seed_data.dart';
import 'package:bookshelf/core/services/sync_engine.dart';

void main() {
  group('SyncEngine', () {
    test('reports remote edit vs local delete conflict for a book', () async {
      final baseline = DateTime.utc(2026, 3, 11, 10, 0, 0);
      final localDocument = LibraryDocument(
        schemaVersion: 1,
        libraryData: _localDeleteDocument(baseline),
        syncMetadata: SyncMetadata(
          deviceId: 'local-device',
          lastLocalChangeAt: baseline.add(const Duration(minutes: 10)),
          lastSuccessfulSyncAt: baseline,
          syncStatus: SyncStatus.pending,
          pendingChanges: 1,
        ),
      );
      final remoteDocument = LibraryDocument(
        schemaVersion: 1,
        libraryData: _remoteEditDocument(baseline),
        syncMetadata: SyncMetadata(
          deviceId: 'remote-device',
          lastLocalChangeAt: baseline.add(const Duration(minutes: 12)),
          lastSuccessfulSyncAt: baseline,
          syncStatus: SyncStatus.pending,
          pendingChanges: 1,
        ),
      );

      final repository = InMemoryLibraryRepository(
        initialDocument: localDocument,
      );
      final remoteStore = InMemoryFakeRemoteStore(
        initialDocument: remoteDocument,
      );
      final engine = SyncEngine(
        localRepository: repository,
        remoteStore: remoteStore,
      );

      final report = await engine.checkSync();

      expect(report.hasConflicts, isTrue);
      expect(
        report.conflicts.any((conflict) => conflict.entityType == 'book'),
        isTrue,
      );
      expect(
        report.conflicts.any(
          (conflict) =>
              conflict.description.contains('Remote deleted') ||
              conflict.description.contains('Local deleted'),
        ),
        isTrue,
      );
    });

    test(
      'book content conflicts do not raise shelf or bookcase conflicts',
      () async {
        final baseline = DateTime.utc(2026, 3, 11, 10, 0, 0);
        final engine = SyncEngine(
          localRepository: InMemoryLibraryRepository(
            initialDocument: LibraryDocument(
              schemaVersion: 1,
              libraryData: _localBookContentEditDocument(baseline),
              syncMetadata: SyncMetadata(
                deviceId: 'local-device',
                lastLocalChangeAt: baseline.add(const Duration(minutes: 10)),
                lastSuccessfulSyncAt: baseline,
                syncStatus: SyncStatus.pending,
                pendingChanges: 1,
              ),
            ),
          ),
          remoteStore: InMemoryFakeRemoteStore(
            initialDocument: LibraryDocument(
              schemaVersion: 1,
              libraryData: _remoteBookContentEditDocument(baseline),
              syncMetadata: SyncMetadata(
                deviceId: 'remote-device',
                lastLocalChangeAt: baseline.add(const Duration(minutes: 12)),
                lastSuccessfulSyncAt: baseline,
                syncStatus: SyncStatus.pending,
                pendingChanges: 1,
              ),
            ),
          ),
        );

        final report = await engine.checkSync();

        expect(
          report.conflicts.where((conflict) => conflict.entityType == 'book'),
          hasLength(1),
        );
        expect(
          report.conflicts.where((conflict) => conflict.entityType == 'shelf'),
          isEmpty,
        );
        expect(
          report.conflicts.where(
            (conflict) => conflict.entityType == 'bookcase',
          ),
          isEmpty,
        );
      },
    );

    test(
      'book position changes raise shelf conflict instead of book conflict',
      () async {
        final baseline = DateTime.utc(2026, 3, 11, 10, 0, 0);
        final engine = SyncEngine(
          localRepository: InMemoryLibraryRepository(
            initialDocument: LibraryDocument(
              schemaVersion: 1,
              libraryData: _localShelfReorderDocument(baseline),
              syncMetadata: SyncMetadata(
                deviceId: 'local-device',
                lastLocalChangeAt: baseline.add(const Duration(minutes: 10)),
                lastSuccessfulSyncAt: baseline,
                syncStatus: SyncStatus.pending,
                pendingChanges: 1,
              ),
            ),
          ),
          remoteStore: InMemoryFakeRemoteStore(
            initialDocument: LibraryDocument(
              schemaVersion: 1,
              libraryData: _remoteShelfReorderDocument(baseline),
              syncMetadata: SyncMetadata(
                deviceId: 'remote-device',
                lastLocalChangeAt: baseline.add(const Duration(minutes: 12)),
                lastSuccessfulSyncAt: baseline,
                syncStatus: SyncStatus.pending,
                pendingChanges: 1,
              ),
            ),
          ),
        );

        final report = await engine.checkSync();

        expect(
          report.conflicts.where((conflict) => conflict.entityType == 'shelf'),
          hasLength(1),
        );
        expect(
          report.conflicts.where((conflict) => conflict.entityType == 'book'),
          isEmpty,
        );
      },
    );

    test('sync with keepRemote applies remote resolution', () async {
      final baseline = DateTime.utc(2026, 3, 11, 10, 0, 0);
      final repository = InMemoryLibraryRepository(
        initialDocument: LibraryDocument(
          schemaVersion: 1,
          libraryData: _localDeleteDocument(baseline),
          syncMetadata: SyncMetadata(
            deviceId: 'local-device',
            lastLocalChangeAt: baseline.add(const Duration(minutes: 10)),
            lastSuccessfulSyncAt: baseline,
            syncStatus: SyncStatus.pending,
            pendingChanges: 1,
          ),
        ),
      );
      final remoteStore = InMemoryFakeRemoteStore(
        initialDocument: LibraryDocument(
          schemaVersion: 1,
          libraryData: _remoteEditDocument(baseline),
          syncMetadata: SyncMetadata(
            deviceId: 'remote-device',
            lastLocalChangeAt: baseline.add(const Duration(minutes: 12)),
            lastSuccessfulSyncAt: baseline,
            syncStatus: SyncStatus.pending,
            pendingChanges: 1,
          ),
        ),
      );
      final engine = SyncEngine(
        localRepository: repository,
        remoteStore: remoteStore,
      );

      final result = await engine.sync(
        resolution: ConflictResolution.keepRemote,
      );

      final syncedBook = result
          .localDocument
          .libraryData
          .bookcases
          .first
          .shelves
          .first
          .books
          .firstWhere((book) => book.id == 'book-dune');

      expect(syncedBook.deletedAt, isNull);
      expect(syncedBook.notes, contains('Remote changed notes'));
      expect(result.localDocument.syncMetadata.pendingChanges, 0);
    });

    test('simulateRemoteShelfReorder updates remote shelf order', () async {
      final repository = InMemoryLibraryRepository(
        initialDocument: sampleLibraryDocument,
      );
      final remoteStore = InMemoryFakeRemoteStore();
      final engine = SyncEngine(
        localRepository: repository,
        remoteStore: remoteStore,
      );

      await engine.sync();
      await engine.simulateRemoteShelfReorder();

      final remoteDocument = await remoteStore.loadRemoteDocument();
      final shelf = remoteDocument!.libraryData.bookcases
          .firstWhere((bookcase) => bookcase.id == 'bookcase-living-room')
          .shelves
          .firstWhere(
            (currentShelf) => currentShelf.id == 'shelf-living-room-1',
          );
      final orderedIds = shelf.activeBooks.map((book) => book.id).toList();

      expect(orderedIds, ['book-foundation', 'book-dune']);
    });

    test('sync also backs up app settings to the remote store', () async {
      final repository = InMemoryLibraryRepository(
        initialDocument: sampleLibraryDocument,
      );
      final settingsRepository = InMemoryAppSettingsRepository(
        initialSettings: const AppSettings(
          schemaVersion: 1,
          displayMode: LibraryDisplayMode.spine,
        ),
      );
      final remoteStore = InMemoryFakeRemoteStore();
      final engine = SyncEngine(
        localRepository: repository,
        localSettingsRepository: settingsRepository,
        remoteStore: remoteStore,
      );

      await engine.sync();

      final remoteSettings = await remoteStore.loadRemoteSettings();
      expect(remoteSettings, isNotNull);
      expect(remoteSettings!.displayMode, LibraryDisplayMode.spine);
    });
    test('sync pushes referenced local cover assets to remote store', () async {
      final localCoverStorage = InMemoryCoverStorageService();
      final localAsset = await localCoverStorage.saveCover(
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        mimeType: 'image/jpeg',
        fileExtension: 'jpg',
        assetId: 'cover_dune',
      );

      final repository = InMemoryLibraryRepository(
        initialDocument: sampleLibraryDocument.copyWith(
          libraryData: sampleLibraryData.copyWith(
            bookcases: sampleLibraryData.bookcases.map((bookcase) {
              if (bookcase.id != 'bookcase-living-room') {
                return bookcase;
              }

              return bookcase.copyWith(
                shelves: bookcase.shelves.map((shelf) {
                  if (shelf.id != 'shelf-living-room-1') {
                    return shelf;
                  }

                  return shelf.copyWith(
                    books: shelf.books.map((book) {
                      if (book.id != 'book-dune') {
                        return book;
                      }

                      return book.copyWith(coverAssetId: localAsset.id);
                    }).toList(),
                  );
                }).toList(),
              );
            }).toList(),
          ),
        ),
      );
      final remoteStore = InMemoryFakeRemoteStore();
      final engine = SyncEngine(
        localRepository: repository,
        localCoverStorage: localCoverStorage,
        remoteStore: remoteStore,
      );

      await engine.sync();

      final remoteAsset = await remoteStore.loadRemoteCover(localAsset.id);
      final remoteBytes = await remoteStore.loadRemoteCoverBytes(localAsset.id);

      expect(remoteAsset, isNotNull);
      expect(remoteBytes, Uint8List.fromList([1, 2, 3, 4]));
    });

    test('sync removes orphaned cover assets from local and remote', () async {
      final localCoverStorage = InMemoryCoverStorageService();
      await localCoverStorage.saveCover(
        bytes: Uint8List.fromList([9, 9, 9]),
        mimeType: 'image/jpeg',
        fileExtension: 'jpg',
        assetId: 'cover_orphan',
      );

      final remoteStore = InMemoryFakeRemoteStore();
      await remoteStore.saveRemoteCover(
        CoverAsset(
          id: 'cover_orphan',
          mimeType: 'image/jpeg',
          fileExtension: 'jpg',
          byteLength: 3,
          createdAt: DateTime.utc(2026, 3, 13, 10),
          updatedAt: DateTime.utc(2026, 3, 13, 10),
        ),
        Uint8List.fromList([9, 9, 9]),
      );

      final repository = InMemoryLibraryRepository(
        initialDocument: sampleLibraryDocument,
      );
      final engine = SyncEngine(
        localRepository: repository,
        localCoverStorage: localCoverStorage,
        remoteStore: remoteStore,
      );

      await engine.sync();

      expect(await localCoverStorage.getCover('cover_orphan'), isNull);
      expect(await remoteStore.loadRemoteCover('cover_orphan'), isNull);
    });
  });
}

LibraryData _localBookContentEditDocument(DateTime baseline) {
  return sampleLibraryData.copyWith(
    bookcases: sampleLibraryData.bookcases.map((bookcase) {
      if (bookcase.id != 'bookcase-living-room') {
        return bookcase;
      }

      return bookcase.copyWith(
        shelves: bookcase.shelves.map((shelf) {
          if (shelf.id != 'shelf-living-room-1') {
            return shelf;
          }

          return shelf.copyWith(
            books: shelf.books.map((book) {
              if (book.id != 'book-dune') {
                return book;
              }

              return book.copyWith(
                notes: 'Local changed notes',
                updatedAt: baseline.add(const Duration(minutes: 10)),
                lastModifiedBy: 'local-device',
              );
            }).toList(),
          );
        }).toList(),
      );
    }).toList(),
  );
}

LibraryData _remoteBookContentEditDocument(DateTime baseline) {
  return sampleLibraryData.copyWith(
    bookcases: sampleLibraryData.bookcases.map((bookcase) {
      if (bookcase.id != 'bookcase-living-room') {
        return bookcase;
      }

      return bookcase.copyWith(
        shelves: bookcase.shelves.map((shelf) {
          if (shelf.id != 'shelf-living-room-1') {
            return shelf;
          }

          return shelf.copyWith(
            books: shelf.books.map((book) {
              if (book.id != 'book-dune') {
                return book;
              }

              return book.copyWith(
                author: 'Remote Author',
                updatedAt: baseline.add(const Duration(minutes: 12)),
                lastModifiedBy: 'remote-device',
              );
            }).toList(),
          );
        }).toList(),
      );
    }).toList(),
  );
}

LibraryData _localShelfReorderDocument(DateTime baseline) {
  return sampleLibraryData.copyWith(
    bookcases: sampleLibraryData.bookcases.map((bookcase) {
      if (bookcase.id != 'bookcase-living-room') {
        return bookcase;
      }

      return bookcase.copyWith(
        shelves: bookcase.shelves.map((shelf) {
          if (shelf.id != 'shelf-living-room-1') {
            return shelf;
          }

          return shelf.copyWith(
            updatedAt: baseline.add(const Duration(minutes: 10)),
            lastModifiedBy: 'local-device',
            books: shelf.books.map((book) {
              if (book.id == 'book-dune') {
                return book.copyWith(position: 1);
              }
              if (book.id == 'book-foundation') {
                return book.copyWith(position: 0);
              }
              return book;
            }).toList(),
          );
        }).toList(),
      );
    }).toList(),
  );
}

LibraryData _remoteShelfReorderDocument(DateTime baseline) {
  return sampleLibraryData.copyWith(
    bookcases: sampleLibraryData.bookcases.map((bookcase) {
      if (bookcase.id != 'bookcase-living-room') {
        return bookcase;
      }

      return bookcase.copyWith(
        shelves: bookcase.shelves.map((shelf) {
          if (shelf.id != 'shelf-living-room-1') {
            return shelf;
          }

          return shelf.copyWith(
            updatedAt: baseline.add(const Duration(minutes: 12)),
            lastModifiedBy: 'remote-device',
            books: shelf.books.map((book) {
              if (book.id == 'book-dune') {
                return book.copyWith(position: 0);
              }
              if (book.id == 'book-foundation') {
                return book.copyWith(position: 1);
              }
              return book;
            }).toList(),
          );
        }).toList(),
      );
    }).toList(),
  );
}

LibraryData _localDeleteDocument(DateTime baseline) {
  return sampleLibraryData.copyWith(
    bookcases: sampleLibraryData.bookcases.map((bookcase) {
      if (bookcase.id != 'bookcase-living-room') {
        return bookcase;
      }

      return bookcase.copyWith(
        updatedAt: baseline.add(const Duration(minutes: 10)),
        shelves: bookcase.shelves.map((shelf) {
          if (shelf.id != 'shelf-living-room-1') {
            return shelf;
          }

          return shelf.copyWith(
            updatedAt: baseline.add(const Duration(minutes: 10)),
            books: shelf.books.map((book) {
              if (book.id != 'book-dune') {
                return book;
              }

              return book.copyWith(
                deletedAt: baseline.add(const Duration(minutes: 10)),
                updatedAt: baseline.add(const Duration(minutes: 10)),
                lastModifiedBy: 'local-device',
              );
            }).toList(),
          );
        }).toList(),
      );
    }).toList(),
  );
}

LibraryData _remoteEditDocument(DateTime baseline) {
  return sampleLibraryData.copyWith(
    bookcases: sampleLibraryData.bookcases.map((bookcase) {
      if (bookcase.id != 'bookcase-living-room') {
        return bookcase;
      }

      return bookcase.copyWith(
        updatedAt: baseline.add(const Duration(minutes: 12)),
        shelves: bookcase.shelves.map((shelf) {
          if (shelf.id != 'shelf-living-room-1') {
            return shelf;
          }

          return shelf.copyWith(
            updatedAt: baseline.add(const Duration(minutes: 12)),
            books: shelf.books.map((book) {
              if (book.id != 'book-dune') {
                return book;
              }

              return book.copyWith(
                notes: 'Remote changed notes',
                updatedAt: baseline.add(const Duration(minutes: 12)),
                lastModifiedBy: 'remote-device',
              );
            }).toList(),
          );
        }).toList(),
      );
    }).toList(),
  );
}
