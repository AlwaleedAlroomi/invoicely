import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:invoicely/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:invoicely/features/sync/domain/models/sync_payload.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

class LocalSyncServer {
  LocalSyncServer({
    required SyncLocalDatasource localDatasource,
    required String deviceId,
  }) : _localDatasources = localDatasource,
       _deviceId = deviceId;

  final SyncLocalDatasource _localDatasources;
  final String _deviceId;

  HttpServer? _server;

  bool get isRunning => _server != null;

  int? get port => _server?.port;

  String? get hostAddress => _server?.address.address;

  Future<void> start({InternetAddress? address, int port = 0}) async {
    if (_server != null) {
      return;
    }
    final router = Router()
      ..get('/ping', _handlePing)
      ..post('/sync', _handleSync);

    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addHandler(router.call);

    _server = await shelf_io.serve(
      handler,
      address ?? InternetAddress.anyIPv4,
      port,
    );
  }

  Future<void> stop() async {
    final currentServer = _server;
    _server = null;
    if (currentServer != null) {
      await currentServer.close(force: true);
    }
  }

  Response _handlePing(Request request) {
    final body = jsonEncode({
      'status': 'ok',
      'deviceId': _deviceId,
      'serverTimestamp': DateTime.now().toUtc().toIso8601String(),
    });

    return Response.ok(
      body,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Future<Response> _handleSync(Request request) async {
    try {
      final rawBody = await request.readAsString();
      if (rawBody.trim().isEmpty) {
        return _badRequest('Request body is empty');
      }
      final decodedJson = jsonDecode(rawBody);
      if (decodedJson is! Map<String, dynamic>) {
        return _badRequest('Invalid JSON object');
      }

      final incomingPayload = SyncPayload.fromJson(decodedJson);

      final localExpenses = await _localDatasources.getModifiedExpenses(
        incomingPayload.lastSyncedAt,
      );

      await _localDatasources.mergeExpenses(incomingPayload.expenses);

      final resourcePayload = SyncPayload(
        senderDeviceId: _deviceId,
        lastSyncedAt: incomingPayload.lastSyncedAt?.toUtc(),
        serverTimestamp: DateTime.now().toUtc(),
        expenses: localExpenses,
      );

      return Response.ok(
        jsonEncode(resourcePayload.toJson()),
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    } on FormatException catch (e) {
      return _badRequest('Malformed JSON or date format: ${e.message}');
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': 'Sync failed', 'details': e.toString()}),
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    }
  }

  Future<String?> getLocalIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLinkLocal: false,
        type: InternetAddressType.IPv4,
      );
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (!addr.isLoopback && addr.type == InternetAddressType.IPv4) {
            return addr.address; // e.g., 192.168.1.10
          }
        }
      }
    } catch (e) {
      print(e);
    }
    return null;
  }

  Response _badRequest(String message) {
    return Response(
      HttpStatus.badRequest,
      body: jsonEncode({'error': message}),
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }
}
