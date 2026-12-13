import 'package:drift/native.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoicely/data/database/database.dart';
import 'package:invoicely/features/sync/data/datasources/sync_local_datasource.dart';

void main() {
  late AppDatabase db;
  late SyncLocalDatasource datasource;

  BusinessExpensesCompanion makeExpenseCompanion({
    required String remoteId,
    required DateTime lastUpdated,
    String title = 'test expenses',
    double amount = 100.0,
    DateTime? date,
    String category = 'general',
    String vendorName = 'vendor',
    String notes = '',
    DateTime? createdAt,
    bool isActive = true,
  }) {
    final created = (createdAt ?? lastUpdated).toUtc();
    return BusinessExpensesCompanion.insert(
      remoteId: remoteId,
      title: title,
      amount: amount,
      date: (date ?? lastUpdated).toUtc(),
      category: Value(category),
      vendorName: Value(vendorName),
      notes: Value(notes),
      createdAt: Value(created),
      lastUpdated: Value(lastUpdated.toUtc()),
      isActive: Value(isActive),
    );
  }

  setUp(() {
    db = AppDatabase.connect(DatabaseConnection(NativeDatabase.memory()));
    datasource = SyncLocalDatasource(db);
  });

  tearDown(() async {
    await db.close();
  });

  group("getModifiedExpenses", () {
    test(
      "returns all expenses ordered by lastUpdated when lastSyncedAt is null",
      () async {
        final t1 = DateTime.utc(2026, 12, 10, 8, 0);
        final t2 = DateTime.utc(2026, 12, 10, 10, 0);

        await db
            .into(db.businessExpenses)
            .insert(makeExpenseCompanion(remoteId: "r-2", lastUpdated: t2));
        await db
            .into(db.businessExpenses)
            .insert(makeExpenseCompanion(remoteId: "r-1", lastUpdated: t1));

        final result = await datasource.getModifiedExpenses(null);
        expect(result.map((e) => e.remoteId).toList(), ['r-1', 'r-2']);
      },
    );

    test(
      "returns only expenses updated after lastSyncedAt including soft deleted",
      () async {
        final cutoff = DateTime.utc(2026, 12, 10, 10, 0);
        final older = DateTime.utc(2026, 12, 10, 9, 0);
        final newer = DateTime.utc(2026, 12, 10, 11, 0);
        final newerDeleted = DateTime.utc(2026, 12, 10, 12, 0);

        await db
            .into(db.businessExpenses)
            .insert(
              makeExpenseCompanion(remoteId: 'r-old', lastUpdated: older),
            );
        await db
            .into(db.businessExpenses)
            .insert(
              makeExpenseCompanion(remoteId: 'r-new', lastUpdated: newer),
            );
        await db
            .into(db.businessExpenses)
            .insert(
              makeExpenseCompanion(
                remoteId: 'r-del',
                lastUpdated: newerDeleted,
                isActive: false,
              ),
            );
        final result = await datasource.getModifiedExpenses(cutoff);

        expect(result.map((e) => e.remoteId).toList(), ['r-new', 'r-del']);
      },
    );
  });

  group("mergeExpenses", () {
    test("inserts new expenses and increments inserted counter", () async {
      final t1 = DateTime.utc(2026, 12, 10, 9, 0);
      final incoming = [
        BusinessExpense(
          id: 99,
          remoteId: 'r-new-1',
          title: 'كهرباء',
          amount: 50.0,
          date: t1,
          category: 'فواتير',
          vendorName: 'شركة الكهرباء',
          notes: '',
          createdAt: t1,
          lastUpdated: t1,
          isActive: false,
        ),
      ];

      final counts = await datasource.mergeExpenses(incoming);
      final allRows = await db.select(db.businessExpenses).get();
      expect(counts.inserted, 1);
      expect(counts.updated, 0);
      expect(counts.deleted, 0);
      expect(allRows.length, 1);
      expect(allRows.first.remoteId, 'r-new-1');
      expect(allRows.first.id, isNot(99));
    });

    test(
      "updates existing record when incoming lastUpdated is newer (LWW)",
      () async {
        final localTime = DateTime.utc(2026, 12, 10, 9, 0);
        final remoteTime = DateTime.utc(2026, 12, 10, 11, 0);

        await db
            .into(db.businessExpenses)
            .insert(
              makeExpenseCompanion(
                remoteId: 'r-1',
                title: 'old',
                amount: 20.0,
                lastUpdated: localTime,
                isActive: true,
              ),
            );
        final existingLocal = await (db.select(
          db.businessExpenses,
        )..where((tbl) => tbl.remoteId.equals('r-1'))).getSingleOrNull();

        final incoming = [
          BusinessExpense(
            id: 500,
            remoteId: 'r-1',
            title: 'old-sync',
            amount: 250,
            category: 'general',
            vendorName: 'vendor',
            notes: 'sync works',
            createdAt: localTime,
            lastUpdated: remoteTime,
            date: remoteTime,
            isActive: true,
          ),
        ];

        final counts = await datasource.mergeExpenses(incoming);
        final updateRow = await (db.select(
          db.businessExpenses,
        )..where((tbl) => tbl.remoteId.equals('r-1'))).getSingle();

        expect(counts.inserted, 0);
        expect(counts.updated, 1);
        expect(counts.deleted, 0);
        expect(updateRow.id, existingLocal!.id);
        expect(updateRow.title, 'old-sync');
        expect(updateRow.amount, 250);
      },
    );

    test(
      "keeps local record when local lastUpdated is newer than incoming",
      () async {
        final remoteTime = DateTime.utc(2026, 12, 10, 9, 0);
        final localTime = DateTime.utc(2026, 12, 10, 11, 0);

        await db
            .into(db.businessExpenses)
            .insert(
              makeExpenseCompanion(
                remoteId: 'r-1',
                title: 'local',
                amount: 25,
                lastUpdated: localTime,
              ),
            );

        final incoming = [
          BusinessExpense(
            id: 500,
            remoteId: 'r-1',
            title: 'old-sync',
            amount: 250,
            category: 'general',
            vendorName: 'vendor',
            notes: 'sync works',
            createdAt: localTime,
            lastUpdated: remoteTime,
            date: remoteTime,
            isActive: true,
          ),
        ];

        final counts = await datasource.mergeExpenses(incoming);
        final updateRow = await (db.select(
          db.businessExpenses,
        )..where((tbl) => tbl.remoteId.equals('r-1'))).getSingle();

        expect(counts.inserted, 0);
        expect(counts.updated, 0);
        expect(counts.deleted, 0);
        expect(updateRow.title, 'local');
        expect(updateRow.amount, 25);
      },
    );

    test("applies soft delete without physically removing row", () async {
      final localTime = DateTime.utc(2026, 12, 10, 9, 0);
      final remoteTime = DateTime.utc(2026, 12, 10, 11, 0);

      await db
          .into(db.businessExpenses)
          .insert(
            makeExpenseCompanion(
              remoteId: 'r-1',
              title: 'old',
              amount: 20.0,
              date: remoteTime,
              lastUpdated: localTime,
              isActive: true,
            ),
          );

      final existingLocal = await (db.select(
        db.businessExpenses,
      )..where((tbl) => tbl.remoteId.equals('r-1'))).getSingleOrNull();

      final incoming = [
        BusinessExpense(
          id: 500,
          remoteId: 'r-1',
          title: 'old',
          amount: 20,
          category: 'general',
          vendorName: 'vendor',
          notes: 'sync works',
          createdAt: localTime,
          lastUpdated: remoteTime,
          date: remoteTime,
          isActive: false,
        ),
      ];

      final counts = await datasource.mergeExpenses(incoming);
      final updateRow = await (db.select(
        db.businessExpenses,
      )..where((tbl) => tbl.remoteId.equals('r-1'))).getSingle();

      expect(counts.inserted, 0);
      expect(counts.updated, 0);
      expect(counts.deleted, 1);
      expect(updateRow.isActive, isFalse);
      expect(updateRow.id, existingLocal!.id);
      expect(updateRow.lastUpdated!.toUtc(), remoteTime);
    });
  });
}
