import 'package:flutter_test/flutter_test.dart';
import 'package:invoicely/features/sync/data/datasources/sync_metadata_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('each peer has its own checkpoint', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = SyncMetadataStorage(await SharedPreferences.getInstance());
    final time = DateTime.utc(2026, 12, 29, 10);

    await storage.setLastSyncedAt('host-a', time);

    expect(storage.getLastSyncedAt('host-a'), time);
    expect(storage.getLastSyncedAt('host-b'), isNull);
  });
}
