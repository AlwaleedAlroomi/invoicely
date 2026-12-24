import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoicely/features/sync/data/network/local_sync_client.dart';
import 'package:invoicely/features/sync/repository/sync_repository.dart';

enum SyncRole { host, client }

class SyncListState {
  const SyncListState({
    this.activeRole = SyncRole.host,
    this.isServerRunning = false,
    this.serverIp,
    this.serverPort,
    this.hostStatusMessage,
    this.hostErrorMessage,
    this.isCheckingHost = false,
    this.isSyncing = false,
    this.isHostReachable,
    this.clientStatusMessage,
    this.clientErrorMessage,
    this.lastSyncedAt,
  });

  static const _unset = Object();

  final SyncRole activeRole;
  final bool isServerRunning;
  final String? serverIp;
  final int? serverPort;
  final String? hostStatusMessage;
  final String? hostErrorMessage;
  final bool isCheckingHost;
  final bool isSyncing;
  final bool? isHostReachable;
  final String? clientStatusMessage;
  final String? clientErrorMessage;
  final DateTime? lastSyncedAt;

  SyncListState copyWith({
    SyncRole? activeRole,
    bool? isServerRunning,
    Object? serverIp = _unset,
    Object? serverPort = _unset,
    Object? hostStatusMessage = _unset,
    Object? hostErrorMessage = _unset,
    bool? isCheckingHost,
    bool? isSyncing,
    Object? isHostReachable = _unset,
    Object? clientStatusMessage = _unset,
    Object? clientErrorMessage = _unset,
    Object? lastSyncedAt = _unset,
  }) {
    return SyncListState(
      activeRole: activeRole ?? this.activeRole,
      isServerRunning: isServerRunning ?? this.isServerRunning,
      serverIp: serverIp == _unset ? this.serverIp : serverIp as String?,
      serverPort: serverPort == _unset ? this.serverPort : serverPort as int?,
      hostStatusMessage: hostStatusMessage == _unset
          ? this.hostStatusMessage
          : hostStatusMessage as String?,
      hostErrorMessage: hostErrorMessage == _unset
          ? this.hostErrorMessage
          : hostErrorMessage as String?,
      isCheckingHost: isCheckingHost ?? this.isCheckingHost,
      isSyncing: isSyncing ?? this.isSyncing,
      isHostReachable: isHostReachable == _unset
          ? this.isHostReachable
          : isHostReachable as bool?,
      clientStatusMessage: clientStatusMessage == _unset
          ? this.clientStatusMessage
          : clientStatusMessage as String?,
      clientErrorMessage: clientErrorMessage == _unset
          ? this.clientErrorMessage
          : clientErrorMessage as String?,
      lastSyncedAt: lastSyncedAt == _unset
          ? this.lastSyncedAt
          : lastSyncedAt as DateTime?,
    );
  }
}

class SyncController extends StateNotifier<SyncListState> {
  SyncController(this._syncRepository) : super(const SyncListState()) {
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

  void setRole(SyncRole role) {
    if (state.activeRole == role) return;
    state = state.copyWith(
      activeRole: role,
      hostErrorMessage: role == SyncRole.client ? null : state.hostErrorMessage,
      clientErrorMessage: role == SyncRole.host
          ? null
          : state.clientErrorMessage,
    );
  }

  void clearTransientStatus() {
    if (state.isHostReachable == null &&
        state.hostStatusMessage == null &&
        state.hostErrorMessage == null &&
        state.clientStatusMessage == null &&
        state.clientErrorMessage == null) {
      return;
    }

    state = state.copyWith(
      isHostReachable: null,
      hostStatusMessage: null,
      hostErrorMessage: null,
      clientStatusMessage: null,
      clientErrorMessage: null,
    );
  }

  Future<void> toggleServer({int port = 8080}) async {
    state = state.copyWith(hostErrorMessage: null, hostStatusMessage: null);

    try {
      if (state.isServerRunning) {
        await _syncRepository.stopServer();
        state = state.copyWith(
          isServerRunning: false,
          serverPort: null,
          serverIp: null,
          hostStatusMessage: 'Server stopped',
        );
      } else {
        await _syncRepository.startServer(port: port);
        final ip = await _syncRepository.getLocalIpAddress();
        state = state.copyWith(
          isServerRunning: true,
          serverPort: _syncRepository.serverPort,
          serverIp: ip,
          hostStatusMessage: ip != null
              ? 'Host address: $ip:${_syncRepository.serverPort ?? port}'
              : 'Server running on port ${_syncRepository.serverPort ?? port}',
        );
      }
    } on SyncException catch (e) {
      state = state.copyWith(hostErrorMessage: e.message);
    } catch (e) {
      state = state.copyWith(
        hostErrorMessage: 'Failed to toggle the server: $e',
      );
    }
  }

  Future<void> checkHost(String host) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(
      isCheckingHost: true,
      isHostReachable: null,
      clientErrorMessage: null,
      clientStatusMessage: null,
    );
    try {
      final reachable = await _syncRepository.pingHost(trimmed);
      state = state.copyWith(
        isCheckingHost: false,
        isHostReachable: reachable,
        clientStatusMessage: reachable
            ? 'Host is reachable'
            : 'Host is not reachable',
      );
    } on SyncException catch (e) {
      state = state.copyWith(
        isCheckingHost: false,
        isHostReachable: false,
        clientErrorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isCheckingHost: false,
        isHostReachable: false,
        clientErrorMessage: 'Failed reaching host: $e',
      );
    }
  }

  Future<void> syncNow(String host) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(
      isSyncing: true,
      clientErrorMessage: null,
      clientStatusMessage: null,
    );
    try {
      await _syncRepository.syncWithHost(trimmed);
      final updatedLastSyncedAt = await _syncRepository.getLastSyncedAt();
      state = state.copyWith(
        lastSyncedAt: updatedLastSyncedAt ?? DateTime.now().toUtc(),
        clientStatusMessage: 'Sync succeeded',
      );
    } on SyncException catch (e) {
      state = state.copyWith(clientErrorMessage: e.message);
    } catch (e) {
      state = state.copyWith(clientErrorMessage: 'Sync failed: $e');
    } finally {
      state = state.copyWith(isSyncing: false);
    }
  }
}
