import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoicely/features/sync/data/network/local_sync_client.dart';
import 'package:invoicely/features/sync/repository/sync_repository.dart';

class SyncListState {
  SyncListState({
    this.isServerRunning = false,
    this.serverPort,
    this.serverIp,
    this.isCheckingHost = false,
    this.isHostReachable,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.errorMessage,
    this.statusMessage,
  });

  // server
  final bool isServerRunning;
  final int? serverPort;
  final String? serverIp;
  // check
  final bool isCheckingHost;
  final bool? isHostReachable;
  // sync
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  // msg
  final String? errorMessage;
  final String? statusMessage;

  static const _unset = Object();

  SyncListState copyWith({
    bool? isServerRunning,
    Object? serverPort = _unset,
    Object? serverIp = _unset,
    bool? isCheckingHost,
    Object? isHostReachable = _unset,
    bool? isSyncing,
    Object? lastSyncedAt = _unset,
    Object? errorMessage = _unset,
    Object? statusMessage = _unset,
  }) {
    return SyncListState(
      isServerRunning: isServerRunning ?? this.isServerRunning,
      serverPort: serverPort == _unset ? this.serverPort : serverPort as int?,
      serverIp: serverIp == _unset ? this.serverIp : serverIp as String?,
      isCheckingHost: isCheckingHost ?? this.isCheckingHost,
      isHostReachable: isHostReachable == _unset
          ? this.isHostReachable
          : isHostReachable as bool?,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt == _unset
          ? this.lastSyncedAt
          : lastSyncedAt as DateTime?,
      errorMessage: errorMessage == _unset
          ? this.errorMessage
          : errorMessage as String?,
      statusMessage: statusMessage == _unset
          ? this.statusMessage
          : statusMessage as String?,
    );
  }
}

class SyncController extends StateNotifier<SyncListState> {
  SyncController(this._syncRepository) : super(SyncListState()) {
    _init();
  }
  final SyncRepository _syncRepository;

  Future<void> _init() async {
    try {
      final lastSyncedAt = await _syncRepository.getLastSyncedAt();
      state = state.copyWith(
        isServerRunning: _syncRepository.isServerRunning,
        serverPort: _syncRepository.serverPort,
        lastSyncedAt: lastSyncedAt,
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('SyncController._init failed: $e\n$stackTrace');
      }
    }
  }

  Future<void> toggleServer({int port = 8080}) async {
    state = state.copyWith(errorMessage: null, statusMessage: null);

    try {
      if (state.isServerRunning) {
        await _syncRepository.stopServer();
        state = state.copyWith(
          isServerRunning: false,
          serverPort: null,
          serverIp: null,
          statusMessage: 'Server stopped',
        );
      } else {
        await _syncRepository.startServer(port: port);
        final ip = await _syncRepository.getLocalIpAddress();
        state = state.copyWith(
          isServerRunning: true,
          serverPort: _syncRepository.serverPort,
          serverIp: ip,
          statusMessage: ip != null
              ? 'Host address: $ip:${_syncRepository.serverPort ?? port}'
              : 'Server running on port ${_syncRepository.serverPort ?? port}',
        );
      }
    } on SyncException catch (e) {
      state = state.copyWith(errorMessage: e.message);
    } catch (e) {
      state = state.copyWith(errorMessage: 'Failed to toggle the server: $e');
    }
  }

  Future<void> checkHost(String host) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(
      isCheckingHost: true,
      isHostReachable: null,
      errorMessage: null,
      statusMessage: null,
    );
    try {
      final reachable = await _syncRepository.pingHost(trimmed);
      state = state.copyWith(
        isCheckingHost: false,
        isHostReachable: reachable,
        statusMessage: reachable
            ? 'Host is reachable'
            : 'Host is not reachable',
      );
    } on SyncException catch (e) {
      state = state.copyWith(
        isCheckingHost: false,
        isHostReachable: false,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isCheckingHost: false,
        isHostReachable: false,
        errorMessage: 'Failed reaching host: $e',
      );
    }
  }

  Future<void> syncNow(String host) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(
      isSyncing: true,
      errorMessage: null,
      statusMessage: null,
    );
    try {
      await _syncRepository.syncWithHost(trimmed);
      final updatedLastSyncedAt = await _syncRepository.getLastSyncedAt();
      state = state.copyWith(
        lastSyncedAt: updatedLastSyncedAt ?? DateTime.now().toUtc(),
        statusMessage: 'Sync succeeded',
      );
    } on SyncException catch (e) {
      state = state.copyWith(errorMessage: e.message);
    } catch (e) {
      state = state.copyWith(errorMessage: 'Sync failed: $e');
    } finally {
      state = state.copyWith(isSyncing: false);
    }
  }
}
