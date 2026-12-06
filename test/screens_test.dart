import 'package:flutter_test/flutter_test.dart';

import 'package:isit/app/app_state.dart';
import 'package:isit/app/api.dart';
import 'package:isit/app/models.dart';
import 'package:isit/main.dart';

import 'test_api.dart';

void main() {
  testWidgets('every route renders without layout errors', (tester) async {
    final state = AppState(api: ApiClient(client: createTestApiClient()));
    state.session = Role.user;
    state.stack = ['home'];

    await tester.pumpWidget(TemuApp(state: state));
    await tester.pump(const Duration(milliseconds: 1900));

    const userRoutes = [
      'home',
      'my-reports',
      'search',
      'search:tumbler',
      'report',
      'report-lost',
      'report-found',
      'report-success',
      'item:TMU-2481',
      'chat',
      'chat-room',
      'chat-room:rani',
      'chat-empty',
      'appointment',
      'appointment-confirm',
      'qr-code',
      'qr-scanner',
      'qr-error',
      'handover-complete',
      'notifications',
      'profile',
      'session-expired',
      'logout',
      'report-suspicious',
      'my-lost',
      'my-found',
      'saved',
      'transactions',
      'handovers',
      'edit-profile',
      'settings',
      'help',
      'privacy',
      'about',
    ];

    const adminRoutes = [
      'admin-dashboard',
      'admin-tools',
      'admin-reports',
      'admin-lost',
      'admin-found',
      'admin-create-report',
      'admin-report:TMU-2481',
      'admin-edit-report:TMU-2481',
      'admin-inventory',
      'admin-incoming',
      'admin-item:INV-091',
      'admin-register',
      'admin-retrieval',
      'admin-users',
      'admin-user:0',
      'admin-analytics',
      'admin-statistics',
      'admin-matching',
      'admin-profile',
      'admin-settings',
      'admin-logs',
      'admin-more',
      'admin-logout',
    ];

    final failures = <String>[];

    Future<void> check(String route, Role role) async {
      state.session = role;
      state.stack = [route];
      state.refresh();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final error = tester.takeException();
      if (error != null) {
        failures.add('$route -> $error');
      }
    }

    for (final route in userRoutes) {
      await check(route, Role.user);
    }
    for (final route in adminRoutes) {
      await check(route, Role.admin);
    }

    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
