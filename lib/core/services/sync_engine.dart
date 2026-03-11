import '../models/models.dart';
import 'fake_remote_store.dart';
import 'library_repository.dart';

enum SyncOutcome {
  upToDate,
  pushedLocalToRemote,
  pulledRemoteToLocal,
  mergedAutomatically,
  conflict,
}

enum ConflictResolution {
  keepLocal,
  keepRemote,
}

class SyncConflict {
  const SyncConflict({
    required this.entityType,
    required this.entityId,
    required this.description,
  });

  final String entityType;
  final String entityId;
  final String description;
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
  });

  final LibraryRepository localRepository;
  final FakeRemoteStore remoteStore;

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
      final syncedLocal = _markSynced(report.localDocument, remoteRevision: 'remote-created');
      await localRepository.saveDocument(syncedLocal);
      await remoteStore.saveRemoteDocument(syncedLocal);
      return SyncReport(
        outcome: SyncOutcome.pushedLocalToRemote,
        localDocument: syncedLocal,
        remoteDocument: syncedLocal,
      );
    }

    if (!report.hasConflicts) {
      final synced = _markSynced(report.localDocument, remoteRevision: _remoteRevision());
      await localRepository.saveDocument(synced);
      await remoteStore.saveRemoteDocument(synced);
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

    return SyncReport(
      outcome: SyncOutcome.conflict,
      localDocument: resolved,
      remoteDocument: resolved,
      conflicts: report.conflicts,
    );
  }

  _MergeResult _mergeDocuments({
    required LibraryDocument localDocument,
    required LibraryDocument remoteDocument,
  }) {
    final baseline = localDocument.syncMetadata.lastSuccessfulSyncAt ??
        remoteDocument.syncMetadata.lastSuccessfulSyncAt;
    final conflicts = <SyncConflict>[];

    final mergedBookcases = <Bookcase>[];
    final localMap = {
      for (final bookcase in localDocument.libraryData.bookcases) bookcase.id: bookcase,
    };
    final remoteMap = {
      for (final bookcase in remoteDocument.libraryData.bookcases) bookcase.id: bookcase,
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

      final localChanged =
          baseline == null || localBookcase.updatedAt.isAfter(baseline);
      final remoteChanged =
          baseline == null || remoteBookcase.updatedAt.isAfter(baseline);
      final mergedBookcase = _mergeBookcase(
        local: localBookcase,
        remote: remoteBookcase,
        baseline: baseline,
        conflicts: conflicts,
      );

      if (localChanged &&
          remoteChanged &&
          !_sameBookcase(localBookcase, remoteBookcase) &&
          mergedBookcase.name == localBookcase.name &&
          mergedBookcase.name == remoteBookcase.name) {
        conflicts.add(
          SyncConflict(
            entityType: 'bookcase',
            entityId: id,
            description: 'Both local and remote changed "${localBookcase.name}".',
          ),
        );
      }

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
        syncStatus: conflicts.isNotEmpty ? SyncStatus.conflict : SyncStatus.pending,
        conflictDetectedAt:
            conflicts.isNotEmpty ? DateTime.now().toUtc() : null,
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
    final mergedShelves = <LibraryShelf>[];
    final localShelves = {for (final shelf in local.shelves) shelf.id: shelf};
    final remoteShelves = {for (final shelf in remote.shelves) shelf.id: shelf};
    final allShelfIds = {...localShelves.keys, ...remoteShelves.keys};

    for (final id in allShelfIds) {
      final localShelf = localShelves[id];
      final remoteShelf = remoteShelves[id];

      if (localShelf == null) {
        mergedShelves.add(remoteShelf!);
        continue;
      }
      if (remoteShelf == null) {
        mergedShelves.add(localShelf);
        continue;
      }

      mergedShelves.add(
        _mergeShelf(
          local: localShelf,
          remote: remoteShelf,
          baseline: baseline,
          conflicts: conflicts,
          bookcaseName: local.name,
        ),
      );
    }

    final winner = local.updatedAt.isAfter(remote.updatedAt) ? local : remote;
    return winner.copyWith(shelves: mergedShelves);
  }

  LibraryShelf _mergeShelf({
    required LibraryShelf local,
    required LibraryShelf remote,
    required DateTime? baseline,
    required List<SyncConflict> conflicts,
    required String bookcaseName,
  }) {
    final mergedBooks = <Book>[];
    final localBooks = {for (final book in local.books) book.id: book};
    final remoteBooks = {for (final book in remote.books) book.id: book};
    final allBookIds = {...localBooks.keys, ...remoteBooks.keys};

    for (final id in allBookIds) {
      final localBook = localBooks[id];
      final remoteBook = remoteBooks[id];

      if (localBook == null) {
        mergedBooks.add(remoteBook!);
        continue;
      }
      if (remoteBook == null) {
        mergedBooks.add(localBook);
        continue;
      }

      final localChanged = baseline == null || localBook.updatedAt.isAfter(baseline);
      final remoteChanged =
          baseline == null || remoteBook.updatedAt.isAfter(baseline);

      if (localChanged &&
          remoteChanged &&
          !_sameBook(localBook, remoteBook)) {
        conflicts.add(
          SyncConflict(
            entityType: 'book',
            entityId: id,
            description:
                'Both local and remote changed "${localBook.title}" in "$bookcaseName".',
          ),
        );
      }

      mergedBooks.add(
        localBook.updatedAt.isAfter(remoteBook.updatedAt) ? localBook : remoteBook,
      );
    }

    final localChanged = baseline == null || local.updatedAt.isAfter(baseline);
    final remoteChanged = baseline == null || remote.updatedAt.isAfter(baseline);
    if (localChanged && remoteChanged && !_sameShelf(local, remote)) {
      conflicts.add(
        SyncConflict(
          entityType: 'shelf',
          entityId: local.id,
          description: 'Both local and remote changed the same shelf in "$bookcaseName".',
        ),
      );
    }

    final winner = local.updatedAt.isAfter(remote.updatedAt) ? local : remote;
    return winner.copyWith(books: mergedBooks);
  }

  bool _sameBookcase(Bookcase left, Bookcase right) {
    return left.toJson().toString() == right.toJson().toString();
  }

  bool _sameShelf(LibraryShelf left, LibraryShelf right) {
    return left.toJson().toString() == right.toJson().toString();
  }

  bool _sameBook(Book left, Book right) {
    return left.toJson().toString() == right.toJson().toString();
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
    final baseDocument = currentRemote ?? _markSynced(
      localDocument,
      remoteRevision: _remoteRevision(),
    );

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
        bookcases: [
          changedBookcase,
          ...bookcases.skip(1),
        ],
      ),
      syncMetadata: baseDocument.syncMetadata.copyWith(
        lastLocalChangeAt: now,
        syncStatus: SyncStatus.pending,
        pendingChanges: baseDocument.syncMetadata.pendingChanges + 1,
      ),
    );

    await remoteStore.saveRemoteDocument(updatedRemote);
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
