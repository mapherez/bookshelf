import 'package:idb_shim/idb.dart';

Future<Database> openLibraryDatabase() {
  throw UnsupportedError('IndexedDB is only available on Web.');
}
