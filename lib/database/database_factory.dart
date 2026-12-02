/// Picks the on-device SQLite backend for the current platform.
///
/// Mobile/desktop builds use `sqflite`'s native plugin or its FFI backend;
/// web has no durable local file, so it is rejected with a clear message.
library;

export 'database_factory_io.dart'
    if (dart.library.html) 'database_factory_web.dart';
