class SyncPayload {
  final String senderDeviceId;
  final DateTime? lastSyncedAt;
  final DateTime serverTimestamp;
  final List expenses;

  const SyncPayload({
    required this.senderDeviceId,
    this.lastSyncedAt,
    required this.serverTimestamp,
    this.expenses = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      'senderDeviceId': senderDeviceId,
      'lastSyncedAt': lastSyncedAt?.toUtc().toIso8601String(),
      'serverTimestamp': serverTimestamp.toUtc().toIso8601String(),
      'expenses': expenses,
    };
  }

  factory SyncPayload.fromJson(Map<String, dynamic> json) {
    return SyncPayload(
      senderDeviceId: json['senderDeviceId'] as String,
      serverTimestamp: DateTime.parse(
        json['serverTimestamp'] as String,
      ).toUtc(),
      lastSyncedAt: json['lastSyncedAt'] != null
          ? DateTime.parse(json['lastSyncedAt'] as String).toUtc()
          : null,
      expenses: (json['expenses'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
    );
  }
}
