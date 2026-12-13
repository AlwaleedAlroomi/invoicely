import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:invoicely/data/database/database.dart';
import 'package:invoicely/features/sync/domain/models/sync_payload.dart';

void main() {
  group("SyncPayload JSON serialization & deserialization", () {
    test(
      "preserves all fields and UTC timestamps across encode/decode cycle",
      () {
        final lastSyncedUtc = DateTime.utc(2026, 12, 10, 10, 30, 15, 250);
        final serverTimeUtc = DateTime.utc(2026, 12, 13, 2, 37, 0, 500);
        final expenseDateUtc = DateTime.utc(2026, 12, 12, 0, 0, 0);
        final updatedAtUtc = DateTime.utc(2026, 12, 12, 18, 45, 10, 120);

        final originalPayload = SyncPayload(
          senderDeviceId: 'device-a-uuid',
          serverTimestamp: serverTimeUtc,
          lastSyncedAt: lastSyncedUtc,
          expenses: [
            BusinessExpense(
              id: 500,
              remoteId: 'r-1',
              title: 'Ai model',
              amount: 25,
              date: expenseDateUtc,
              vendorName: null,
              isActive: true,
              createdAt: expenseDateUtc,
              lastUpdated: updatedAtUtc,
            ),
          ],
        );

        final Map<String, dynamic> jsonMap = originalPayload.toJson();
        final String encodedJson = jsonEncode(jsonMap);

        final Map<String, dynamic> decodedMap =
            jsonDecode(encodedJson) as Map<String, dynamic>;
        final SyncPayload restoredPayload = SyncPayload.fromJson(decodedMap);

        expect(restoredPayload.senderDeviceId, originalPayload.senderDeviceId);

        expect(restoredPayload.serverTimestamp.isUtc, isTrue);
        expect(
          restoredPayload.serverTimestamp.difference(serverTimeUtc),
          Duration.zero,
        );

        expect(restoredPayload.lastSyncedAt, isNotNull);
        expect(restoredPayload.lastSyncedAt!.isUtc, isTrue);
        expect(
          restoredPayload.lastSyncedAt!.difference(lastSyncedUtc),
          Duration.zero,
        );

        expect(restoredPayload.expenses.length, 1);
        final restoredExpense = restoredPayload.expenses.first;
        final originalExpense = originalPayload.expenses.first;
        expect(restoredExpense.remoteId, originalExpense.remoteId);
        expect(restoredExpense.title, originalExpense.title);
        expect(restoredExpense.amount, originalExpense.amount);
        expect(restoredExpense.category, originalExpense.category);
        expect(restoredExpense.vendorName, isNull);
        expect(restoredExpense.notes, originalExpense.notes);
        expect(restoredExpense.isActive, isTrue);
        expect(restoredExpense.lastUpdated!.isUtc, isTrue);
        expect(
          restoredExpense.lastUpdated!.difference(updatedAtUtc),
          Duration.zero,
        );
      },
    );

    test('handles null lastSyncedAt cleanly without throwing', () {
      final serverTimeUtc = DateTime.utc(2026, 12, 13, 3, 0, 0);

      final payload = SyncPayload(
        senderDeviceId: 'device-b',
        lastSyncedAt: null,
        serverTimestamp: serverTimeUtc,
        expenses: const [],
      );

      final jsonString = jsonEncode(payload.toJson());
      final restored = SyncPayload.fromJson(
        jsonDecode(jsonString) as Map<String, dynamic>,
      );

      expect(restored.lastSyncedAt, isNull);
      expect(restored.expenses, isEmpty);
      expect(restored.serverTimestamp.toUtc(), serverTimeUtc);
    });
  });
}
