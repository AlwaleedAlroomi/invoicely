abstract class SyncRepository {
  // Host functions
  Future<void> startServer({int port = 8080});
  Future<String?> getLocalIpAddress();
  Future<void> stopServer();
  bool get isServerRunning;
  int? get serverPort;
  // Client functions
  Future<bool> pingHost(String host);
  Future<void> syncWithHost(String host);

  Future<DateTime?> getLastSyncedAt();
  Future<void> dispose();
}
