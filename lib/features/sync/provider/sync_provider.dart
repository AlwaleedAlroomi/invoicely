import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoicely/data/database/providers.dart';
import 'package:invoicely/data/repositories/sync_repository_impl.dart';
import 'package:invoicely/features/products/providers/product_providers.dart';
import 'package:invoicely/features/sync/controller/sync_controller.dart';
import 'package:invoicely/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:invoicely/features/sync/data/datasources/sync_metadata_storage.dart';
import 'package:invoicely/features/sync/data/network/local_sync_client.dart';
import 'package:invoicely/features/sync/data/network/local_sync_server.dart';
import 'package:invoicely/features/sync/repository/sync_repository.dart';

final deviceIdProvider = Provider<String>((ref) {
  throw UnimplementedError('Override deviceIdProvider in ProviderScope');
});

final syncLocalDatasourceProvider = Provider<SyncLocalDatasource>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SyncLocalDatasource(db);
});

final clientLocalSyncProvider = Provider<LocalSyncClient>((ref) {
  return LocalSyncClient();
});

final syncMetadataStorageProvider = Provider<SyncMetadataStorage>(
  (ref) => SyncMetadataStorage(ref.watch(sharedPreferencesProvider)),
);

final serverLocalSyncProvider = Provider<LocalSyncServer>((ref) {
  final localDatasource = ref.watch(syncLocalDatasourceProvider);
  final deviceId = ref.watch(deviceIdProvider);
  return LocalSyncServer(localDatasource: localDatasource, deviceId: deviceId);
});

final syncRepositoryProvider = Provider<SyncRepository>((ref) {
  final syncLocalDatasource = ref.watch(syncLocalDatasourceProvider);
  final client = ref.watch(clientLocalSyncProvider);
  final server = ref.watch(serverLocalSyncProvider);
  final deviceId = ref.watch(deviceIdProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  final metadata = ref.watch(syncMetadataStorageProvider);
  final repo = SyncRepositoryImpl(
    datasource: syncLocalDatasource,
    client: client,
    server: server,
    deviceId: deviceId,
    metadata: metadata,
    readLastSyncedAt: () async {
      final raw = prefs.getString('sync_last_synced_at');
      return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
    },
    writeLastSyncedAt: (timestamp) async {
      await prefs.setString(
        'sync_last_synced_at',
        timestamp.toUtc().toIso8601String(),
      );
    },
  );

  ref.onDispose(() {
    repo.dispose();
  });
  return repo;
});

final syncControllerProvider =
    StateNotifierProvider<SyncController, SyncListState>((ref) {
      final repository = ref.watch(syncRepositoryProvider);
      return SyncController(repository);
    });
