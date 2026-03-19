import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/idb_client_memory.dart';

import 'package:bookshelf/core/models/models.dart';
import 'package:bookshelf/core/services/web_app_settings_repository.dart';
import 'package:bookshelf/core/services/web_cover_storage_service.dart';
import 'package:bookshelf/core/services/web_database_opener.dart';
import 'package:bookshelf/core/services/web_library_repository.dart';
import 'package:bookshelf/core/services/web_storage_namespace.dart';

void main() {
  test(
    'guest and account namespaces keep documents and settings separate',
    () async {
      final databaseOpener = createTestDatabaseOpener();
      final accountNamespace = WebStorageNamespace.googleAccount('user-123');

      final guestRepository = WebLibraryRepository(
        databaseOpener: databaseOpener,
      );
      final guestSettingsRepository = WebAppSettingsRepository(
        databaseOpener: databaseOpener,
      );
      final accountRepository = WebLibraryRepository(
        namespace: accountNamespace,
        databaseOpener: databaseOpener,
      );
      final accountSettingsRepository = WebAppSettingsRepository(
        namespace: accountNamespace,
        databaseOpener: databaseOpener,
      );

      await guestRepository.saveDocument(
        _createDocument('Guest Case', 'guest-device'),
      );
      await guestSettingsRepository.saveSettings(
        const AppSettings(
          schemaVersion: 1,
          displayMode: LibraryDisplayMode.spine,
        ),
      );

      await accountRepository.saveDocument(
        _createDocument('Account Case', 'account-device'),
      );
      await accountSettingsRepository.saveSettings(
        const AppSettings(
          schemaVersion: 1,
          displayMode: LibraryDisplayMode.cover,
        ),
      );

      expect(
        (await guestRepository.loadDocument())
            .libraryData
            .bookcases
            .single
            .name,
        'Guest Case',
      );
      expect(
        (await accountRepository.loadDocument())
            .libraryData
            .bookcases
            .single
            .name,
        'Account Case',
      );
      expect(
        (await guestSettingsRepository.loadSettings()).displayMode,
        LibraryDisplayMode.spine,
      );
      expect(
        (await accountSettingsRepository.loadSettings()).displayMode,
        LibraryDisplayMode.cover,
      );
    },
  );

  test('guest namespace falls back to legacy unscoped records', () async {
    final databaseOpener = createTestDatabaseOpener();
    await seedLegacyGuestRecords(databaseOpener);

    final guestRepository = WebLibraryRepository(
      databaseOpener: databaseOpener,
    );
    final guestSettingsRepository = WebAppSettingsRepository(
      databaseOpener: databaseOpener,
    );
    final guestCoverStorage = WebCoverStorageService(
      databaseOpener: databaseOpener,
    );
    final accountRepository = WebLibraryRepository(
      namespace: WebStorageNamespace.googleAccount('user-123'),
      databaseOpener: databaseOpener,
    );

    expect(
      (await guestRepository.loadDocument()).libraryData.bookcases.single.name,
      'Legacy Guest Case',
    );
    expect(
      (await guestSettingsRepository.loadSettings()).displayMode,
      LibraryDisplayMode.spine,
    );
    expect(
      await guestCoverStorage.readCoverBytes('legacy-cover'),
      Uint8List.fromList([1, 2, 3]),
    );

    final accountDocument = await accountRepository.loadDocument();
    expect(
      accountDocument.libraryData.bookcases.any(
        (bookcase) => bookcase.name == 'Legacy Guest Case',
      ),
      isFalse,
    );
  });

  test(
    'cover storage isolates namespaces and ignores remote simulator records',
    () async {
      final databaseOpener = createTestDatabaseOpener();
      final accountNamespace = WebStorageNamespace.googleAccount('user-123');

      final guestCoverStorage = WebCoverStorageService(
        databaseOpener: databaseOpener,
      );
      final accountCoverStorage = WebCoverStorageService(
        namespace: accountNamespace,
        databaseOpener: databaseOpener,
      );

      await guestCoverStorage.saveCover(
        assetId: 'shared-cover',
        bytes: Uint8List.fromList([1, 2, 3]),
        mimeType: 'image/jpeg',
        fileExtension: 'jpg',
      );
      await accountCoverStorage.saveCover(
        assetId: 'shared-cover',
        bytes: Uint8List.fromList([9, 8, 7]),
        mimeType: 'image/jpeg',
        fileExtension: 'jpg',
      );
      await seedRemoteCover(databaseOpener, 'remote-only');

      final guestCovers = await guestCoverStorage.listCovers();
      final accountCovers = await accountCoverStorage.listCovers();

      expect(guestCovers.map((asset) => asset.id).toList(), ['shared-cover']);
      expect(accountCovers.map((asset) => asset.id).toList(), ['shared-cover']);
      expect(
        await guestCoverStorage.readCoverBytes('shared-cover'),
        Uint8List.fromList([1, 2, 3]),
      );
      expect(
        await accountCoverStorage.readCoverBytes('shared-cover'),
        Uint8List.fromList([9, 8, 7]),
      );
    },
  );
}

int _databaseCounter = 0;

WebDatabaseOpener createTestDatabaseOpener() {
  final databaseName = 'bookshelf_test_${_databaseCounter++}';
  return () {
    return idbFactoryMemory.open(
      databaseName,
      version: 1,
      onUpgradeNeeded: (event) {
        final database = event.database;
        if (!database.objectStoreNames.contains('documents')) {
          database.createObjectStore('documents');
        }
        if (!database.objectStoreNames.contains('settings')) {
          database.createObjectStore('settings');
        }
        if (!database.objectStoreNames.contains('cover_assets')) {
          database.createObjectStore('cover_assets');
        }
      },
    );
  };
}

Future<void> seedLegacyGuestRecords(WebDatabaseOpener databaseOpener) async {
  final document = _createDocument('Legacy Guest Case', 'legacy-device');
  final settings = const AppSettings(
    schemaVersion: 1,
    displayMode: LibraryDisplayMode.spine,
  );

  final database = await databaseOpener();

  final documentTransaction = database.transaction(
    'documents',
    idbModeReadWrite,
  );
  await documentTransaction
      .objectStore('documents')
      .put(
        const JsonEncoder.withIndent('  ').convert(document.toJson()),
        'library_document',
      );
  await documentTransaction.completed;

  final settingsTransaction = database.transaction(
    'settings',
    idbModeReadWrite,
  );
  await settingsTransaction
      .objectStore('settings')
      .put(
        const JsonEncoder.withIndent('  ').convert(settings.toJson()),
        'app_settings',
      );
  await settingsTransaction.completed;

  final coverTransaction = database.transaction(
    'cover_assets',
    idbModeReadWrite,
  );
  await coverTransaction.objectStore('cover_assets').put({
    'id': 'legacy-cover',
    'metadata': {
      'id': 'legacy-cover',
      'mimeType': 'image/jpeg',
      'fileExtension': 'jpg',
      'byteLength': 3,
      'createdAt': DateTime.utc(2026, 1, 1).toIso8601String(),
      'updatedAt': DateTime.utc(2026, 1, 1).toIso8601String(),
    },
    'bytes': Uint8List.fromList([1, 2, 3]),
  }, 'legacy-cover');
  await coverTransaction.completed;

  database.close();
}

Future<void> seedRemoteCover(
  WebDatabaseOpener databaseOpener,
  String assetId,
) async {
  final database = await databaseOpener();
  final transaction = database.transaction('cover_assets', idbModeReadWrite);
  await transaction.objectStore('cover_assets').put({
    'id': 'remote_cover_$assetId',
    'metadata': {
      'id': assetId,
      'mimeType': 'image/jpeg',
      'fileExtension': 'jpg',
      'byteLength': 3,
      'createdAt': DateTime.utc(2026, 1, 1).toIso8601String(),
      'updatedAt': DateTime.utc(2026, 1, 1).toIso8601String(),
    },
    'bytes': Uint8List.fromList([7, 7, 7]),
  }, 'remote_cover_$assetId');
  await transaction.completed;
  database.close();
}

LibraryDocument _createDocument(String bookcaseName, String deviceId) {
  return LibraryDocument.initial(
    libraryData: LibraryData(
      bookcases: [
        Bookcase(
          id: 'bookcase-$deviceId',
          name: bookcaseName,
          shelves: const [],
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ],
    ),
    deviceId: deviceId,
  );
}

