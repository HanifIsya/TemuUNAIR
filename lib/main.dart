import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app/app_state.dart';
import 'app/icons.dart';
import 'app/models.dart';
import 'app/theme.dart';
import 'app/widgets.dart';
import 'screens/admin_screens.dart';
import 'screens/chat_screens.dart';
import 'screens/claims_screens.dart';
import 'screens/public_screens.dart';
import 'screens/user_screens.dart';

void main() {
  runApp(const TemuApp());
}

InventoryItem _placeholderItem(String id) => InventoryItem(
  id: id,
  reportId: '',
  name: 'Memuat barang…',
  image: '',
  storage: '-',
  condition: '-',
  status: '',
);

Report _placeholderReport(String id) => Report(
  id: id,
  type: ReportType.found,
  name: 'Memuat laporan…',
  category: '-',
  color: '-',
  location: '-',
  date: '-',
  description: '',
  status: '',
  owner: '-',
);

class TemuApp extends StatefulWidget {
  const TemuApp({super.key, this.state});

  final AppState? state;

  @override
  State<TemuApp> createState() => _TemuAppState();
}

class _TemuAppState extends State<TemuApp> {
  late final AppState _state;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _state = widget.state ?? AppState();
    if (widget.state == null) {
      _splashTimer = Timer(const Duration(milliseconds: 1800), () {
        _state.beginFromSplash();
      });
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Temu Unair',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AnimatedBuilder(
        animation: _state,
        builder: (context, _) => _buildRoot(context),
      ),
    );
  }

  Widget _buildRoot(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isMobile = size.width <= 600;
    final viewport = _buildViewport(context);

    if (isMobile) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(child: viewport),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFE8EDF5),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEEF4FB), Color(0xFFDCE5F1)],
          ),
        ),
        child: Center(
          child: Container(
            width: 430,
            height: math.min(900, size.height - 36),
            decoration: BoxDecoration(
              color: const Color(0xFF132039),
              borderRadius: BorderRadius.circular(44),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x3D1A3156),
                  blurRadius: 90,
                  offset: Offset(0, 40),
                ),
              ],
            ),
            padding: const EdgeInsets.all(9),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(35),
              child: ColoredBox(
                color: AppColors.bg,
                child: Column(
                  children: [
                    Container(
                      height: 26,
                      padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
                      color: Colors.white,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '9:41',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            'Temu UNAIR',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                          Text(
                            '● ◒',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: viewport),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildViewport(BuildContext context) {
    final canPop = _state.session != null && _state.stack.length > 1;
    return PopScope(
      canPop: !canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _state.session != null && _state.stack.length > 1) {
          _state.back();
        }
      },
      child: _state.session == null ? _publicScreen() : _sessionScreen(),
    );
  }

  Widget _publicScreen() {
    if (_state.publicRoute == 'splash') {
      return const SplashScreen();
    }
    return LoginScreen(state: _state);
  }

  Widget _sessionScreen() {
    final session = _state.session!;
    final route = _state.route;
    final isRoot = session == Role.user
        ? const [
            'home',
            'my-reports',
            'report',
            'chat',
            'profile',
          ].contains(route)
        : const [
            'admin-dashboard',
            'admin-tools',
            'admin-analytics',
            'admin-profile',
          ].contains(route);

    return Stack(
      fit: StackFit.expand,
      children: [
        _content(session, route),
        if (isRoot) BottomNav(role: session, route: route, onGo: _state.go),
        if (_state.toastText != null) ToastBar(text: _state.toastText!),
      ],
    );
  }

  Widget _content(Role session, String route) {
    if (session == Role.admin) {
      return _adminContent(route);
    }
    return _userContent(route);
  }

  Widget _userContent(String route) {
    if (route == 'home') return UserHome(state: _state);
    if (route == 'my-reports') return MyReports(state: _state);
    if (route.startsWith('search')) {
      final query = route.contains(':')
          ? route.substring(route.indexOf(':') + 1)
          : '';
      return SearchPage(state: _state, initialQuery: query);
    }
    if (route == 'report') return ReportChoice(state: _state);
    if (route == 'report-lost') {
      return ReportForm(state: _state, type: ReportType.lost);
    }
    if (route == 'report-found') {
      return ReportForm(state: _state, type: ReportType.found);
    }
    if (route == 'report-success') return _ReportSuccess(state: _state);
    if (route.startsWith('item:')) {
      final parts = route.split(':');
      final id = parts[1];
      final report = _state.reportById(id) ?? _placeholderReport(id);
      return ItemDetail(
        key: ValueKey(route),
        state: _state,
        report: report,
        relatedReportId: parts.length > 2 ? parts[2] : null,
      );
    }
    if (route == 'chat') return ChatList(state: _state);
    if (route.startsWith('chat-room')) {
      final requestedId = route.contains(':')
          ? route.substring(route.indexOf(':') + 1)
          : _state.activeConversationId;
      final id =
          requestedId ??
          (_state.conversations.isEmpty ? null : _state.conversations.first.id);
      if (id == null) return ChatList(state: _state);
      return ChatRoom(key: ValueKey(id), state: _state, conversationId: id);
    }
    if (route == 'chat-empty') {
      return _SimplePage(
        state: _state,
        title: 'Percakapan',
        child: EmptyState(
          icon: 'chat',
          title: 'Belum ada pesan',
          text: 'Mulai percakapan untuk membahas detail barang.',
          action: 'Lihat percakapan',
          onAction: () => _state.go('chat'),
        ),
      );
    }
    if (route == 'appointment') return AppointmentFlow(state: _state);
    if (route == 'appointment-confirm') {
      return AppointmentConfirm(state: _state);
    }
    if (route == 'qr-code') return QRPage(state: _state);
    if (route == 'qr-scanner') return ScannerScreen(state: _state);
    if (route == 'qr-error') return _QrError(state: _state);
    if (route == 'handover-complete') return HandoverComplete(state: _state);
    if (route == 'notifications') return NotificationsScreen(state: _state);
    if (route == 'profile') return ProfileScreen(state: _state);
    if (route == 'session-expired') return _SessionExpired(state: _state);
    if (route == 'logout' || route == 'admin-logout') {
      return _LogoutPage(state: _state);
    }
    if (route == 'report-suspicious') return _ReportSuspicious(state: _state);
    if (route == 'claims') return ClaimsScreen(state: _state);
    if (route == 'handovers' || route == 'transactions') {
      return HandoversScreen(state: _state);
    }
    if (route == 'edit-profile') return ProfileEditScreen(state: _state);
    return GenericUserPage(state: _state, route: route);
  }

  Widget _adminContent(String route) {
    if (route == 'chat' ||
        route.startsWith('chat-room:') ||
        route.startsWith('appointment') ||
        route.startsWith('qr-') ||
        route == 'handover-complete' ||
        route == 'handovers' ||
        route == 'notifications') {
      return _userContent(route);
    }
    if (route == 'admin-dashboard') return AdminDashboard(state: _state);
    if (route == 'admin-tools') return AdminTools(state: _state);
    if (route == 'admin-reports' ||
        route == 'admin-lost' ||
        route == 'admin-found') {
      return AdminReports(state: _state, route: route);
    }
    if (route == 'admin-create-report') return AdminCreateReport(state: _state);
    if (route.startsWith('admin-edit-report:')) {
      final id = route.substring(route.indexOf(':') + 1);
      final report = _state.reportById(id) ?? _placeholderReport(id);
      return AdminEditReport(state: _state, report: report);
    }
    if (route.startsWith('admin-report:')) {
      final id = route.substring(route.indexOf(':') + 1);
      final report = _state.reportById(id) ?? _placeholderReport(id);
      return AdminReportDetail(state: _state, report: report);
    }
    if (route == 'admin-inventory' || route == 'admin-incoming') {
      return AdminInventory(state: _state, route: route);
    }
    if (route.startsWith('admin-item:')) {
      final id = route.substring(route.indexOf(':') + 1);
      final item = _state.inventory.firstWhere(
        (i) => i.id == id,
        orElse: () => _placeholderItem(id),
      );
      return AdminItemDetail(state: _state, item: item);
    }
    if (route == 'admin-register') {
      return AdminForm(state: _state, title: 'Registrasi barang fisik');
    }
    if (route == 'admin-retrieval') {
      return AdminForm(
        state: _state,
        title: 'Proses pengambilan barang',
        retrieval: true,
      );
    }
    if (route == 'admin-users') return AdminUsers(state: _state);
    if (route.startsWith('admin-user:')) {
      final id = int.tryParse(route.substring(route.indexOf(':') + 1)) ?? 0;
      return AdminUserDetail(state: _state, userId: id);
    }
    if (route == 'admin-analytics') return AdminAnalytics(state: _state);
    if (route == 'admin-statistics') {
      return AdminAnalytics(state: _state, statistics: true);
    }
    if (route == 'admin-matching') return MatchingConfig(state: _state);
    if (route == 'admin-profile' ||
        route == 'admin-settings' ||
        route == 'admin-logs' ||
        route == 'admin-more') {
      return AdminMore(state: _state, route: route);
    }
    if (route == 'admin-logout') return _LogoutPage(state: _state);
    return AdminDashboard(state: _state);
  }
}

class _SimplePage extends StatelessWidget {
  const _SimplePage({
    required this.state,
    required this.title,
    required this.child,
  });

  final AppState state;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(title: title, back: true, onBack: state.back),
          child,
        ],
      ),
    );
  }
}

class _CenterFlow extends StatelessWidget {
  const _CenterFlow({required this.state, required this.children});

  final AppState state;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ReportSuccess extends StatelessWidget {
  const _ReportSuccess({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _CenterFlow(
      state: state,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: const BoxDecoration(
            color: Color(0xFFE7F6F0),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0xFFF2F6FC), spreadRadius: 10)],
          ),
          alignment: Alignment.center,
          child: const TIcon('check', size: 48, color: Color(0xFF237B58)),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('LAPORAN TERKIRIM', style: kOverline)),
        const SizedBox(height: 12),
        const Text(
          'Laporan berhasil dibuat',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Laporan sudah dipublikasikan. Kamu akan menerima notifikasi jika ada kecocokan atau pesan baru.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: const Column(
            children: [
              RowItem(a: 'Status', b: 'Menunggu verifikasi'),
              RowItem(a: 'Akses', b: 'Aktivitas profil'),
              RowItem(a: 'Notifikasi', b: 'Aktif'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TButton(label: 'Kembali ke beranda', onTap: () => state.go('home')),
        const SizedBox(height: 8),
        TButton(
          kind: 'ghost',
          label: 'Lihat laporan saya',
          onTap: () => state.go(
            state.reports.first.type == ReportType.lost
                ? 'my-lost'
                : 'my-found',
          ),
        ),
      ],
    );
  }
}

class _QrError extends StatelessWidget {
  const _QrError({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _CenterFlow(
      state: state,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: const BoxDecoration(
            color: Color(0xFFFDECEE),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0xFFF2F6FC), spreadRadius: 10)],
          ),
          alignment: Alignment.center,
          child: const TIcon('close', size: 44, color: Color(0xFFBF4651)),
        ),
        const SizedBox(height: 16),
        const Text(
          'QR tidak valid',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Kode mungkin sudah digunakan, kedaluwarsa, atau bukan untuk transaksi ini.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        TButton(label: 'Coba pindai lagi', onTap: () => state.go('qr-scanner')),
        const SizedBox(height: 8),
        TButton(
          kind: 'ghost',
          label: 'Hubungi pihak terkait',
          onTap: () => state.go(
            state.activeConversationId == null
                ? 'chat'
                : 'chat-room:${state.activeConversationId}',
          ),
        ),
      ],
    );
  }
}

class _SessionExpired extends StatelessWidget {
  const _SessionExpired({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _CenterFlow(
      state: state,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: const BoxDecoration(
            color: Color(0xFFEAF2FF),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0xFFF2F6FC), spreadRadius: 10)],
          ),
          alignment: Alignment.center,
          child: const TIcon('clock', size: 44, color: AppColors.blue),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('SESI BERAKHIR', style: kOverline)),
        const SizedBox(height: 12),
        const Text(
          'Silakan masuk kembali',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Demi keamanan, sesi akun berakhir setelah tidak aktif. Masuk kembali untuk melanjutkan.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        TButton(label: 'Masuk kembali', onTap: state.expireSession),
      ],
    );
  }
}

class _LogoutPage extends StatelessWidget {
  const _LogoutPage({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _CenterFlow(
      state: state,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: const BoxDecoration(
            color: Color(0xFFEAF2FF),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0xFFF2F6FC), spreadRadius: 10)],
          ),
          alignment: Alignment.center,
          child: const TIcon('logout', size: 42, color: AppColors.blue),
        ),
        const SizedBox(height: 16),
        const Text(
          'Keluar dari akun?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Kamu akan keluar dari akun Temu UNAIR dan dapat masuk kembali kapan saja.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        TButton(kind: 'danger', label: 'Ya, keluar', onTap: state.logout),
        const SizedBox(height: 8),
        TButton(kind: 'ghost', label: 'Batalkan', onTap: state.back),
      ],
    );
  }
}

class _ReportSuspicious extends StatefulWidget {
  const _ReportSuspicious({required this.state});

  final AppState state;

  @override
  State<_ReportSuspicious> createState() => _ReportSuspiciousState();
}

class _ReportSuspiciousState extends State<_ReportSuspicious> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            title: 'Laporkan informasi',
            back: true,
            onBack: widget.state.back,
          ),
          const InfoNote(
            text: 'Bantu kami menjaga keamanan komunitas. Laporan akan ditinjau oleh petugas Lost & Found.',
            icon: 'shield',
          ),
          const SizedBox(height: 16),
          TField(
            label: 'Alasan pelaporan',
            child: TextField(
              controller: _reason,
              maxLines: 4,
              decoration: tInputDecoration(
                hint: 'Jelaskan informasi yang mencurigakan...',
              ),
            ),
          ),
          const SizedBox(height: 20),
          TButton(
            label: 'Kirim laporan',
            onTap: () {
              widget.state.back();
              widget.state.showToast(
                'Laporan diterima dan akan ditinjau petugas.',
              );
            },
          ),
        ],
      ),
    );
  }
}
