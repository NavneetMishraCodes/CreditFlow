/// CreditFlow keeps its ledger in a single SQLite file on the device. A browser
/// tab has no durable local file, so there is nothing to open.
void initDatabaseFactory() {
  throw UnsupportedError(
    'CreditFlow stores its khata in a local SQLite file and is not supported '
    'on the web. Run it on Android, iOS, Linux, macOS or Windows.',
  );
}
