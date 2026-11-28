import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/theme.dart';
import '../app/utils.dart';
import '../app/widgets.dart';
import 'user_screens.dart' show ProfileGroup, Segmented;

Widget _page(List<Widget> children) {
  return SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class AdminHeader extends StatelessWidget {
  const AdminHeader({
    super.key,
    required this.title,
    this.back = false,
    this.onBack,
    this.go,
  });

  final String title;
  final bool back;
  final VoidCallback? onBack;
  final ValueChanged<String>? go;

  @override
  Widget build(BuildContext context) {
    return AppHeader(
      title: title,
      back: back,
      onBack: onBack,
      action: go != null
          ? AdminChip(onTap: () => go!('admin-profile'))
          : const AdminChip(),
    );
  }
}

class AdminDashboard extends StatelessWidget {
  const AdminDashboard({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final reports = state.reports;
    return _page([
      AdminHeader(title: 'Dashboard', go: state.go),
      const TBadge('KAMPUS B • SURABAYA', tone: 'blue'),
      const SizedBox(height: 10),
      const Text(
        'Selamat pagi, Admin Putri',
        style: TextStyle(
          fontSize: 27,
          height: 1.2,
          letterSpacing: -0.8,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      const SizedBox(height: 5),
      const Padding(
        padding: EdgeInsets.only(bottom: 17),
        child: Text(
          'Ringkasan operasional Lost & Found hari ini.',
          style: TextStyle(fontSize: 13, color: AppColors.muted),
        ),
      ),
      Tap(
        onTap: () => state.go('admin-analytics'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 155),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: AppGradients.successRate,
            borderRadius: BorderRadius.circular(21),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tingkat keberhasilan',
                      style: TextStyle(fontSize: 12, color: Color(0xFFD8E5F8)),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      '84%',
                      style: TextStyle(
                        fontSize: 33,
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      '+6,2% dari bulan lalu',
                      style: TextStyle(fontSize: 12, color: AppColors.yellow),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 84,
                height: 84,
                child: CustomPaint(
                  painter: _DonutPainter(),
                  child: const Center(
                    child: Text(
                      '84%',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _kpi(
              'search',
              '64',
              'Barang hilang',
              'admin-lost',
              const Color(0xFFFDECEE),
              const Color(0xFFC04E59),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: _kpi(
              'box',
              '72',
              'Barang ditemukan',
              'admin-found',
              const Color(0xFFE2F6F1),
              const Color(0xFF1A8D84),
            ),
          ),
        ],
      ),
      const SizedBox(height: 9),
      Row(
        children: [
          Expanded(
            child: _kpi(
              'shield',
              '42',
              'Laporan aktif',
              'admin-reports',
              const Color(0xFFF0EBFF),
              const Color(0xFF8364BD),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: _kpi(
              'users',
              '1.238',
              'Pengguna',
              'admin-users',
              const Color(0xFFFFF4C2),
              const Color(0xFFA57E00),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF3EFFF), Color(0xFFEAF6FF)],
          ),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFDDD9F2)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tren laporan bulanan',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    '136 laporan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 52,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final n in [35, 52, 44, 68, 57, 82, 73])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: Container(
                        width: 8,
                        height: 52 * n / 100,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFF8A70CF), Color(0xFF367BD1)],
                          ),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Tap(
              onTap: () => state.go('admin-analytics'),
              child: const Row(
                children: [
                  Text(
                    'Detail',
                    style: TextStyle(
                      color: AppColors.blue,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TIcon('next', size: 15, color: AppColors.blue),
                ],
              ),
            ),
          ],
        ),
      ),
      SectionTitle(
        title: 'Butuh perhatian',
        action: 'Buka tools',
        onAction: () => state.go('admin-tools'),
      ),
      _task(
        'shield',
        '7 klaim menunggu verifikasi',
        '3 berprioritas tinggi',
        () => state.go('admin-report:${reports[2].id}'),
      ),
      const SizedBox(height: 8),
      _task(
        'box',
        '8 deposit fisik baru',
        'Perlu lokasi penyimpanan',
        () => state.go('admin-incoming'),
      ),
      const SectionTitle(title: 'Deposit fisik terbaru'),
      for (final report in reports.take(3))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Tap(
            onTap: () => state.go('admin-report:${report.id}'),
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  ItemThumb(report: report, width: 58, height: 58),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${report.location} • ${report.status}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const TIcon('next', size: 18, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _kpi(
    String icon,
    String value,
    String label,
    String route,
    Color bg,
    Color fg,
  ) {
    return Tap(
      onTap: () => state.go(route),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: TIcon(icon, size: 22, color: fg),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _task(String icon, String title, String subtitle, VoidCallback onTap) {
    return Tap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            TIcon(icon, size: 22, color: AppColors.blue),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const TIcon('next', size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 5;
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = Colors.white.withValues(alpha: 0.2);
    canvas.drawCircle(center, radius, bg);
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = AppColors.yellow;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 0.84,
      false,
      fg,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AdminTools extends StatelessWidget {
  const AdminTools({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(title: 'Tools Manajemen', go: state.go),
      const Text(
        'Kelola seluruh operasional Lost & Found dari satu tempat.',
        style: TextStyle(fontSize: 15, color: AppColors.muted),
      ),
      const SizedBox(height: 16),
      _tool(
        'reports',
        'file',
        'Manajemen Laporan',
        'Verifikasi, setujui, tolak, dan pantau laporan digital.',
        '42 memerlukan perhatian',
        const Color(0xFFDCEAFF),
        AppColors.blue,
        const [Color(0xFFFFFFFF), Color(0xFFEDF5FF)],
        () => state.go('admin-reports'),
      ),
      const SizedBox(height: 12),
      _tool(
        'inventory',
        'box',
        'Inventory',
        'Kelola deposit fisik, lokasi rak, kondisi, dan pengambilan.',
        '96 barang tersimpan',
        const Color(0xFFD8F1E8),
        const Color(0xFF1F8871),
        const [Color(0xFFFFFFFF), Color(0xFFE8F8F3)],
        () => state.go('admin-inventory'),
      ),
      const SizedBox(height: 12),
      _tool(
        'accounts',
        'users',
        'Manajemen Akun',
        'Cari pengguna, tinjau aktivitas, aktivasi, atau suspend akun.',
        '1.238 pengguna terdaftar',
        const Color(0xFFE8E0FB),
        const Color(0xFF7557B0),
        const [Color(0xFFFFFFFF), Color(0xFFF3EFFF)],
        () => state.go('admin-users'),
      ),
      const SectionTitle(title: 'Konfigurasi sistem'),
      Tap(
        onTap: () => state.go('admin-matching'),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4C9),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            children: [
              TIcon('sparkle', size: 22, color: Color(0xFF866800)),
              SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Minimum matching score',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Ambang rekomendasi saat ini 75%',
                      style: TextStyle(fontSize: 11, color: Color(0xFF77652E)),
                    ),
                  ],
                ),
              ),
              TIcon('next', size: 18, color: Color(0xFF866800)),
            ],
          ),
        ),
      ),
    ]);
  }

  Widget _tool(
    String id,
    String icon,
    String title,
    String subtitle,
    String foot,
    Color iconBg,
    Color iconColor,
    List<Color> gradient,
    VoidCallback onTap,
  ) {
    return Tap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 148),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: iconBg),
          boxShadow: const [
            BoxShadow(
              color: Color(0x141D385E),
              blurRadius: 28,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(19),
              ),
              alignment: Alignment.center,
              child: TIcon(icon, size: 34, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    foot,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: iconColor,
                    ),
                  ),
                ],
              ),
            ),
            const TIcon('next', size: 20, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class AdminReports extends StatefulWidget {
  const AdminReports({super.key, required this.state, required this.route});

  final AppState state;
  final String route;

  @override
  State<AdminReports> createState() => _AdminReportsState();
}

class _AdminReportsState extends State<AdminReports> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.state.adminReportQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.toLowerCase();
    final list = widget.state.reports.where((r) {
      final typeMatch =
          widget.route == 'admin-reports' ||
          (widget.route == 'admin-lost'
              ? r.type == ReportType.lost
              : r.type == ReportType.found);
      return typeMatch && r.name.toLowerCase().contains(query);
    }).toList();

    return _page([
      AdminHeader(
        title: 'Manajemen laporan',
        back: true,
        onBack: widget.state.back,
      ),
      TButton(
        onTap: () => widget.state.go('admin-create-report'),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TIcon('plus', size: 18, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Buat Laporan',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFE0E6EE)),
        ),
        child: Row(
          children: [
            const TIcon('search', size: 22, color: AppColors.ink),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                onChanged: (v) {
                  widget.state.adminReportQuery = v;
                  setState(() {});
                },
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Cari laporan...',
                  hintStyle: TextStyle(color: Color(0xFF8992A3), fontSize: 14),
                ),
              ),
            ),
            if (query.isNotEmpty)
              Tap(
                onTap: () {
                  _controller.clear();
                  widget.state.adminReportQuery = '';
                  setState(() {});
                },
                child: const TIcon('close', size: 20, color: AppColors.muted),
              )
            else
              const TIcon('filter', size: 20, color: AppColors.muted),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Segmented(
        options: const ['Semua', 'Hilang', 'Temuan'],
        value: widget.route == 'admin-lost'
            ? 'Hilang'
            : widget.route == 'admin-found'
            ? 'Temuan'
            : 'Semua',
        three: true,
        onChange: (v) {
          if (v == 'Semua' && widget.route != 'admin-reports') {
            widget.state.go('admin-reports');
          } else if (v == 'Hilang' && widget.route != 'admin-lost') {
            widget.state.go('admin-lost');
          } else if (v == 'Temuan' && widget.route != 'admin-found') {
            widget.state.go('admin-found');
          }
        },
      ),
      if (list.isEmpty)
        EmptyState(
          icon: 'file',
          title: 'Laporan tidak ditemukan',
          text: 'Ubah pencarian atau buat laporan baru.',
          action: 'Buat laporan',
          onAction: () => widget.state.go('admin-create-report'),
        )
      else
        for (final report in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (report.source != 'user')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5, left: 8),
                    child: TBadge(
                      report.source == 'deposit'
                          ? 'Deposit fisik • Admin'
                          : 'Dibuat admin',
                      tone: 'yellow',
                      icon: 'shield',
                    ),
                  ),
                ReportCard(
                  report: report,
                  onOpen: () => widget.state.go('admin-report:${report.id}'),
                ),
              ],
            ),
          ),
    ]);
  }
}

class AdminCreateReport extends StatefulWidget {
  const AdminCreateReport({super.key, required this.state});

  final AppState state;

  @override
  State<AdminCreateReport> createState() => _AdminCreateReportState();
}

class _AdminCreateReportState extends State<AdminCreateReport> {
  String _type = 'found';
  String _source = 'deposit';
  String _category = '';
  String _location = '';
  String _date = '';
  String _time = '';
  String _condition = 'Baik';
  String _photo = '';
  bool _error = false;
  bool _saving = false;
  final _name = TextEditingController();
  final _color = TextEditingController();
  final _description = TextEditingController();
  final _characteristics = TextEditingController();
  final _notes = TextEditingController();
  final _storage = TextEditingController();

  @override
  void dispose() {
    for (final c in [
      _name,
      _color,
      _description,
      _characteristics,
      _notes,
      _storage,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _physical => _source == 'deposit';

  void _save() {
    final physical = _physical;
    final valid =
        _photo.isNotEmpty &&
        _name.text.isNotEmpty &&
        _category.isNotEmpty &&
        _color.text.isNotEmpty &&
        _location.isNotEmpty &&
        _date.isNotEmpty &&
        _time.isNotEmpty &&
        _description.text.isNotEmpty &&
        (!physical || _storage.text.isNotEmpty);
    if (!valid) {
      setState(() => _error = true);
      return;
    }
    setState(() => _saving = true);
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      final random = math.Random();
      final id = 'TMU-${random.nextInt(900) + 3000}';
      final inventoryId = physical ? 'INV-${random.nextInt(899) + 100}' : null;
      final report = Report(
        id: id,
        type: _type == 'lost' ? ReportType.lost : ReportType.found,
        name: _name.text,
        category: _category,
        color: _color.text,
        location: _location,
        date: '$_date, $_time',
        description:
            '${_description.text}${_characteristics.text.isNotEmpty ? ' Ciri khusus: ${_characteristics.text}' : ''}',
        status: physical ? 'Tersimpan di Lost & Found' : 'Menunggu verifikasi',
        image: _photo,
        owner: 'Admin Putri',
        source: physical ? 'deposit' : 'admin',
        inventoryId: inventoryId,
        adminNotes: _notes.text,
      );
      final item = physical
          ? InventoryItem(
              id: inventoryId!,
              reportId: id,
              name: _name.text,
              image: _photo,
              storage: _storage.text,
              condition: _condition,
              status: 'Tersimpan',
            )
          : null;
      widget.state.createAdminReport(report, item);
      widget.state.back();
      widget.state.showToast(
        item != null
            ? 'Laporan dan inventory fisik berhasil dibuat.'
            : 'Laporan admin berhasil dibuat.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(title: 'Buat laporan', back: true, onBack: widget.state.back),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFEAF2FF), Color(0xFFF2EDFF)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TIcon('file', size: 22, color: AppColors.blue),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Registrasi laporan oleh admin',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Laporan menggunakan struktur data yang sama dan akan langsung tampil di daftar.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      TField(
        label: 'Jenis laporan',
        child: Segmented(
          options: const ['Barang Hilang', 'Barang Ditemukan'],
          value: _type == 'lost' ? 'Barang Hilang' : 'Barang Ditemukan',
          onChange: (v) =>
              setState(() => _type = v == 'Barang Hilang' ? 'lost' : 'found'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Sumber laporan',
        child: _dropdown(
          _source,
          const ['user', 'deposit'],
          labels: const {
            'user': 'Dilaporkan Pengguna',
            'deposit': 'Dititipkan Langsung ke Admin',
          },
          onChanged: (v) => setState(() => _source = v),
        ),
      ),
      const SizedBox(height: 16),
      Tap(
        onTap: () => setState(() {
          _photo = _category == 'Dokumen'
              ? 'assets/images/student-id.png'
              : _category == 'Botol minum'
              ? 'assets/images/tumbler-blue.png'
              : 'assets/images/backpack-navy.png';
        }),
        child: DashedBox(
          child: Container(
            height: 180,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FBFF),
              borderRadius: BorderRadius.circular(17),
            ),
            clipBehavior: Clip.antiAlias,
            child: _photo.isNotEmpty
                ? Image.asset(_photo, fit: BoxFit.cover)
                : const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TIcon('camera', size: 32, color: AppColors.blue),
                      SizedBox(height: 6),
                      Text(
                        'Unggah foto barang',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Simulasikan kamera atau galeri',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                  ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Nama barang',
        child: TextField(
          controller: _name,
          decoration: tInputDecoration(hint: 'Contoh: Tas Ransel Navy'),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: TField(
              label: 'Kategori',
              child: _dropdown(_category, const [
                'Elektronik',
                'Dokumen',
                'Botol minum',
                'Tas',
                'Aksesori',
              ], onChanged: (v) => setState(() => _category = v)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TField(
              label: 'Warna dominan',
              child: TextField(
                controller: _color,
                decoration: tInputDecoration(hint: 'Contoh: Navy'),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Lokasi hilang / ditemukan',
        child: _dropdown(_location, const [
          'Kampus A',
          'Perpustakaan Kampus B',
          'FST UNAIR',
          'FISIP UNAIR',
          'Kampus C',
        ], onChanged: (v) => setState(() => _location = v)),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: TField(label: 'Tanggal', child: _dateField()),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TField(label: 'Waktu', child: _timeField()),
          ),
        ],
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Deskripsi',
        child: TextField(
          controller: _description,
          maxLines: 3,
          decoration: tInputDecoration(hint: 'Deskripsi barang...'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Ciri-ciri khusus',
        child: TextField(
          controller: _characteristics,
          maxLines: 2,
          decoration: tInputDecoration(hint: 'Ciri untuk verifikasi...'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Catatan admin',
        child: TextField(
          controller: _notes,
          maxLines: 2,
          decoration: tInputDecoration(hint: 'Catatan internal...'),
        ),
      ),
      if (_physical) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFAE7),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFEAD88C)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TBadge('PENYIMPANAN FISIK', tone: 'yellow'),
              const SizedBox(height: 14),
              TField(
                label: 'Lokasi penyimpanan',
                child: TextField(
                  controller: _storage,
                  decoration: tInputDecoration(hint: 'Contoh: Rak B-12'),
                ),
              ),
              const SizedBox(height: 14),
              TField(
                label: 'Kondisi barang',
                child: _dropdown(_condition, const [
                  'Baik',
                  'Rusak ringan',
                  'Rusak berat',
                ], onChanged: (v) => setState(() => _condition = v)),
              ),
            ],
          ),
        ),
      ],
      if (_error) ...[
        const SizedBox(height: 14),
        const InlineError('Lengkapi seluruh data wajib sebelum menyimpan.'),
      ],
      const SizedBox(height: 24),
      TButton(
        onTap: _saving ? null : _save,
        disabled: _saving,
        child: _saving
            ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 9),
                  Text(
                    'Menyimpan...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              )
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TIcon('check', size: 18, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'Simpan laporan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    ]);
  }

  Widget _dropdown(
    String value,
    List<String> options, {
    Map<String, String>? labels,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFDBE2EB)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: options.contains(value) ? value : null,
          isExpanded: true,
          hint: const Text(
            'Pilih',
            style: TextStyle(fontSize: 14, color: Color(0xFF8992A3)),
          ),
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option,
                child: Text(labels?[option] ?? option),
              ),
          ],
          onChanged: (v) => onChanged?.call(v ?? ''),
        ),
      ),
    );
  }

  Widget _dateField() {
    return Tap(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(DateTime.now().year - 1),
          lastDate: DateTime(DateTime.now().year + 1),
        );
        if (picked != null) {
          setState(() => _date = formatIndonesianDate(picked));
        }
      },
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFFDBE2EB)),
        ),
        alignment: Alignment.centerLeft,
        child: Text(
          _date.isEmpty ? 'Pilih tanggal' : _date,
          style: TextStyle(
            fontSize: 14,
            color: _date.isEmpty ? const Color(0xFF8992A3) : AppColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _timeField() {
    return Tap(
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
        );
        if (picked != null) {
          setState(
            () => _time =
                '${picked.hour.toString().padLeft(2, '0')}.${picked.minute.toString().padLeft(2, '0')}',
          );
        }
      },
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFFDBE2EB)),
        ),
        alignment: Alignment.centerLeft,
        child: Text(
          _time.isEmpty ? 'Pilih waktu' : _time,
          style: TextStyle(
            fontSize: 14,
            color: _time.isEmpty ? const Color(0xFF8992A3) : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class AdminReportDetail extends StatelessWidget {
  const AdminReportDetail({
    super.key,
    required this.state,
    required this.report,
  });

  final AppState state;
  final Report report;

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(title: 'Detail laporan', back: true, onBack: state.back),
      Container(
        height: 255,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0xFFEAF2FF),
        ),
        clipBehavior: Clip.antiAlias,
        child: ItemThumb(
          report: report,
          width: double.infinity,
          height: 255,
          radius: 0,
        ),
      ),
      const SizedBox(height: 18),
      Wrap(
        spacing: 5,
        runSpacing: 5,
        children: [
          TBadge(
            report.type == ReportType.lost ? 'HILANG' : 'DITEMUKAN',
            tone: report.type == ReportType.lost ? 'red' : 'blue',
          ),
          if (report.source != 'user')
            TBadge(
              report.source == 'deposit'
                  ? 'DEPOSIT FISIK • ADMIN'
                  : 'DIBUAT ADMIN',
              tone: 'yellow',
            ),
        ],
      ),
      const SizedBox(height: 9),
      Text(
        report.name,
        style: const TextStyle(
          fontSize: 27,
          height: 1.2,
          letterSpacing: -0.7,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        '${report.id} • ${report.status}',
        style: const TextStyle(fontSize: 13, color: AppColors.muted),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(child: _cell('Kategori', report.category)),
          const SizedBox(width: 8),
          Expanded(child: _cell('Warna', report.color)),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: _cell('Lokasi', report.location)),
          const SizedBox(width: 8),
          Expanded(child: _cell('Pelapor', report.owner)),
        ],
      ),
      if (report.inventoryId != null) ...[
        const SizedBox(height: 8),
        _cell('Inventory', report.inventoryId!),
      ],
      const SectionTitle(title: 'Deskripsi'),
      Text(
        report.description,
        style: const TextStyle(
          fontSize: 14,
          height: 1.7,
          color: Color(0xFF536077),
        ),
      ),
      if (report.adminNotes != null && report.adminNotes!.isNotEmpty) ...[
        const SectionTitle(title: 'Catatan admin'),
        Text(
          report.adminNotes!,
          style: const TextStyle(
            fontSize: 14,
            height: 1.7,
            color: Color(0xFF536077),
          ),
        ),
      ],
      const SizedBox(height: 20),
      TButton(
        kind: 'secondary',
        onTap: () => state.go('admin-edit-report:${report.id}'),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TIcon('file', size: 18, color: AppColors.navy),
            SizedBox(width: 8),
            Text(
              'Edit laporan',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      TButton(
        onTap: () {
          state.updateReportStatus(report.id, 'Terverifikasi');
          state.back();
        },
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TIcon('check', size: 18, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Verifikasi laporan',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      TButton(
        kind: 'danger',
        onTap: () => _reject(context),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TIcon('close', size: 18, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Tolak',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      if (report.inventoryId != null) ...[
        const SizedBox(height: 8),
        TButton(
          kind: 'secondary',
          label: 'Buka data inventory',
          onTap: () => state.go('admin-item:${report.inventoryId}'),
        ),
      ],
      const SizedBox(height: 8),
      TButton(
        kind: 'secondary',
        label: 'Proses serah terima',
        onTap: () => state.go('admin-retrieval'),
      ),
    ]);
  }

  Widget _cell(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _reject(BuildContext context) async {
    final reason = TextEditingController();
    final rejected = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppColors.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Tolak laporan?',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 14),
              TField(
                label: 'Alasan penolakan',
                child: TextField(
                  controller: reason,
                  maxLines: 3,
                  decoration: tInputDecoration(
                    hint: 'Tuliskan alasan yang jelas...',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: reason,
                builder: (context, value, _) {
                  return TButton(
                    kind: 'danger',
                    label: 'Tolak laporan',
                    disabled: value.text.trim().isEmpty,
                    onTap: () => Navigator.of(context).pop(true),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (rejected == true) {
      state.updateReportStatus(report.id, 'Ditolak');
      state.back();
      state.showToast('Laporan ditolak.');
    }
  }
}

class AdminEditReport extends StatefulWidget {
  const AdminEditReport({super.key, required this.state, required this.report});

  final AppState state;
  final Report report;

  @override
  State<AdminEditReport> createState() => _AdminEditReportState();
}

class _AdminEditReportState extends State<AdminEditReport> {
  late final _name = TextEditingController(text: widget.report.name);
  late String _status = widget.report.status;
  late final _location = TextEditingController(text: widget.report.location);
  late final _description = TextEditingController(
    text: widget.report.description,
  );
  late final _notes = TextEditingController(
    text: widget.report.adminNotes ?? '',
  );

  static const _statuses = [
    'Menunggu verifikasi',
    'Terverifikasi',
    'Tersimpan di Lost & Found',
    'Siap diambil',
    'Resolved',
    'Ditolak',
  ];

  @override
  void dispose() {
    for (final c in [_name, _location, _description, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(title: 'Edit laporan', back: true, onBack: widget.state.back),
      TField(
        label: 'Nama barang',
        child: TextField(controller: _name, onChanged: (_) => setState(() {})),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Status',
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFDBE2EB)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _statuses.contains(_status) ? _status : null,
              isExpanded: true,
              items: [
                for (final s in _statuses)
                  DropdownMenuItem(value: s, child: Text(s)),
              ],
              onChanged: (v) => setState(() => _status = v ?? _status),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Lokasi',
        child: TextField(
          controller: _location,
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Deskripsi',
        child: TextField(controller: _description, maxLines: 4),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Catatan admin',
        child: TextField(controller: _notes, maxLines: 3),
      ),
      const SizedBox(height: 24),
      TButton(
        disabled: _name.text.isEmpty || _location.text.isEmpty,
        onTap: () {
          widget.state.updateReport(
            widget.report.copyWith(
              name: _name.text,
              status: _status,
              location: _location.text,
              description: _description.text,
              adminNotes: _notes.text,
            ),
          );
          widget.state.back();
          widget.state.showToast('Perubahan laporan disimpan.');
        },
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TIcon('check', size: 18, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Simpan perubahan',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ]);
  }
}

class AdminInventory extends StatelessWidget {
  const AdminInventory({super.key, required this.state, required this.route});

  final AppState state;
  final String route;

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(
        title: route == 'admin-incoming' ? 'Barang masuk' : 'Inventaris fisik',
        back: true,
        onBack: state.back,
      ),
      Row(
        children: [
          Expanded(
            child: _shortcut(
              'plus',
              'Tambah barang',
              'Catat deposit baru',
              () => state.go('admin-register'),
            ),
          ),
          if (route != 'admin-incoming') ...[
            const SizedBox(width: 9),
            Expanded(
              child: _shortcut(
                'box',
                'Barang masuk',
                '${state.inventory.length} tercatat',
                () => state.go('admin-incoming'),
              ),
            ),
          ],
        ],
      ),
      SectionTitle(
        title: route == 'admin-incoming'
            ? 'Deposit fisik terbaru'
            : 'Inventaris fisik aktif',
      ),
      for (final item in state.inventory)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Tap(
            onTap: () => state.go('admin-item:${item.id}'),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      item.image,
                      width: 62,
                      height: 62,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TBadge(
                          item.status,
                          tone: item.status == 'Siap diambil'
                              ? 'yellow'
                              : 'green',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.storage} • ${item.id}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const TIcon('next', size: 18, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
      const InfoNote(
        text: 'Daftar ini hanya memuat barang yang diserahkan secara fisik ke kantor Lost & Found.',
        icon: 'box',
      ),
    ]);
  }

  Widget _shortcut(
    String icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Tap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            TIcon(icon, size: 20, color: AppColors.blue),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminItemDetail extends StatelessWidget {
  const AdminItemDetail({super.key, required this.state, required this.item});

  final AppState state;
  final InventoryItem item;

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(title: 'Detail barang', back: true, onBack: state.back),
      Container(
        height: 255,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          item.image,
          width: double.infinity,
          height: 255,
          fit: BoxFit.cover,
        ),
      ),
      const SizedBox(height: 18),
      const TBadge('INVENTORY FISIK', tone: 'yellow'),
      const SizedBox(height: 9),
      Text(
        item.name,
        style: const TextStyle(
          fontSize: 27,
          height: 1.2,
          letterSpacing: -0.7,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        '${item.id} • Terhubung ke ${item.reportId}',
        style: const TextStyle(fontSize: 13, color: AppColors.muted),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(child: _cell('Status', item.status)),
          const SizedBox(width: 8),
          Expanded(child: _cell('Kondisi', item.condition)),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: _cell('Lokasi simpan', item.storage)),
          const SizedBox(width: 8),
          Expanded(child: _cell('Sumber', 'Deposit langsung')),
        ],
      ),
      const SizedBox(height: 20),
      TButton(
        onTap: () {
          state.updateInventoryStatus(item.id, 'Siap diambil');
          state.showToast('Status inventory berhasil diperbarui.');
        },
        child: const Text(
          'Tandai siap diambil',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(height: 8),
      TButton(
        kind: 'secondary',
        label: 'Tandai sudah diserahkan',
        onTap: () {
          state.updateInventoryStatus(item.id, 'Sudah diserahkan');
          state.showToast('Barang ditandai sudah diserahkan.');
        },
      ),
    ]);
  }

  Widget _cell(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class AdminForm extends StatefulWidget {
  const AdminForm({
    super.key,
    required this.state,
    required this.title,
    this.retrieval = false,
  });

  final AppState state;
  final String title;
  final bool retrieval;

  @override
  State<AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends State<AdminForm> {
  bool _done = false;
  bool _error = false;
  late final _primary = TextEditingController(
    text: widget.retrieval ? 'TRX-UNAIR-90241' : '',
  );
  final _secondary = TextEditingController();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _primary.dispose();
    _secondary.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: Color(0xFFE7F6F0),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: Color(0xFFF2F6FC), spreadRadius: 10),
                ],
              ),
              alignment: Alignment.center,
              child: const TIcon('check', size: 44, color: Color(0xFF237B58)),
            ),
            const SizedBox(height: 16),
            Text(
              widget.retrieval
                  ? 'Pengambilan tercatat'
                  : 'Barang berhasil didaftarkan',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Data inventaris dan log administrasi telah diperbarui.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 20),
            TButton(label: 'Kembali ke inventaris', onTap: widget.state.back),
          ],
        ),
      );
    }
    return _page([
      AdminHeader(title: widget.title, back: true, onBack: widget.state.back),
      TField(
        label: widget.retrieval ? 'Kode transaksi' : 'Nama barang',
        error: _error && _primary.text.isEmpty,
        child: TextField(
          controller: _primary,
          decoration: tInputDecoration(hint: 'Masukkan data'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: widget.retrieval ? 'NIM / NIP pengambil' : 'Kategori',
        error: _error && _secondary.text.isEmpty,
        child: TextField(
          controller: _secondary,
          decoration: tInputDecoration(hint: 'Masukkan data'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: widget.retrieval ? 'Verifikasi identitas' : 'Lokasi penyimpanan',
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFDBE2EB)),
          ),
          alignment: Alignment.centerLeft,
          child: Text(
            widget.retrieval ? 'Kartu identitas cocok' : 'Rak B-12',
            style: const TextStyle(fontSize: 14, color: AppColors.ink),
          ),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Catatan',
        child: TextField(
          controller: _notes,
          maxLines: 3,
          decoration: tInputDecoration(
            hint: 'Tambahkan catatan administratif...',
          ),
        ),
      ),
      if (_error) ...[
        const SizedBox(height: 14),
        const InlineError('Lengkapi seluruh data wajib sebelum menyimpan.'),
      ],
      const SizedBox(height: 24),
      TButton(
        onTap: () {
          if (_primary.text.isNotEmpty && _secondary.text.isNotEmpty) {
            setState(() => _done = true);
          } else {
            setState(() => _error = true);
          }
        },
        child: Text(
          widget.retrieval ? 'Konfirmasi pengambilan' : 'Simpan barang',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ]);
  }
}

class AdminUsers extends StatefulWidget {
  const AdminUsers({super.key, required this.state});

  final AppState state;

  @override
  State<AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<AdminUsers> {
  final _controller = TextEditingController();
  final List<String> _users = [
    'Maysha Putri',
    'Dimas Arya',
    'Rani Nabila',
    'Pengguna AF-047',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _controller.text.toLowerCase();
    final users = _users.where((u) => u.toLowerCase().contains(q)).toList();
    return _page([
      AdminHeader(
        title: 'Manajemen pengguna',
        back: true,
        onBack: widget.state.back,
      ),
      Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFE0E6EE)),
        ),
        child: Row(
          children: [
            const TIcon('search', size: 22, color: AppColors.ink),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Cari NIM, NIP, atau nama',
                  hintStyle: TextStyle(color: Color(0xFF8992A3), fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      for (var i = 0; i < users.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Tap(
            onTap: () => widget.state.go('admin-user:$i'),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  TAvatar(initialsOf(users[i])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          users[i],
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          users[i] == 'Pengguna AF-047'
                              ? 'Akun ditangguhkan'
                              : 'Akun aktif • Terverifikasi',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TBadge(
                    users[i] == 'Pengguna AF-047' ? 'Suspended' : 'Aktif',
                    tone: users[i] == 'Pengguna AF-047' ? 'red' : 'green',
                  ),
                  const SizedBox(width: 6),
                  const TIcon('next', size: 18, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
    ]);
  }
}

class AdminUserDetail extends StatefulWidget {
  const AdminUserDetail({super.key, required this.state});

  final AppState state;

  @override
  State<AdminUserDetail> createState() => _AdminUserDetailState();
}

class _AdminUserDetailState extends State<AdminUserDetail> {
  bool _active = true;

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(
        title: 'Detail pengguna',
        back: true,
        onBack: widget.state.back,
      ),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            const TAvatar('MP', size: 62),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Maysha Putri',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    '042211533001 • Mahasiswa',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 7),
                  TBadge(
                    _active ? 'Akun aktif' : 'Ditangguhkan',
                    tone: _active ? 'green' : 'red',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            _stat('5', 'Laporan'),
            _stat('8', 'Percakapan'),
            _stat('4.9', 'Rating', last: true),
          ],
        ),
      ),
      const SectionTitle(title: 'Aktivitas terbaru'),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Melaporkan AirPods Pro Gen 2 • 2 jam lalu',
              style: TextStyle(
                fontSize: 14,
                height: 1.7,
                color: Color(0xFF536077),
              ),
            ),
            Text(
              'Menyelesaikan serah terima • 3 hari lalu',
              style: TextStyle(
                fontSize: 14,
                height: 1.7,
                color: Color(0xFF536077),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      TButton(
        kind: _active ? 'danger' : 'primary',
        label: _active ? 'Tangguhkan akun' : 'Aktifkan kembali',
        onTap: () => setState(() => _active = !_active),
      ),
    ]);
  }

  Widget _stat(String value, String label, {bool last = false}) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 74),
        decoration: last
            ? null
            : const BoxDecoration(
                border: Border(right: BorderSide(color: AppColors.line)),
              ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.blue,
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminAnalytics extends StatefulWidget {
  const AdminAnalytics({
    super.key,
    required this.state,
    this.statistics = false,
  });

  final AppState state;
  final bool statistics;

  @override
  State<AdminAnalytics> createState() => _AdminAnalyticsState();
}

class _AdminAnalyticsState extends State<AdminAnalytics> {
  String _range = '30 hari';

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(
        title: widget.statistics ? 'Laporan statistik' : 'Analitik',
        back: widget.statistics,
        onBack: widget.statistics ? widget.state.back : null,
      ),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFE9EDF3),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            for (final option in ['7 hari', '30 hari', '1 tahun'])
              Expanded(
                child: Tap(
                  onTap: () => setState(() => _range = option),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _range == option ? Colors.white : null,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: _range == option
                          ? const [
                              BoxShadow(
                                color: Color(0x1A1D3153),
                                blurRadius: 9,
                                offset: Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      option,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _range == option
                            ? AppColors.blue
                            : AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: AppGradients.analytics,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tingkat keberhasilan serah terima',
              style: TextStyle(fontSize: 12, color: Colors.white),
            ),
            SizedBox(height: 5),
            Text(
              '84%',
              style: TextStyle(
                fontSize: 31,
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 3),
            Text(
              '+6,2% dibanding periode sebelumnya',
              style: TextStyle(fontSize: 12, color: AppColors.yellow),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(child: _mini('2,8 hari', 'Rata-rata kembali', Colors.white)),
          const SizedBox(width: 8),
          Expanded(
            child: _mini(
              '91%',
              'Efektivitas matching',
              const Color(0xFFE9F7F3),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _mini('64', 'Laporan hilang', const Color(0xFFFDEFF0)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _mini('72', 'Laporan temuan', const Color(0xFFEAF4FF)),
          ),
        ],
      ),
      Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle(title: 'Tren laporan bulanan'),
            SizedBox(
              height: 150,
              child: Container(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.line)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 6; i++)
                      Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: 18,
                            height: 120 * [42, 65, 55, 82, 61, 90][i] / 100,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xFF4C86E4), Color(0xFF1759C7)],
                              ),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            ['Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt'][i],
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle(title: 'Kategori & lokasi teratas'),
            for (final row in const [
              ['Elektronik', 82],
              ['Dokumen', 67],
              ['Kampus B', 58],
              ['FST UNAIR', 44],
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: [
                    SizedBox(
                      width: 90,
                      child: Text(
                        '${row[0]}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Container(
                          height: 8,
                          color: const Color(0xFFE7EBF1),
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: (row[1] as int) / 100,
                            child: Container(color: AppColors.blue),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${row[1]}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      TButton(
        kind: 'secondary',
        label: 'Ekspor laporan PDF',
        onTap: () => widget.state.showToast(
          'Laporan PDF berhasil disiapkan (simulasi).',
        ),
      ),
    ]);
  }

  Widget _mini(String value, String label, Color bg) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class MatchingConfig extends StatefulWidget {
  const MatchingConfig({super.key, required this.state});

  final AppState state;

  @override
  State<MatchingConfig> createState() => _MatchingConfigState();
}

class _MatchingConfigState extends State<MatchingConfig> {
  double _value = 75;

  @override
  Widget build(BuildContext context) {
    return _page([
      AdminHeader(
        title: 'Konfigurasi matching',
        back: true,
        onBack: widget.state.back,
      ),
      Container(
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          children: [
            const TIcon('sparkle', size: 34, color: AppColors.blue),
            const SizedBox(height: 8),
            Text(
              '${_value.round()}%',
              style: const TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const Text(
              'Ambang minimum kecocokan',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
            Slider(
              value: _value,
              min: 50,
              max: 95,
              divisions: 45,
              activeColor: AppColors.blue,
              inactiveColor: const Color(0xFFE3E8F0),
              onChanged: (v) => setState(() => _value = v),
            ),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '50%',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                Text(
                  '95%',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ],
        ),
      ),
      const InfoNote(
        text: 'Rekomendasi di bawah nilai ini tidak akan dikirim kepada pengguna. Nilai tinggi menghasilkan rekomendasi lebih presisi namun lebih sedikit.',
        icon: 'help',
      ),
      const SizedBox(height: 16),
      TButton(
        label: 'Simpan konfigurasi',
        onTap: () =>
            widget.state.showToast('Ambang matching berhasil diperbarui'),
      ),
    ]);
  }
}

class AdminMore extends StatelessWidget {
  const AdminMore({super.key, required this.state, required this.route});

  final AppState state;
  final String route;

  @override
  Widget build(BuildContext context) {
    if (route == 'admin-profile') {
      return _page([
        AdminHeader(title: 'Profil admin', go: state.go),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              const TAvatar('AP', size: 62),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Admin Putri',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'NIP 198806122019032001',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                    const SizedBox(height: 7),
                    const TBadge(
                      'Petugas Kampus B • Perpustakaan',
                      tone: 'blue',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ProfileGroup(
          title: 'Administrasi',
          items: const [
            ['admin-logs', 'file', 'Log aktivitas'],
            ['admin-settings', 'settings', 'Pengaturan admin'],
            ['admin-matching', 'sparkle', 'Konfigurasi matching'],
          ],
          onTap: state.go,
        ),
        const SizedBox(height: 20),
        TButton(
          onTap: () => state.go('admin-logout'),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TIcon('logout', size: 18, color: Color(0xFFBB444F)),
              SizedBox(width: 8),
              Text(
                'Keluar dari portal',
                style: TextStyle(
                  color: Color(0xFFBB444F),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ]);
    }
    if (route == 'admin-logs') {
      const logs = [
        'Memverifikasi laporan #TMU-2481',
        'Memperbarui lokasi inventaris',
        'Mengaktifkan akun pengguna',
        'Mengubah ambang matching menjadi 75%',
      ];
      return _page([
        AdminHeader(
          title: 'Log aktivitas',
          back: true,
          onBack: state.back,
          go: state.go,
        ),
        for (var i = 0; i < logs.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 13,
                      height: 13,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: const BoxDecoration(
                        color: AppColors.blue,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Color(0xFFE5EEFF), spreadRadius: 5),
                        ],
                      ),
                    ),
                    if (i != logs.length - 1)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.only(top: 4),
                          color: const Color(0xFFDFE5ED),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          logs[i],
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${i + 1} jam lalu • Admin Putri',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ]);
    }
    if (route == 'admin-settings') {
      return _page([
        AdminHeader(
          title: 'Pengaturan admin',
          back: true,
          onBack: state.back,
          go: state.go,
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            children: [
              for (var i = 0; i < 4; i++)
                Container(
                  constraints: const BoxConstraints(minHeight: 65),
                  decoration: BoxDecoration(
                    border: i == 3
                        ? null
                        : const Border(
                            bottom: BorderSide(color: Color(0xFFEDF0F4)),
                          ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              const [
                                'Notifikasi laporan baru',
                                'Peringatan klaim mencurigakan',
                                'Ringkasan harian',
                                'Autentikasi perangkat',
                              ][i],
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'Kelola preferensi portal',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const _AdminSwitch(),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ]);
    }
    return _page([
      AdminHeader(title: 'Menu lainnya', go: state.go),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          children: [
            for (final item in const [
              ['chart', 'Analitik dashboard', 'admin-analytics'],
              ['file', 'Laporan statistik', 'admin-statistics'],
              ['sparkle', 'Konfigurasi matching', 'admin-matching'],
              ['user', 'Profil admin', 'admin-profile'],
              ['file', 'Log aktivitas', 'admin-logs'],
              ['settings', 'Pengaturan', 'admin-settings'],
            ])
              Container(
                constraints: const BoxConstraints(minHeight: 58),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFEDF0F4))),
                ),
                child: Tap(
                  onTap: () => state.go(item[2]),
                  child: Row(
                    children: [
                      TIcon(item[0], size: 20, color: AppColors.blue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item[1],
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const TIcon('next', size: 18, color: AppColors.muted),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}

class _AdminSwitch extends StatefulWidget {
  const _AdminSwitch();

  @override
  State<_AdminSwitch> createState() => _AdminSwitchState();
}

class _AdminSwitchState extends State<_AdminSwitch> {
  bool _value = true;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: () => setState(() => _value = !_value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 42,
        height: 23,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: _value ? AppColors.blue : const Color(0xFFD3D9E3),
          borderRadius: BorderRadius.circular(99),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 150),
          alignment: _value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 19,
            height: 19,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
