import 'package:shared_preferences/shared_preferences.dart';

class SyncMetadataStorage {
  static const String _lastSyncPrefix = 'last_sync_at_';
  final SharedPreferences _prefs;

  SyncMetadataStorage(this._prefs);

  String _keyForPeer(String peerDeviceId) => '$_lastSyncPrefix$peerDeviceId';

  DateTime? getLastSyncedAt(String peerDeviceId) {
    final raw = _prefs.getString(_keyForPeer(peerDeviceId));
    if (raw == null || raw.isEmpty) return null;
    return DateTime.parse(raw).toUtc();
  }

  Future<void> setLastSyncedAt(String peerDeviceId, DateTime utcTime) async {
    await _prefs.setString(
      _keyForPeer(peerDeviceId),
      utcTime.toUtc().toIso8601String(),
    );
  }

  Future<void> clearPeerLastSyncedAt(String peerDeviceId) async {
    await _prefs.remove(_keyForPeer(peerDeviceId));
  }
}
