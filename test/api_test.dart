import 'package:flutter_test/flutter_test.dart';

import 'package:isit/app/api.dart';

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
}
