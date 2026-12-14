import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:isit/app/app_state.dart';
import 'package:isit/app/api.dart';
import 'package:isit/app/models.dart';
import 'package:isit/app/photo_color.dart';
import 'package:isit/screens/admin_screens.dart';
import 'package:isit/screens/claims_screens.dart';
import 'package:isit/main.dart';
import 'package:isit/screens/chat_screens.dart';
import 'package:isit/screens/user_screens.dart';

import 'test_api.dart';

void main() {
  testWidgets('temuan UNO: kondisi dan ciri khusus wajib sebelum tinjau', (
    tester,
  ) async {
    final submissions = <Map<String, dynamic>>[];
    final state =
        AppState(
            api: ApiClient(
              client: MockClient((req) async {
                if (req.url.path.endsWith('/uploads')) {
                  return http.Response('{"data":{"id":1}}', 201);
                }
                if (req.url.path.endsWith('/reports')) {
                  submissions.add(jsonDecode(req.body));
                  return http.Response(
                    '{"error":"Data yang dikirim tidak valid.","details":{"issues":[{"path":"locationId","message":"Lokasi tidak ditemukan."}]}}',
                    422,
                  );
                }
                expect(req.url.path, endsWith('/ai/autofill'));
                return http.Response(
                  '{"data":{"available":true,"suggestions":{"name":"Uno Standar","categoryId":1,"colorCode":"merah"}}}',
                  200,
                );
              }),
            ),
          )
          ..meta = AppMeta.fromJson({
            'categories': [
              {'id': 1, 'name': 'Lainnya'},
            ],
            'colors': [
              {'code': 'merah', 'label': 'Merah'},
            ],
            'conditions': [
              {'code': 'rusak_ringan', 'label': 'Rusak ringan'},
            ],
            'locations': [
              {'id': 38, 'name': 'FST UNAIR'},
            ],
          });
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReportForm(
            state: state,
            type: ReportType.found,
            pickPhoto: (_) async => XFile.fromData(
              base64Decode(
                'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFAAH/MI9HOwAAAABJRU5ErkJggg==',
              ),
              name: 'uno.png',
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      final item = find.text(label).last;
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tap('Ambil foto atau pilih dari galeri');
    await tap('Pilih dari galeri');
    await tap('Lanjutkan');
    expect(find.text('Pilih kondisi barang temuan.'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>).last);
    await tester.pumpAndSettle();
    await tap('Rusak ringan');
    await tap('Lanjutkan');
    expect(
      find.text('Ciri khusus untuk verifikasi, wajib diisi'),
      findsOneWidget,
    );
    final location = find.byType(DropdownButton<String>);
    await tester.ensureVisible(location);
    await tester.tap(location);
    await tester.pumpAndSettle();
    await tap('FST UNAIR');
    await tap('Pilih tanggal');
    await tap('OK');
    await tap('Pilih waktu');
    await tap('OK');
    await tester.enterText(find.byType(TextField).first, 'Kartu UNO merah');
    await tester.enterText(find.byType(TextField).last, '   ');
    await tap('Lanjutkan');
    expect(find.text('Ciri khusus barang temuan wajib diisi.'), findsOneWidget);
    expect(find.text('Kirim laporan'), findsNothing);
    expect(submissions, isEmpty);
    await tester.enterText(find.byType(TextField).last, 'Stiker belakang');
    await tester.pump();
    expect(find.text('Ciri khusus barang temuan wajib diisi.'), findsNothing);
    await tap('Lanjutkan');
    await tap('Kirim laporan');
    expect(submissions.single['ciriKhusus'], 'Stiker belakang');
    expect(submissions.single['condition'], 'rusak_ringan');
    expect(find.text('Lokasi tidak ditemukan.'), findsOneWidget);
  });

  testWidgets('gagal memuat transaksi tidak dianggap riwayat kosong', (
    tester,
  ) async {
    var attempts = 0;
    final state = AppState(
      api: ApiClient(
        client: MockClient((req) async {
          return ++attempts == 1
              ? http.Response('', 503)
              : http.Response('{"data":[]}', 200);
        }),
      ),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HandoversScreen(state: state)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Belum ada serah terima'), findsNothing);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada serah terima'), findsOneWidget);
  });

  testWidgets('admin mendapat rincian isian temuan yang belum lengkap', (
    tester,
  ) async {
    final state = AppState(api: ApiClient(client: createTestApiClient()));
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminCreateReport(state: state)),
      ),
    );
    await tester.ensureVisible(find.text('Simpan laporan'));
    await tester.tap(find.text('Simpan laporan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ciri khusus, kondisi barang'), findsOneWidget);
    expect(find.text('Kondisi barang, wajib diisi'), findsOneWidget);
  });

  for (final path
      in (Platform.environment['KEY_PHOTOS'] ?? '')
          .split(';')
          .where((p) => p.isNotEmpty)) {
    test(
      'warna objek kunci ${path.split(Platform.pathSeparator).last}',
      () async {
        expect(
          await suggestPhotoColor(await File(path).readAsBytes()),
          'hitam',
        );
      },
    );
  }

  testWidgets('chat dari beranda menautkan hanya laporan yang dipilih', (
    tester,
  ) async {
    final found = {
      'id': 'TMU-2505',
      'type': 'found',
      'status': 'potensi_cocok',
    };
    final contacts = <String>[];
    final state = AppState(
      api: ApiClient(
        client: MockClient((req) async {
          if (req.url.path.endsWith('/contact')) {
            contacts.add(jsonDecode(req.body)['relatedReportId']);
            return http.Response('{"data":{"id":"7"}}', 201);
          }
          if (req.url.path.endsWith('/me/reports')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'items': [
                    {
                      'id': 'TMU-2501',
                      'name': 'Lama',
                      'type': 'lost',
                      'status': 'selesai',
                    },
                    {
                      'id': 'TMU-2502',
                      'name': 'Dompet',
                      'type': 'lost',
                      'status': 'aktif',
                    },
                    {
                      'id': 'TMU-2504',
                      'name': 'Kunci',
                      'type': 'lost',
                      'status': 'potensi_cocok',
                    },
                  ],
                },
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'data': found}), 200);
        }),
      ),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ItemDetail(state: state, report: Report.fromJson(found)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hubungi pelapor'));
    await tester.tap(find.text('Hubungi pelapor'));
    await tester.pumpAndSettle();
    expect(find.text('Lama'), findsNothing);
    expect(contacts, isEmpty);
    await tester.tap(find.text('Kunci'));
    await tester.pumpAndSettle();
    expect(contacts, ['TMU-2504']);
  });

  testWidgets('hanya pemilik yang belum menilai melihat bintang', (
    tester,
  ) async {
    final state = AppState(api: ApiClient(client: createTestApiClient()));
    addTearDown(state.dispose);
    for (final role in ['holder', 'admin', 'owner']) {
      state.activeHandover = Handover.fromJson({
        'status': 'selesai',
        'myRole': role,
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HandoverComplete(state: state)),
        ),
      );
      expect(find.text('★'), role == 'owner' ? findsNWidgets(5) : findsNothing);
    }
  });

  testWidgets('batal nonaktifkan inventaris tidak mengirim permintaan', (
    tester,
  ) async {
    var requests = 0;
    final state = AppState(
      api: ApiClient(
        client: MockClient((req) async {
          requests++;
          return http.Response('{}', 400);
        }),
      ),
    );
    addTearDown(state.dispose);
    final item = InventoryItem.fromJson({
      'id': 'INV-100',
      'name': 'Kunci',
      'status': 'tersimpan',
      'canManage': true,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminItemDetail(state: state, item: item),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Nonaktifkan barang'));
    await tester.tap(find.text('Nonaktifkan barang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(requests, 0);
  });

  test('kembali dari percakapan menuju profil', () {
    final state = AppState(api: ApiClient(client: createTestApiClient()))
      ..session = Role.user
      ..stack = ['profile'];
    state.go('chat');
    expect(state.route, 'chat');
    state.back();
    expect(state.route, 'profile');
  });

  testWidgets('pilihan foto laporan bisa dibatalkan tanpa unggah', (
    tester,
  ) async {
    final state = AppState(api: ApiClient(client: createTestApiClient()));
    addTearDown(state.dispose);
    for (final type in [ReportType.lost, ReportType.found]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReportForm(state: state, type: type),
          ),
        ),
      );
      final photo = find.text('Ambil foto atau pilih dari galeri');
      await tester.ensureVisible(photo);
      await tester.tap(photo);
      await tester.pumpAndSettle();
      expect(find.text('Ambil foto dengan kamera'), findsOneWidget);
      expect(find.text('Pilih dari galeri'), findsOneWidget);
      await tester.tap(find.text('Batal').last);
      await tester.pumpAndSettle();
      expect(find.text('Pilih dari galeri'), findsNothing);
      expect(photo, findsOneWidget);
    }
  });

  testWidgets('penemu confirms the appointment and can open the scanner', (
    tester,
  ) async {
    final state =
        AppState(
            api: ApiClient(
              client: MockClient((request) async {
                expect(request.method, 'POST');
                expect(request.url.path, '/api/handovers/TRX-UNAIR-1/accept');
                return http.Response(
                  '{"data":{"id":"TRX-UNAIR-1","status":"terjadwal",'
                  '"statusLabel":"Terjadwal","canScan":true}}',
                  200,
                );
              }),
            ),
          )
          ..activeHandover = Handover.fromJson({
            'id': 'TRX-UNAIR-1',
            'status': 'menunggu_konfirmasi',
            'canAccept': true,
          });
    addTearDown(state.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppointmentConfirm(state: state)),
      ),
    );
    await tester.ensureVisible(find.text('Setujui jadwal'));
    await tester.tap(find.text('Setujui jadwal'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pindai QR'));
    await tester.tap(find.text('Pindai QR'));
    await tester.pumpAndSettle();
    expect(state.route, 'qr-scanner');
    await tester.pump(const Duration(seconds: 3));
  });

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
