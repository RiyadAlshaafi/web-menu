import 'outbox_store.dart';

Future<({int pending, int failed})> inspectOutboxStore(String serverUrl) async => (pending: 0, failed: 0);

/// The web has no local file database; changes are kept in memory only.
Future<OutboxStore> openOutboxStore(String serverUrl) async => MemoryOutboxStore();
