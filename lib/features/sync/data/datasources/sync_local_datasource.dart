import 'package:drift/drift.dart';
import 'package:invoicely/data/database/database.dart';

class SyncMergeCounts {
  final int inserted;
  final int updated;
  final int deleted;

  const SyncMergeCounts({
    this.inserted = 0,
    this.updated = 0,
    this.deleted = 0,
  });
}

class SyncLocalDatasource {
  final AppDatabase _database;
  SyncLocalDatasource(this._database);

  Future<List<BusinessExpense>> getModifiedExpenses(
    DateTime? lastSyncedAt,
  ) async {
    final query = _database.select(_database.businessExpenses);
    if (lastSyncedAt != null) {
      final utcCutoff = lastSyncedAt.toUtc();
      query.where((tbl) => tbl.lastUpdated.isBiggerThanValue(utcCutoff));
    }

    query.orderBy([(tbl) => OrderingTerm.asc(tbl.lastUpdated)]);

    return query.get();
  }

  Future<SyncMergeCounts> mergeExpenses(
    List<BusinessExpense> incomingExpenses,
  ) {
    return _database.transaction(() async {
      int inserted = 0;
      int updated = 0;
      int deleted = 0;

      for (final incoming in incomingExpenses) {
        final existing =
            await (_database.select(_database.businessExpenses)
                  ..where(((tbl) => tbl.remoteId.equals(incoming.remoteId))))
                .getSingleOrNull();
        // Merge new row
        if (existing == null) {
          await _database
              .into(_database.businessExpenses)
              .insert(_toCompanion(incoming));
          if (incoming.isActive) {
            deleted++;
          } else {
            inserted++;
          }
          continue;
        }

        print(incoming);
        print(existing);
        final incomingUpdatedUtc = incoming.lastUpdated!.toUtc();
        final existingUpdatedUtc = existing.lastUpdated!.toUtc();
        // Update old row
        if (incomingUpdatedUtc.isAfter(existingUpdatedUtc)) {
          await (_database.update(_database.businessExpenses)
                ..where(((tbl) => tbl.remoteId.equals(incoming.remoteId))))
              .write(_toCompanion(incoming));
          if (incoming.isActive != existing.isActive) {
            deleted++;
          } else {
            updated++;
          }
        }
        //TODO: Handle when incomingUpdatedUtc.isAfter(existingUpdatedUtc) = false
      }
      return SyncMergeCounts(
        inserted: inserted,
        updated: updated,
        deleted: deleted,
      );
    });
  }

  BusinessExpensesCompanion _toCompanion(BusinessExpense item) {
    final nowUtc = DateTime.now().toUtc();
    final createdAtUtc = (item.createdAt ?? item.date).toUtc();
    final lastUpdatedUtc = (item.lastUpdated ?? item.createdAt ?? item.date)
        .toUtc();

    return BusinessExpensesCompanion(
      remoteId: Value(item.remoteId),
      title: Value(item.title),
      amount: Value(item.amount),
      date: Value(item.date.toUtc()),
      category: Value(item.category),
      vendorName: Value(item.vendorName),
      notes: Value(item.notes),
      createdAt: Value(createdAtUtc ?? nowUtc),
      lastUpdated: Value(lastUpdatedUtc ?? nowUtc),
      isActive: Value(item.isActive),
    );
  }
}
