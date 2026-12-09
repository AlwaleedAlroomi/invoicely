class SyncResult {
  final bool isSuccess;
  final int expensesInserted;
  final int expensesUpdated;
  final int expensesDeleted;
  final DateTime syncedAtUtc;
  final String? errorMessage;

  SyncResult({
    required this.isSuccess,
    this.expensesInserted = 0,
    this.expensesUpdated = 0,
    this.expensesDeleted = 0,
    required this.syncedAtUtc,
    this.errorMessage,
  });

  int get totalChanges => expensesDeleted + expensesInserted + expensesUpdated;

  bool get hasChanges => totalChanges > 0;

  factory SyncResult.success({
    int expensesInserted = 0,
    int expensesUpdated = 0,
    int expensesDeleted = 0,
    DateTime? syncedAtUtc,
  }) {
    return SyncResult(
      isSuccess: true,
      expensesInserted: expensesInserted,
      expensesUpdated: expensesUpdated,
      expensesDeleted: expensesDeleted,
      syncedAtUtc: (syncedAtUtc ?? DateTime.now()).toUtc(),
    );
  }

  factory SyncResult.failure(String errorMessage) {
    return SyncResult(
      isSuccess: false,
      syncedAtUtc: DateTime.now().toUtc(),
      errorMessage: errorMessage,
    );
  }
}
