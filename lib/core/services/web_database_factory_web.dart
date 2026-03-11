import 'package:idb_shim/idb_browser.dart';

Future<Database> openLibraryDatabase() {
  return idbFactoryBrowser.open(
    'bookshelf_app',
    version: 1,
    onUpgradeNeeded: (event) {
      final database = event.database;
      if (!database.objectStoreNames.contains('documents')) {
        database.createObjectStore('documents');
      }
    },
  );
}
