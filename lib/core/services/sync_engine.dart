import '../models/models.dart';
import 'app_settings_repository.dart';
import 'cover_storage_service.dart';
import 'fake_remote_store.dart';
import 'library_repository.dart';

enum SyncOutcome {
  upToDate,
  pushedLocalToRemote,
  pulledRemoteToLocal,
  mergedAutomatically,
  conflict,
}

enum ConflictResolution { keepLocal, keepRemote }

class SyncConflict {
  const SyncConflict({
    required this.entityType,
    required this.entityId,
    required this.description,
    required this.localUpdatedAt,
    required this.remoteUpdatedAt,
    required this.localLabel,
    required this.remoteLabel,
  });

  final String entityType;
  final String entityId;
  final String description;
  final DateTime? localUpdatedAt;
  final DateTime? remoteUpdatedAt;
  final String localLabel;
  final String remoteLabel;
}

class SyncReport {
  const SyncReport({
    required this.outcome,
    required this.localDocument,
    required this.remoteDocument,
    this.conflicts = const [],
  });

  final SyncOutcome outcome;
  final LibraryDocument localDocument;
  final LibraryDocument? remoteDocument;
  final List<SyncConflict> conflicts;

  bool get hasConflicts => conflicts.isNotEmpty;
}

class SyncSnapshot {
  const SyncSnapshot({
    required this.localMetadata,
    required this.remoteMetadata,
    required this.remoteLabel,
  });

  final SyncMetadata localMetadata;
  final SyncMetadata? remoteMetadata;
  final String remoteLabel;
}

class SyncEngine {
  const SyncEngine({
    required this.localRepository,
    required this.remoteStore,
    this.localSettingsRepository,
    this.localCoverStorage,
  });

  final LibraryRepository localRepository;
  final FakeRemoteStore remoteStore;
  final AppSettingsRepository? localSettingsRepository;
  final CoverStorageService? localCoverStorage;

  Future<SyncSnapshot> readSnapshot() async {
    final localDocument = await localRepository.loadDocument();
    final remoteDocument = await remoteStore.loadRemoteDocument();
    final remoteLabel = await remoteStore.getRemoteLabel();

    return SyncSnapshot(
      localMetadata: localDocument.syncMetadata,
      remoteMetadata: remoteDocument?.syncMetadata,
      remoteLabel: remoteLabel,
    );
  }

  Future<SyncReport> checkSync() async {
    final localDocument = await localRepository.loadDocument();
    final remoteDocument = await remoteStore.loadRemoteDocument();

    if (remoteDocument == null) {
      return SyncReport(
        outcome: SyncOutcome.pushedLocalToRemote,
        localDocument: localDocument,
        remoteDocument: null,
      );
    }

    final mergeResult = _mergeDocuments(
      localDocument: localDocument,
      remoteDocument: remoteDocument,
    );

    return SyncReport(
      outcome: mergeResult.outcome,
      localDocument: mergeResult.mergedLocal,
      remoteDocument: mergeResult.mergedRemote,
      conflicts: mergeResult.conflicts,
    );
  }

  Future<SyncReport> sync({
    ConflictResolution resolution = ConflictResolution.keepRemote,
  }) async {
    final report = await checkSync();

    if (report.remoteDocument == null) {
      final syncedLocal = _markSynced(
        report.localDocument,
        remoteRevision: 'remote-created',
      );
      await localRepository.saveDocument(syncedLocal);
      await remoteStore.saveRemoteDocument(syncedLocal);
      await _syncSettings(pushLocal: true);
      await _syncReferencedCoverAssets(syncedLocal);
      return SyncReport(
        outcome: SyncOutcome.pushedLocalToRemote,
        localDocument: syncedLocal,
        remoteDocument: syncedLocal,
      );
    }

    if (!report.hasConflicts) {
      final synced = _markSynced(
        report.localDocument,
        remoteRevision: _remoteRevision(),
      );
      await localRepository.saveDocument(synced);
      await remoteStore.saveRemoteDocument(synced);
      await _syncSettings(pushLocal: true);
      await _syncReferencedCoverAssets(synced);
      return SyncReport(
        outcome: report.outcome,
        localDocument: synced,
        remoteDocument: synced,
      );
    }

    final resolved = switch (resolution) {
      ConflictResolution.keepLocal => _markSynced(
        report.localDocument,
        remoteRevision: _remoteRevision(),
      ),
      ConflictResolution.keepRemote => _markSynced(
        report.remoteDocument!,
        remoteRevision: _remoteRevision(),
      ),
    };

    await localRepository.saveDocument(resolved);
    await remoteStore.saveRemoteDocument(resolved);
    await _syncSettings(pushLocal: resolution == ConflictResolution.keepLocal);
    await _syncReferencedCoverAssets(resolved);

    return SyncReport(
      outcome: SyncOutcome.conflict,
      localDocument: resolved,
      remoteDocument: resolved,
      conflicts: report.conflicts,
    );
  }

  Future<void> _syncSettings({required bool pushLocal}) async {
    final localSettingsRepository = this.localSettingsRepository;
    if (localSettingsRepository == null) {
      return;
    }

    if (pushLocal) {
      final localSettings = await localSettingsRepository.loadSettings();
      await remoteStore.saveRemoteSettings(localSettings);
      return;
    }

    final remoteSettings = await remoteStore.loadRemoteSettings();
    if (remoteSettings != null) {
      await localSettingsRepository.saveSettings(remoteSettings);
      return;
    }

    final localSettings = await localSettingsRepository.loadSettings();
    await remoteStore.saveRemoteSettings(localSettings);
  }

  _MergeResult _mergeDocuments({
    required LibraryDocument localDocument,
    required LibraryDocument remoteDocument,
  }) {
    final baseline =
        localDocument.syncMetadata.lastSuccessfulSyncAt ??
        remoteDocument.syncMetadata.lastSuccessfulSyncAt;
    final conflicts = <SyncConflict>[];

    final mergedBookcases = <Bookcase>[];
    final localMap = {
      for (final bookcase in localDocument.libraryData.bookcases)
        bookcase.id: bookcase,
    };
    final remoteMap = {
      for (final bookcase in remoteDocument.libraryData.bookcases)
        bookcase.id: bookcase,
    };
    final allIds = {...localMap.keys, ...remoteMap.keys};

    for (final id in allIds) {
      final localBookcase = localMap[id];
      final remoteBookcase = remoteMap[id];

      if (localBookcase == null) {
        mergedBookcases.add(remoteBookcase!);
        continue;
      }

      if (remoteBookcase == null) {
        mergedBookcases.add(localBookcase);
        continue;
      }

      final mergedBookcase = _mergeBookcase(
        local: localBookcase,
        remote: remoteBookcase,
        baseline: baseline,
        conflicts: conflicts,
      );

      mergedBookcases.add(mergedBookcase);
    }

    final mergedData = LibraryData(bookcases: mergedBookcases);
    final outcome = conflicts.isNotEmpty
        ? SyncOutcome.conflict
        : remoteDocument.libraryData.toJson().toString() ==
              localDocument.libraryData.toJson().toString()
        ? SyncOutcome.upToDate
        : SyncOutcome.mergedAutomatically;

    final mergedDocument = localDocument.copyWith(
      libraryData: mergedData,
      syncMetadata: localDocument.syncMetadata.copyWith(
        syncStatus: conflicts.isNotEmpty
            ? SyncStatus.conflict
            : SyncStatus.pending,
        conflictDetectedAt: conflicts.isNotEmpty
            ? DateTime.now().toUtc()
            : null,
      ),
    );

    return _MergeResult(
      outcome: outcome,
      mergedLocal: mergedDocument,
      mergedRemote: remoteDocument.copyWith(libraryData: mergedData),
      conflicts: conflicts,
    );
  }

  Bookcase _mergeBookcase({
    required Bookcase local,
    required Bookcase remote,
    required DateTime? baseline,
    required List<SyncConflict> conflicts,
  }) {
    final mergedShelves = <String, LibraryShelf>{};
    final localShelves = {for (final shelf in local.shelves) shelf.id: shelf};
    final remoteShelves = {for (final shelf in remote.shelves) shelf.id: shelf};
    final allShelfIds = {...localShelves.keys, ...remoteShelves.keys};

    for (final id in allShelfIds) {
      final localShelf = localShelves[id];
      final remoteShelf = remoteShelves[id];

      if (localShelf == null) {
        mergedShelves[id] = remoteShelf!;
        continue;
      }
      if (remoteShelf == null) {
        mergedShelves[id] = localShelf;
        continue;
      }

      mergedShelves[id] = _mergeShelf(
        local: localShelf,
        remote: remoteShelf,
        baseline: baseline,
        conflicts: conflicts,
        bookcaseName: local.name,
      );
    }

    final localChanged = baseline == null || local.updatedAt.isAfter(baseline);
    final remoteChanged =
        baseline == null || remote.updatedAt.isAfter(baseline);
    if (localChanged && remoteChanged && !_sameBookcaseContent(local, remote)) {
      conflicts.add(
        SyncConflict(
          entityType: 'bookcase',
          entityId: local.id,
          description: 'Both local and remote changed "${local.name}".',
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remote.updatedAt,
          localLabel: _bookcaseSummary(local),
          remoteLabel: _bookcaseSummary(remote),
        ),
      );
    }

    final winner = local.updatedAt.isAfter(remote.updatedAt) ? local : remote;
    final orderedShelves = winner.shelves
        .map((shelf) => mergedShelves[shelf.id])
        .whereType<LibraryShelf>()
        .toList();

    for (final entry in mergedShelves.entries) {
      if (orderedShelves.any((shelf) => shelf.id == entry.key)) {
        continue;
      }

      orderedShelves.add(entry.value);
    }

    orderedShelves.sort(
      (left, right) => left.position.compareTo(right.position),
    );

    return winner.copyWith(shelves: orderedShelves);
  }

  LibraryShelf _mergeShelf({
    required LibraryShelf local,
    required LibraryShelf remote,
    required DateTime? baseline,
    required List<SyncConflict> conflicts,
    required String bookcaseName,
  }) {
    final mergedBooks = <String, Book>{};
    final localBooks = {for (final book in local.books) book.id: book};
    final remoteBooks = {for (final book in remote.books) book.id: book};
    final allBookIds = {...localBooks.keys, ...remoteBooks.keys};

    for (final id in allBookIds) {
      final localBook = localBooks[id];
      final remoteBook = remoteBooks[id];

      if (localBook == null) {
        mergedBooks[id] = remoteBook!;
        continue;
      }
      if (remoteBook == null) {
        mergedBooks[id] = localBook;
        continue;
      }

      final localChanged =
          baseline == null || localBook.updatedAt.isAfter(baseline);
      final remoteChanged =
          baseline == null || remoteBook.updatedAt.isAfter(baseline);

      if (localChanged &&
          remoteChanged &&
          !_sameBookContent(localBook, remoteBook)) {
        final description = _describeBookConflict(
          localBook: localBook,
          remoteBook: remoteBook,
          bookcaseName: bookcaseName,
        );
        conflicts.add(
          SyncConflict(
            entityType: 'book',
            entityId: id,
            description: description,
            localUpdatedAt: localBook.updatedAt,
            remoteUpdatedAt: remoteBook.updatedAt,
            localLabel: _bookSummary(localBook),
            remoteLabel: _bookSummary(remoteBook),
          ),
        );
      }

      mergedBooks[id] = localBook.updatedAt.isAfter(remoteBook.updatedAt)
          ? localBook
          : remoteBook;
    }

    final localChanged = baseline == null || local.updatedAt.isAfter(baseline);
    final remoteChanged =
        baseline == null || remote.updatedAt.isAfter(baseline);
    if (localChanged && remoteChanged && !_sameShelfStructure(local, remote)) {
      conflicts.add(
        SyncConflict(
          entityType: 'shelf',
          entityId: local.id,
          description:
              'Both local and remote changed the same shelf in "$bookcaseName".',
          localUpdatedAt: local.updatedAt,
          remoteUpdatedAt: remote.updatedAt,
          localLabel:
              'Shelf in $bookcaseName ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${local.activeBooks.length} books',
          remoteLabel:
              'Shelf in $bookcaseName ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${remote.activeBooks.length} books',
        ),
      );
    }

    final winner = local.updatedAt.isAfter(remote.updatedAt) ? local : remote;
    final orderedBooks = winner.books
        .map((book) => mergedBooks[book.id])
        .whereType<Book>()
        .toList();

    for (final entry in mergedBooks.entries) {
      if (orderedBooks.any((book) => book.id == entry.key)) {
        continue;
      }

      orderedBooks.add(entry.value);
    }

    orderedBooks.sort((left, right) => left.position.compareTo(right.position));

    return winner.copyWith(books: orderedBooks);
  }

  bool _sameBookcaseContent(Bookcase left, Bookcase right) {
    return left.name == right.name && _sameBookcaseStructure(left, right);
  }

  bool _sameBookcaseStructure(Bookcase left, Bookcase right) {
    if (left.deletedAt != right.deletedAt ||
        left.shelves.length != right.shelves.length) {
      return false;
    }

    final leftShelves = [...left.shelves]
      ..sort((a, b) => a.position.compareTo(b.position));
    final rightShelves = [...right.shelves]
      ..sort((a, b) => a.position.compareTo(b.position));

    for (var index = 0; index < leftShelves.length; index++) {
      if (leftShelves[index].id != rightShelves[index].id ||
          leftShelves[index].position != rightShelves[index].position) {
        return false;
      }
    }

    return true;
  }

  bool _sameShelfStructure(LibraryShelf left, LibraryShelf right) {
    if (left.deletedAt != right.deletedAt || left.position != right.position) {
      return false;
    }

    final leftBooks = [...left.books]
      ..sort((a, b) => a.position.compareTo(b.position));
    final rightBooks = [...right.books]
      ..sort((a, b) => a.position.compareTo(b.position));

    if (leftBooks.length != rightBooks.length) {
      return false;
    }

    for (var index = 0; index < leftBooks.length; index++) {
      if (leftBooks[index].id != rightBooks[index].id ||
          leftBooks[index].position != rightBooks[index].position) {
        return false;
      }
    }

    return true;
  }

  bool _sameBookContent(Book left, Book right) {
    return left.title == right.title &&
        left.author == right.author &&
        left.isbn == right.isbn &&
        left.coverAssetId == right.coverAssetId &&
        left.notes == right.notes &&
        left.deletedAt == right.deletedAt;
  }

  String _describeBookConflict({
    required Book localBook,
    required Book remoteBook,
    required String bookcaseName,
  }) {
    final title = localBook.title;
    final localDeleted = localBook.deletedAt != null;
    final remoteDeleted = remoteBook.deletedAt != null;

    if (localDeleted && !remoteDeleted) {
      return 'Local deleted "$title" but remote edited it in "$bookcaseName".';
    }

    if (!localDeleted && remoteDeleted) {
      return 'Remote deleted "$title" but local edited it in "$bookcaseName".';
    }

    if (localDeleted && remoteDeleted) {
      return 'Both local and remote deleted "$title" differently in "$bookcaseName".';
    }

    return 'Both local and remote changed "$title" in "$bookcaseName".';
  }

  String _bookSummary(Book book) {
    if (book.deletedAt != null) {
      return 'Deleted';
    }

    final notes = book.notes?.trim();
    if (notes == null || notes.isEmpty) {
      return '${book.title} ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${book.author}';
    }

    return '${book.title} ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${book.author} ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· $notes';
  }

  String _bookcaseSummary(Bookcase bookcase) {
    return '${bookcase.name} ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${bookcase.activeShelves.length} shelves';
  }

  Future<void> _syncReferencedCoverAssets(LibraryDocument document) async {
    final localStorage = localCoverStorage;
    if (localStorage == null) {
      return;
    }

    final referencedAssetIds = <String>{
      for (final bookcase in document.libraryData.bookcases)
        for (final shelf in bookcase.shelves)
          for (final book in shelf.books)
            if (book.coverAssetId != null && book.coverAssetId!.isNotEmpty)
              book.coverAssetId!,
    };

    for (final assetId in referencedAssetIds) {
      final localAsset = await localStorage.getCover(assetId);
      final localBytes = await localStorage.readCoverBytes(assetId);
      final remoteAsset = await remoteStore.loadRemoteCover(assetId);
      final remoteBytes = await remoteStore.loadRemoteCoverBytes(assetId);

      if (localAsset == null && remoteAsset != null && remoteBytes != null) {
        await localStorage.saveCover(
          bytes: remoteBytes,
          mimeType: remoteAsset.mimeType,
          fileExtension: remoteAsset.fileExtension,
          assetId: remoteAsset.id,
        );
        continue;
      }

      if (remoteAsset == null && localAsset != null && localBytes != null) {
        await remoteStore.saveRemoteCover(localAsset, localBytes);
        continue;
      }

      if (localAsset == null ||
          remoteAsset == null ||
          localBytes == null ||
          remoteBytes == null) {
        continue;
      }

      if (localAsset.updatedAt.isAfter(remoteAsset.updatedAt)) {
        await remoteStore.saveRemoteCover(localAsset, localBytes);
      } else if (remoteAsset.updatedAt.isAfter(localAsset.updatedAt)) {
        await localStorage.saveCover(
          bytes: remoteBytes,
          mimeType: remoteAsset.mimeType,
          fileExtension: remoteAsset.fileExtension,
          assetId: remoteAsset.id,
        );
      }
    }

    await _cleanupOrphanedCoverAssets(referencedAssetIds);
  }

  Future<void> _cleanupOrphanedCoverAssets(
    Set<String> referencedAssetIds,
  ) async {
    final localStorage = localCoverStorage;
    if (localStorage == null) {
      return;
    }

    final localAssets = await localStorage.listCovers();
    for (final asset in localAssets) {
      if (referencedAssetIds.contains(asset.id)) {
        continue;
      }

      await localStorage.deleteCover(asset.id);
    }

    final remoteAssets = await remoteStore.listRemoteCovers();
    for (final asset in remoteAssets) {
      if (referencedAssetIds.contains(asset.id)) {
        continue;
      }

      await remoteStore.deleteRemoteCover(asset.id);
    }
  }

  LibraryDocument _markSynced(
    LibraryDocument document, {
    required String remoteRevision,
  }) {
    final now = DateTime.now().toUtc();
    return document.copyWith(
      syncMetadata: document.syncMetadata.copyWith(
        lastSuccessfulSyncAt: now,
        lastKnownRemoteRevision: remoteRevision,
        syncStatus: SyncStatus.idle,
        pendingChanges: 0,
        conflictDetectedAt: null,
      ),
    );
  }

  String _remoteRevision() {
    return 'rev-${DateTime.now().microsecondsSinceEpoch}';
  }

  String _withRemoteSuffix(String name) {
    const suffix = ' (remote)';
    if (name.endsWith(suffix)) {
      return name;
    }

    return '$name$suffix';
  }

  Future<void> simulateRemoteChange() async {
    final localDocument = await localRepository.loadDocument();
    final currentRemote = await remoteStore.loadRemoteDocument();
    final baseDocument =
        currentRemote ??
        _markSynced(localDocument, remoteRevision: _remoteRevision());

    final bookcases = baseDocument.libraryData.bookcases;
    if (bookcases.isEmpty) {
      return;
    }

    final now = DateTime.now().toUtc();
    final changedBookcase = bookcases.first.copyWith(
      name: _withRemoteSuffix(bookcases.first.name),
      updatedAt: now,
      lastModifiedBy: 'remote-simulator',
    );

    final updatedRemote = baseDocument.copyWith(
      libraryData: baseDocument.libraryData.copyWith(
        bookcases: [changedBookcase, ...bookcases.skip(1)],
      ),
      syncMetadata: baseDocument.syncMetadata.copyWith(
        lastLocalChangeAt: now,
        syncStatus: SyncStatus.pending,
        pendingChanges: baseDocument.syncMetadata.pendingChanges + 1,
      ),
    );

    await remoteStore.saveRemoteDocument(updatedRemote);
  }

  Future<void> simulateRemoteBookEdit() async {
    final baseDocument = await _baseRemoteDocument();
    final firstBook = _firstBook(baseDocument.libraryData);
    if (firstBook == null) {
      return;
    }

    final now = DateTime.now().toUtc();
    final updatedRemote = _replaceBook(
      document: baseDocument,
      bookId: firstBook.id,
      transform: (book) => book.copyWith(
        notes: 'Remote edit ${now.toIso8601String()}',
        updatedAt: now,
        lastModifiedBy: 'remote-simulator',
      ),
      at: now,
    );

    await remoteStore.saveRemoteDocument(updatedRemote);
  }

  Future<void> simulateRemoteBookDelete() async {
    final baseDocument = await _baseRemoteDocument();
    final firstBook = _firstBook(baseDocument.libraryData);
    if (firstBook == null) {
      return;
    }

    final now = DateTime.now().toUtc();
    final updatedRemote = _replaceBook(
      document: baseDocument,
      bookId: firstBook.id,
      transform: (book) => book.copyWith(
        deletedAt: now,
        updatedAt: now,
        lastModifiedBy: 'remote-simulator',
      ),
      at: now,
    );

    await remoteStore.saveRemoteDocument(updatedRemote);
  }

  Future<void> simulateRemoteShelfReorder() async {
    final baseDocument = await _baseRemoteDocument();
    final targetShelf = _firstShelfWithMultipleBooks(baseDocument.libraryData);
    if (targetShelf == null) {
      return;
    }

    final orderedBooks = [...targetShelf.activeBooks]
      ..sort((left, right) => left.position.compareTo(right.position));
    if (orderedBooks.length < 2) {
      return;
    }

    final firstBook = orderedBooks[0];
    final secondBook = orderedBooks[1];
    final now = DateTime.now().toUtc();

    final updatedRemote = _replaceShelf(
      document: baseDocument,
      shelfId: targetShelf.id,
      transform: (shelf) {
        final updatedBooks = shelf.books.map((book) {
          if (book.id == firstBook.id) {
            return book.copyWith(position: secondBook.position);
          }

          if (book.id == secondBook.id) {
            return book.copyWith(position: firstBook.position);
          }

          return book;
        }).toList();

        return shelf.copyWith(
          books: updatedBooks,
          updatedAt: now,
          lastModifiedBy: 'remote-simulator',
        );
      },
      at: now,
    );

    await remoteStore.saveRemoteDocument(updatedRemote);
  }

  Future<LibraryDocument> _baseRemoteDocument() async {
    final localDocument = await localRepository.loadDocument();
    final currentRemote = await remoteStore.loadRemoteDocument();
    return currentRemote ??
        _markSynced(localDocument, remoteRevision: _remoteRevision());
  }

  Book? _firstBook(LibraryData libraryData) {
    for (final bookcase in libraryData.activeBookcases) {
      for (final shelf in bookcase.activeShelves) {
        if (shelf.activeBooks.isNotEmpty) {
          return shelf.activeBooks.first;
        }
      }
    }

    return null;
  }

  LibraryShelf? _firstShelfWithMultipleBooks(LibraryData libraryData) {
    for (final bookcase in libraryData.activeBookcases) {
      for (final shelf in bookcase.activeShelves) {
        if (shelf.activeBooks.length >= 2) {
          return shelf;
        }
      }
    }

    return null;
  }

  LibraryDocument _replaceBook({
    required LibraryDocument document,
    required String bookId,
    required Book Function(Book book) transform,
    required DateTime at,
  }) {
    final updatedBookcases = document.libraryData.bookcases.map((bookcase) {
      final updatedShelves = bookcase.shelves.map((shelf) {
        var changed = false;
        final updatedBooks = shelf.books.map((book) {
          if (book.id != bookId) {
            return book;
          }

          changed = true;
          return transform(book);
        }).toList();

        if (!changed) {
          return shelf;
        }

        return shelf.copyWith(
          books: updatedBooks,
          updatedAt: at,
          lastModifiedBy: 'remote-simulator',
        );
      }).toList();

      final shelfChanged = updatedShelves.asMap().entries.any(
        (entry) => entry.value != bookcase.shelves[entry.key],
      );

      if (!shelfChanged) {
        return bookcase;
      }

      return bookcase.copyWith(
        shelves: updatedShelves,
        updatedAt: at,
        lastModifiedBy: 'remote-simulator',
      );
    }).toList();

    return document.copyWith(
      libraryData: document.libraryData.copyWith(bookcases: updatedBookcases),
      syncMetadata: document.syncMetadata.copyWith(
        lastLocalChangeAt: at,
        syncStatus: SyncStatus.pending,
        pendingChanges: document.syncMetadata.pendingChanges + 1,
      ),
    );
  }

  LibraryDocument _replaceShelf({
    required LibraryDocument document,
    required String shelfId,
    required LibraryShelf Function(LibraryShelf shelf) transform,
    required DateTime at,
  }) {
    final updatedBookcases = document.libraryData.bookcases.map((bookcase) {
      var bookcaseChanged = false;
      final updatedShelves = bookcase.shelves.map((shelf) {
        if (shelf.id != shelfId) {
          return shelf;
        }

        bookcaseChanged = true;
        return transform(shelf);
      }).toList();

      if (!bookcaseChanged) {
        return bookcase;
      }

      return bookcase.copyWith(
        shelves: updatedShelves,
        updatedAt: at,
        lastModifiedBy: 'remote-simulator',
      );
    }).toList();

    return document.copyWith(
      libraryData: document.libraryData.copyWith(bookcases: updatedBookcases),
      syncMetadata: document.syncMetadata.copyWith(
        lastLocalChangeAt: at,
        syncStatus: SyncStatus.pending,
        pendingChanges: document.syncMetadata.pendingChanges + 1,
      ),
    );
  }
}

class _MergeResult {
  const _MergeResult({
    required this.outcome,
    required this.mergedLocal,
    required this.mergedRemote,
    required this.conflicts,
  });

  final SyncOutcome outcome;
  final LibraryDocument mergedLocal;
  final LibraryDocument mergedRemote;
  final List<SyncConflict> conflicts;
}
