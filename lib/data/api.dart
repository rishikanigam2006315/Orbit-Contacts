import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../domain/contact.dart';

enum Problem implements Exception { offline, timeout, server, format }

abstract interface class Remote {
  Future<(List<Contact>, bool)> page(String q, int skip);
  Future<void> send(Entry entry);
}

class Api implements Remote {
  final http.Client client;
  Api(this.client);
  Future<Json> request(
    String method,
    String path, {
    Json? body,
    Map<String, String>? params,
  }) async {
    try {
      final req = http.Request(
        method,
        Uri.https('dummyjson.com', '/users$path', params),
      );
      if (body != null) {
        req.headers['Content-Type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final response = await client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Problem.server;
      }
      return jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    } on TimeoutException {
      throw Problem.timeout;
    } on IOException {
      throw Problem.offline;
    } on http.ClientException {
      throw Problem.offline;
    } on FormatException {
      throw Problem.format;
    } on TypeError {
      throw Problem.format;
    }
  }

  @override
  Future<(List<Contact>, bool)> page(String q, int skip) async {
    final data = await request(
      'GET',
      q.isEmpty ? '' : '/search',
      params: {
        if (q.isNotEmpty) 'q': q,
        'limit': '20',
        'skip': '$skip',
        'select': 'id,firstName,lastName,email,phone,image,address,company',
      },
    );
    try {
      final list =
          (data['users'] as List).map((v) => Contact.fromJson(v)).toList();
      if (list.any((c) => c.id.isEmpty)) throw Problem.format;
      return (
        list,
        list.isNotEmpty && skip + list.length < (data['total'] as int),
      );
    } on TypeError {
      throw Problem.format;
    }
  }

  @override
  Future<void> send(Entry e) async {
    final c = e.person;
    final body = c.toJson()..remove('id');
    switch (e.action) {
      case ActionType.add:
        await request('POST', '/add', body: body);
      case ActionType.update:
        await request('PUT', '/${c.id}', body: body);
      case ActionType.remove:
        await request('DELETE', '/${c.id}');
      case null:
        throw StateError('Missing mutation');
    }
  }
}
