import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:invoicely/features/sync/domain/models/sync_payload.dart';

class SyncException implements Exception {
  SyncException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode != null
      ? 'SyncException ($statusCode): $message'
      : 'SyncException: $message';
}

class LocalSyncClient {
  LocalSyncClient({
    http.Client? client,
    this.pingTime = const Duration(seconds: 3),
    this.syncTime = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration pingTime;
  final Duration syncTime;

  Uri _buildUri(String host, String path) {
    var normalized = host.trim();
    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      normalized = 'http://$normalized';
    }
    if (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }

    return Uri.parse('$normalized$path');
  }

  Future<bool> ping(String host) async {
    try {
      final uri = _buildUri(host, '/ping');
      final response = await _client.get(uri).timeout(pingTime);
      print('done ping');
      return response.statusCode == HttpStatus.ok;
    } on TimeoutException {
      return false;
    } on SocketException catch (e) {
      print(e.message);
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<String> fetchPeerId(String host) async {
    try {
      final uri = _buildUri(host, '/ping');
      final response = await _client.get(uri).timeout(pingTime);
      if (response.statusCode != HttpStatus.ok) {
        throw SyncException('Ping failed', statusCode: response.statusCode);
      }

      final body = jsonDecode(response.body);
      final id = body is Map<String, dynamic> ? body['deviceId'] : null;
      if (id is! String || id.isEmpty) {
        throw SyncException('Host did not send a device id');
      }
      return id;
    } on TimeoutException {
      throw SyncException('Connection to host timed out');
    } on SocketException {
      throw SyncException('Could not reach the host');
    } on FormatException {
      throw SyncException('Invalid ping response');
    }
  }

  Future<SyncPayload> sync(String host, SyncPayload syncPayload) async {
    try {
      final uri = _buildUri(host, '/sync');
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode(syncPayload),
          )
          .timeout(syncTime);

      if (response.statusCode != HttpStatus.ok) {
        throw SyncException("sync failed: ${response.body}");
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw SyncException('Invalid JSON response from server');
      }

      return SyncPayload.fromJson(decoded);
    } on TimeoutException {
      throw SyncException("Connection to host timed out");
    } on SocketException {
      throw SyncException(
        "Could not reach the host. Check the IP address and network",
      );
    } on FormatException catch (e) {
      throw SyncException('Failed to parse response data: ${e.message}');
    }
  }

  void dispose() {
    _client.close();
  }
}
