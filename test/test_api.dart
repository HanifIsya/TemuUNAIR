import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Client createTestApiClient() => MockClient((request) async {
  Object data = <String, dynamic>{};
  if (request.url.path.endsWith('/auth/login')) {
    data = {
      'token': 'test-token',
      'user': {
        'id': 3,
        'nimNip': '042211533001',
        'name': 'Maysha Putri',
        'initials': 'MP',
        'role': 'user',
        'status': 'aktif',
        'statusLabel': 'Aktif',
        'verified': true,
      },
    };
  } else if (request.url.path.endsWith('/reports') ||
      request.url.path.endsWith('/recommendations') ||
      request.url.path.endsWith('/saved') ||
      request.url.path.endsWith('/notifications') ||
      request.url.path.endsWith('/conversations') ||
      request.url.path.endsWith('/handovers') ||
      request.url.path.endsWith('/claims') ||
      request.url.path.endsWith('/inventory') ||
      request.url.path.endsWith('/users') ||
      request.url.path.endsWith('/flags') ||
      request.url.path.endsWith('/activity-logs') ||
      request.url.path.endsWith('/categories')) {
    data = <Object>[];
  } else if (request.url.path.endsWith('/messages')) {
    data = {'items': <Object>[], 'hasMore': false};
  }

  return http.Response(
    jsonEncode({'data': data}),
    200,
    headers: const {'content-type': 'application/json'},
  );
});
