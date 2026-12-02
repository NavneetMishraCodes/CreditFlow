import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Android, iOS and macOS are served by the `sqflite` plugin's native
/// implementation. Linux and Windows have no plugin implementation, so switch
/// the global factory to the FFI one.
void initDatabaseFactory() {
  if (Platform.isLinux || Platform.isWindows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}
