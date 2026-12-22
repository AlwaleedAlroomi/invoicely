import 'package:invoicely/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:invoicely/features/sync/data/network/local_sync_client.dart';
import 'package:invoicely/features/sync/data/network/local_sync_server.dart';
import 'package:invoicely/features/sync/domain/models/sync_payload.dart';
import 'package:invoicely/features/sync/repository/sync_repository.dart';

class SyncRepositoryImpl implements SyncRepository {
  SyncRepositoryImpl({
    required SyncLocalDatasource datasource,
    required LocalSyncClient client,
    required LocalSyncServer server,
    required String deviceId,
    required Future<DateTime?> Function() readLastSyncedAt,
    required Future<void> Function(DateTime timestamp) writeLastSyncedAt,
  }) : _datasource = datasource,
       _client = client,
       _server = server,
       _deviceId = deviceId,
       _readLastSyncedAt = readLastSyncedAt,
       _writeLastSyncedAt = writeLastSyncedAt;

  final SyncLocalDatasource _datasource;
  final LocalSyncClient _client;
  final LocalSyncServer _server;
  final String _deviceId;
  final Future<DateTime?> Function() _readLastSyncedAt;
  final Future<void> Function(DateTime timestamp) _writeLastSyncedAt;

  @override
  Future<void> startServer({int port = 8080}) async {
    await _server.start(port: port);
  }

  @override
  Future<void> stopServer() async {
    await _server.stop();
  }

  @override
  bool get isServerRunning => _server.isRunning;

  @override
  int? get serverPort => _server.port;

  @override
  Future<bool> pingHost(String host) {
    return _client.ping(host);
  }

  @override
  Future<void> syncWithHost(String host) async {
    final lastSyncedAt = (await _readLastSyncedAt())?.toUtc();
    final localExpenses = await _datasource.getModifiedExpenses(lastSyncedAt);

    final outgoingPayload = SyncPayload(
      senderDeviceId: _deviceId,
      lastSyncedAt: lastSyncedAt,
      serverTimestamp: DateTime.now().toUtc(),
      expenses: localExpenses,
    );

    final incomingPaylad = await _client.sync(host, outgoingPayload);
    await _datasource.mergeExpenses(incomingPaylad.expenses);

    final nextSyncTime = incomingPaylad.serverTimestamp.toUtc();
    await _writeLastSyncedAt(nextSyncTime);
  }

  @override
  Future<DateTime?> getLastSyncedAt() async {
    final value = await _readLastSyncedAt();
    return value?.toUtc();
  }

  @override
  Future<void> dispose() async {
    await _server.stop();
    _client.dispose();
  }

  @override
  Future<String?> getLocalIpAddress() async {
    final ip = await _server.getLocalIpAddress();
    return ip;
  }
}
