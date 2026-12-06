import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:isit/app/api.dart';
import 'package:isit/app/app_state.dart';
import 'package:isit/main.dart';

import 'test_api.dart';

void main() {
  testWidgets('Temu UNAIR app boots', (WidgetTester tester) async {
    await tester.pumpWidget(const TemuApp());
    await tester.pump();

    expect(find.byType(TemuApp), findsOneWidget);
  });

  testWidgets('login reaches user home', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(api: ApiClient(client: createTestApiClient()))
      ..publicRoute = 'login';
    await tester.pumpWidget(TemuApp(state: state));
    await tester.pump();

    expect(find.text('Selamat Datang di Temu UNAIR!'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '042211533001');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.ensureVisible(find.text('Masuk'));
    await tester.pump();
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump();

    expect(find.textContaining('Halo, Maysha'), findsOneWidget);
  });
}
