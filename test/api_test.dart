import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:isit/app/api.dart';
import 'package:isit/app/app_state.dart';
import 'package:isit/app/models.dart';

void main() {
  test('image authorization is limited to the API origin', () {
    final api = ApiClient(
      baseUrl: 'https://temuunair-backend.onrender.com/api',
    )..token = 'test-token';

    expect(
      api.headersForUrl(
        'https://temuunair-backend.onrender.com/uploads/item.png',
      ),
      {'Authorization': 'Bearer test-token'},
    );
    expect(api.headersForUrl('https://cdn.example.com/item.png'), isEmpty);
    expect(
      api.headersForUrl('http://temuunair-backend.onrender.com/item.png'),
      isEmpty,
    );
    expect(api.headersForUrl('/uploads/item.png'), isEmpty);
  });

  test('report matches use the other side and its pair score', () async {
    final lost = {'id': 'TMU-1', 'type': 'lost'};
    final found = {'id': 'TMU-2', 'type': 'found'};
    final state = AppState(
      api: ApiClient(
        client: MockClient((request) async {
          expect(request.url.path, matches(r'^/api/reports/TMU-[12]/matches$'));
          return http.Response(
            jsonEncode({
              'data': {
                'items': [
                  {'lost': lost, 'found': found, 'score': 83},
                ],
              },
            }),
            200,
          );
        }),
      ),
    );
    addTearDown(state.dispose);

    final seekerMatches = await state.loadReportMatches(Report.fromJson(lost));
    final finderMatches = await state.loadReportMatches(Report.fromJson(found));
    expect(seekerMatches.single.id, 'TMU-2');
    expect(finderMatches.single.id, 'TMU-1');
    expect(seekerMatches.single.score, 83);
    expect(finderMatches.single.score, 83);
  });

  test('Hubungi pelapor opens the live chat without an ownership form', () async {
    final state = AppState(
      api: ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/reports/TMU-2/contact');
          expect(jsonDecode(request.body), {'relatedReportId': 'TMU-1'});
          return http.Response('{"data":{"id":"42","myRole":"owner"}}', 201);
        }),
      ),
    );
    addTearDown(state.dispose);

    await state.contactReporter('TMU-2', relatedReportId: 'TMU-1');
    expect(state.route, 'chat-room:42');
    expect(state.conversations.single.id, '42');
  });
}
