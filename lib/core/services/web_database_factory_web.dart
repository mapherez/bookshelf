import 'package:idb_shim/idb_browser.dart';

Future<Database> openLibraryDatabase() {
  return idbFactoryBrowser.open(
    'bookshelf_app',
    version: 3,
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
}
