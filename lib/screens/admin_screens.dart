import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app/api.dart';
import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/photo_color.dart';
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
    final data = state.dashboard;
    final totals =
        (data['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rate =
        (data['successRate'] as Map?)?.cast<String, dynamic>() ?? const {};
    final admin = (data['admin'] as Map?)?.cast<String, dynamic>() ?? const {};
    final incoming =
        (data['incomingDeposits'] as Map?)?.cast<String, dynamic>() ?? const {};
    final trend = (data['monthlyTrend'] as List?) ?? const [];
    final trendValues = trend
        .whereType<Map>()
        .map(
          (e) =>
              ((e['lost'] as num?) ?? 0).toInt() +
              ((e['found'] as num?) ?? 0).toInt(),
        )
        .toList();
    final maxTrend = trendValues.fold<int>(0, (m, v) => v > m ? v : m);
    final depositReports =
        (incoming['items'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map(Report.fromJson)
            .toList() ??
        const <Report>[];
    final rateValue = rate['value'];
    final delta = rate['deltaVsPrev'];
    return _page([
      AdminHeader(title: 'Dashboard', go: state.go),
      TBadge('${admin['lokasiPenugasan'] ?? 'Semua lokasi'}', tone: 'blue'),
      const SizedBox(height: 10),
      Text(
        'Selamat datang, ${state.me?.firstName ?? 'Admin'}',
        style: const TextStyle(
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
                    Text(
                      '${rateValue ?? '-'}%',
                      style: const TextStyle(
                        fontSize: 33,
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      delta == null
                          ? 'Belum ada pembanding'
                          : '${(delta as num) >= 0 ? '+' : ''}$delta% dari periode sebelumnya',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.yellow,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 84,
                height: 84,
                child: CustomPaint(
                  painter: _DonutPainter(),
                  child: Center(
                    child: Text(
                      '${rateValue ?? '-'}%',
                      style: const TextStyle(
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
              '${totals['lost'] ?? 0}',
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
              '${totals['found'] ?? 0}',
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
              '${totals['activeReports'] ?? 0}',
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
              '${totals['users'] ?? 0}',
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
                  Text(
                    '${totals['reports'] ?? 0} laporan',
                    style: const TextStyle(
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
                  if (trendValues.isEmpty)
                    const Text(
                      'Belum ada data tren',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    )
                  else
                    for (final n in trendValues)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        child: Container(
                          width: 8,
                          height: 52 * n / (maxTrend == 0 ? 1 : maxTrend),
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
        '${totals['claimsPending'] ?? 0} klaim menunggu verifikasi',
        '${totals['claimsDisputed'] ?? 0} berprioritas tinggi',
        () => state.go('admin-reports'),
      ),
      const SizedBox(height: 8),
      _task(
        'box',
        '${incoming['count'] ?? 0} deposit fisik baru',
        'Perlu lokasi penyimpanan',
        () => state.go('admin-incoming'),
      ),
      const SectionTitle(title: 'Deposit fisik terbaru'),
      for (final report in depositReports.take(3))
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
                  ItemThumb(
                    report: report,
                    width: 58,
                    height: 58,
                    headers: state.api.headersForUrl(report.image ?? ''),
                  ),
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
      AdminHeader(title: 'Manajemen', go: state.go),
      const Text(
        'Kelola seluruh operasional Lost & Found dari satu tempat.',
        style: TextStyle(fontSize: 15, color: AppColors.muted),
      ),
      const SizedBox(height: 16),
      _tool(
        'reports',
        'file',
        'Manajemen Laporan',
        'Pantau laporan dan tindak lanjuti masalah.',
        '${state.dashboard['totals']?['pendingVerification'] ?? '—'} menunggu verifikasi',
        const Color(0xFFDCEAFF),
        AppColors.blue,
        const [Color(0xFFFFFFFF), Color(0xFFEDF5FF)],
        () => state.go('admin-reports'),
      ),
      const SizedBox(height: 12),
      _tool(
        'inventory',
        'box',
        'Inventaris',
        'Kelola deposit fisik, lokasi rak, kondisi, dan pengambilan.',
        '${state.dashboard['totals']?['inventoryStored'] ?? '—'} barang tersimpan',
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
        '${state.dashboard['totals']?['users'] ?? '—'} pengguna',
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
                      'Ambang kecocokan',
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
                      report.source == 'admin_titip'
                          ? 'Deposit fisik • Admin'
                          : 'Dibuat admin',
                      tone: 'yellow',
                      icon: 'shield',
                    ),
                  ),
                ReportCard(
                  report: report,
                  onOpen: () => widget.state.go('admin-report:${report.id}'),
                  api: widget.state.api,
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
  int? _categoryId;
  int? _locationId;
  int? _storageLocationId;
  String? _colorCode;
  String? _conditionCode;
  DateTime? _occurredDate;
  TimeOfDay? _occurredTime;
  Uint8List? _photoBytes;
  int? _photoUploadId;
  bool _uploading = false;
  bool _saving = false;
  String? _formError;
  final _name = TextEditingController();
  final _colorOther = TextEditingController();
  final _description = TextEditingController();
  final _characteristics = TextEditingController();
  final _notes = TextEditingController();
  final _storage = TextEditingController();
  final _reporterNim = TextEditingController();
  final _depositorName = TextEditingController();
  final _depositorPhone = TextEditingController();

  bool get _physical => _source == 'deposit';

  @override
  void dispose() {
    for (final c in [
      _name,
      _colorOther,
      _description,
      _characteristics,
      _notes,
      _storage,
      _reporterNim,
      _depositorName,
      _depositorPhone,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
    } catch (_) {
      if (mounted) widget.state.showError('Galeri tidak dapat dibuka. Periksa izin akses foto.');
      return;
    }
    if (!mounted || picked == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final upload = await widget.state.uploadImage(
        bytes,
        picked.name.isEmpty ? 'barang.jpg' : picked.name,
        'report',
      );
      final color = await suggestPhotoColor(bytes);
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoUploadId = upload.id;
        if (color != null && widget.state.meta.colorByCode(color) != null) {
          _colorCode ??= color;
        }
      });
    } on ApiException catch (err) {
      if (mounted) widget.state.showError(err.message);
    } catch (_) {
      if (mounted) widget.state.showError('Gagal mengunggah foto.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    final missing = [
      if (!_physical && _reporterNim.text.trim().length < 6) 'NIM/NIP (minimal 6 karakter)',
      if (_photoUploadId == null) 'foto',
      if (_name.text.trim().length < 2) 'nama barang (minimal 2 karakter)',
      if (_categoryId == null) 'kategori',
      if (_colorCode == null || (_colorCode == 'lainnya' && _colorOther.text.trim().isEmpty)) 'warna',
      if (_locationId == null) 'lokasi',
      if (_occurredDate == null) 'tanggal',
      if (_occurredTime == null) 'waktu',
      if (_description.text.trim().length < 10) 'deskripsi (minimal 10 karakter)',
      if (_type == 'found' && _characteristics.text.trim().isEmpty) 'ciri khusus',
      if (_type == 'found' && _conditionCode == null) 'kondisi barang',
      if (_physical && _storageLocationId == null) 'lokasi penyimpanan',
    ];
    if (missing.isNotEmpty) {
      setState(() => _formError = 'Lengkapi: ${missing.join(', ')}.');
      return;
    }
    setState(() {
      _formError = null;
      _saving = true;
    });
    try {
      final date =
          '${_occurredDate!.year.toString().padLeft(4, '0')}-${_occurredDate!.month.toString().padLeft(2, '0')}-${_occurredDate!.day.toString().padLeft(2, '0')}';
      final time =
          '${_occurredTime!.hour.toString().padLeft(2, '0')}:${_occurredTime!.minute.toString().padLeft(2, '0')}';
      await widget.state.adminCreateReport({
        'type': _type,
        'source': _physical ? 'admin_titip' : 'user',
        'name': _name.text.trim(),
        'categoryId': _categoryId,
        'colorCode': _colorCode,
        if (_colorCode == 'lainnya') 'colorOther': _colorOther.text.trim(),
        'locationId': _locationId,
        'occurredDate': date,
        'occurredTime': time,
        'description': _description.text.trim(),
        if (_characteristics.text.trim().isNotEmpty)
          'ciriKhusus': _characteristics.text.trim(),
        if (_notes.text.trim().isNotEmpty) 'adminNotes': _notes.text.trim(),
        'imageUploadId': _photoUploadId,
        if (_type == 'found') 'condition': _conditionCode,
        if (_physical)
          'storage': {
            'locationId': _storageLocationId,
            if (_storage.text.trim().isNotEmpty)
              'storageCode': _storage.text.trim(),
          },
        if (_physical && _depositorName.text.trim().isNotEmpty)
          'depositor': {
            'name': _depositorName.text.trim(),
            'nimNip': null,
            'phone': _depositorPhone.text.trim().isEmpty
                ? null
                : _depositorPhone.text.trim(),
          },
        if (!_physical) 'reporterNimNip': _reporterNim.text.trim(),
      });
      if (!mounted) return;
      widget.state.back();
    } on ApiException catch (err) {
      if (mounted) setState(() => _formError = err.message);
    } catch (_) {
      if (mounted) setState(() => _formError = 'Periksa daftar laporan sebelum mengirim ulang.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.state.meta;
    final storageLocations = meta.locations.where((l) => l.isStorage).toList();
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
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Registrasi laporan oleh admin',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Laporan memakai struktur data yang sama dan langsung tampil di daftar.',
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
        isRequired: true,
        child: Segmented(
          options: const ['Barang Hilang', 'Barang Ditemukan'],
          value: _type == 'lost' ? 'Barang Hilang' : 'Barang Ditemukan',
          onChange: (v) => setState(() {
            _type = v == 'Barang Hilang' ? 'lost' : 'found';
            if (_type == 'lost') _source = 'user';
          }),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Sumber laporan',
        isRequired: true,
        child: _dropdown(
          _source,
          const ['user', 'deposit'],
          labels: const {
            'user': 'Dilaporkan Pengguna',
            'deposit': 'Dititipkan Langsung ke Admin',
          },
          onChanged: (v) => setState(() {
            _source = v;
            if (_physical) _type = 'found';
          }),
        ),
      ),
      if (!_physical) ...[
        const SizedBox(height: 16),
        TField(
          label: 'NIM/NIP pelapor',
          isRequired: true,
          child: TextField(
            controller: _reporterNim,
            keyboardType: TextInputType.number,
            decoration: tInputDecoration(hint: 'Contoh: 042211533001'),
          ),
        ),
      ],
      const SizedBox(height: 16),
      Tap(
        onTap: _uploading ? null : _pickPhoto,
        child: DashedBox(
          child: Container(
            height: 180,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FBFF),
              borderRadius: BorderRadius.circular(17),
            ),
            clipBehavior: Clip.antiAlias,
            child: _photoBytes != null
                ? Image.memory(_photoBytes!, fit: BoxFit.cover)
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_uploading)
                        const CircularProgressIndicator(strokeWidth: 2)
                      else
                        const TIcon('camera', size: 32, color: AppColors.blue),
                      const SizedBox(height: 6),
                      const FieldLabel('Unggah foto barang', isRequired: true),
                      const SizedBox(height: 4),
                      const Text(
                        'Ambil dari galeri',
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
        isRequired: true,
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
              isRequired: true,
              child: _dropdown(
                _categoryId?.toString() ?? '',
                [for (final c in meta.categories) c.id.toString()],
                labels: {
                  for (final c in meta.categories) c.id.toString(): c.name,
                },
                onChanged: (v) {
                  setState(() => _categoryId = int.tryParse(v));
                },
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TField(
              label: 'Warna dominan',
              isRequired: true,
              child: _dropdown(
                _colorCode ?? '',
                [for (final c in meta.colors) c.code],
                labels: {for (final c in meta.colors) c.code: c.label},
                onChanged: (v) => setState(() {
                  _colorCode = v;
                }),
              ),
            ),
          ),
        ],
      ),
      if (_colorCode == 'lainnya') ...[
        const SizedBox(height: 12),
        TField(
          label: 'Sebutkan warna',
          isRequired: true,
          child: TextField(
            controller: _colorOther,
            decoration: tInputDecoration(hint: 'Contoh: hijau tosca'),
          ),
        ),
      ],
      const SizedBox(height: 16),
      TField(
        label: 'Lokasi hilang / ditemukan',
        isRequired: true,
        child: _dropdown(
          _locationId?.toString() ?? '',
          [for (final l in meta.locations) l.id.toString()],
          labels: {for (final l in meta.locations) l.id.toString(): l.name},
          onChanged: (v) {
            final id = int.tryParse(v);
            setState(() {
              _locationId = id;
            });
          },
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: TField(label: 'Tanggal', isRequired: true, child: _dateField()),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TField(label: 'Waktu', isRequired: true, child: _timeField()),
          ),
        ],
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Deskripsi',
        isRequired: true,
        child: TextField(
          controller: _description,
          maxLines: 3,
          decoration: tInputDecoration(hint: 'Deskripsi barang...'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Ciri-ciri khusus',
        isRequired: _type == 'found',
        child: TextField(
          controller: _characteristics,
          maxLines: 2,
          decoration: tInputDecoration(hint: 'Ciri untuk verifikasi...'),
        ),
      ),
      if (_type == 'found') ...[
        const SizedBox(height: 16),
        TField(
          label: 'Kondisi barang',
          isRequired: true,
          child: _dropdown(
            _conditionCode ?? '',
            [for (final c in meta.conditions) c.code],
            labels: {for (final c in meta.conditions) c.code: c.label},
            onChanged: (v) => setState(() => _conditionCode = v),
          ),
        ),
      ],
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
                isRequired: true,
                child: _dropdown(
                  _storageLocationId?.toString() ?? '',
                  [for (final l in storageLocations) l.id.toString()],
                  labels: {
                    for (final l in storageLocations) l.id.toString(): l.name,
                  },
                  onChanged: (v) {
                    final id = int.tryParse(v);
                    setState(() {
                      _storageLocationId = id;
                    });
                  },
                ),
              ),
              const SizedBox(height: 14),
              TField(
                label: 'Kode / rak',
                child: TextField(
                  controller: _storage,
                  decoration: tInputDecoration(hint: 'Contoh: Rak B-12'),
                ),
              ),
              const SizedBox(height: 14),
              TField(
                label: 'Nama penitip (opsional)',
                child: TextField(
                  controller: _depositorName,
                  decoration: tInputDecoration(
                    hint: 'Contoh: Pak Budi (Satpam)',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TField(
                label: 'Telepon penitip (opsional)',
                child: TextField(
                  controller: _depositorPhone,
                  keyboardType: TextInputType.phone,
                  decoration: tInputDecoration(hint: '08xxxxxxxxxx'),
                ),
              ),
            ],
          ),
        ),
      ],
      if (_formError != null) ...[
        const SizedBox(height: 14),
        InlineError(_formError!),
      ],
      const SizedBox(height: 24),
      TButton(
        onTap: _saving || _uploading ? null : _save,
        disabled: _saving || _uploading,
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
        final now = DateTime.now().toUtc().add(const Duration(hours: 7));
        final picked = await showDatePicker(
          context: context,
          initialDate: _occurredDate ?? now,
          firstDate: DateTime(now.year - 2),
          lastDate: now,
        );
        if (picked != null) setState(() => _occurredDate = picked);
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
          _occurredDate == null
              ? 'Pilih tanggal'
              : formatIndonesianDate(_occurredDate!),
          style: TextStyle(
            fontSize: 14,
            color: _occurredDate == null
                ? const Color(0xFF8992A3)
                : AppColors.ink,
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
          initialTime: _occurredTime ?? TimeOfDay.now(),
        );
        if (picked != null) setState(() => _occurredTime = picked);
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
          _occurredTime == null
              ? 'Pilih waktu'
              : '${_occurredTime!.hour.toString().padLeft(2, '0')}.${_occurredTime!.minute.toString().padLeft(2, '0')}',
          style: TextStyle(
            fontSize: 14,
            color: _occurredTime == null
                ? const Color(0xFF8992A3)
                : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

Widget _inventoryImage(
  String source, {
  required double width,
  required double height,
  Map<String, String> headers = const {},
}) {
  final fallback = Container(
    width: width,
    height: height,
    color: const Color(0xFFEAF2FF),
    alignment: Alignment.center,
    child: const TIcon('image', size: 24, color: AppColors.blue),
  );
  if (source.isEmpty) return fallback;
  Widget errorBuilder(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  ) => fallback;
  return source.startsWith('http')
      ? Image.network(
          source,
          width: width,
          height: height,
          fit: BoxFit.cover,
          headers: headers,
          errorBuilder: errorBuilder,
        )
      : Image.asset(
          source,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: errorBuilder,
        );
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
          headers: state.api.headersForUrl(report.image ?? ''),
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
              report.source == 'admin_titip'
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
        onTap: () async {
          try {
            await state.verifyReport(report.id);
            state.back();
            state.showToast('Laporan diverifikasi.');
          } on ApiException catch (err) {
            state.showError(err.message);
          }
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
                isRequired: true,
                child: TextField(
                  controller: reason,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: tInputDecoration(
                    hint: 'Alasan minimal 5 karakter...',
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
                    disabled: value.text.trim().length < 5,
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
      try {
        await state.rejectReport(report.id, reason.text.trim());
        state.back();
        state.showToast('Laporan ditolak.');
      } on ApiException catch (err) {
        state.showError(err.message);
      }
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
  late String _statusCode = widget.report.statusCode;
  late int? _locationId = widget.report.locationId;
  late final _description = TextEditingController(
    text: widget.report.description,
  );
  late final _notes = TextEditingController(
    text: widget.report.adminNotes ?? '',
  );

  static const _statuses = {
    'aktif': 'Aktif',
    'menunggu_klaim': 'Menunggu Klaim',
    'tersimpan_lnf': 'Tersimpan di Lost & Found',
    'dibatalkan': 'Dibatalkan',
  };

  @override
  void dispose() {
    for (final c in [_name, _description, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.state.meta;
    return _page([
      AdminHeader(title: 'Edit laporan', back: true, onBack: widget.state.back),
      TField(
        label: 'Nama barang',
        isRequired: true,
        child: TextField(controller: _name, onChanged: (_) => setState(() {})),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Status',
        isRequired: true,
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
              value: _statuses.containsKey(_statusCode) ? _statusCode : null,
              isExpanded: true,
              items: [
                for (final entry in _statuses.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (v) => setState(() => _statusCode = v ?? _statusCode),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Lokasi',
        isRequired: true,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFDBE2EB)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: meta.locationById(_locationId)?.id,
              isExpanded: true,
              hint: const Text('Pilih lokasi'),
              items: [
                for (final l in meta.locations)
                  DropdownMenuItem(value: l.id, child: Text(l.name)),
              ],
              onChanged: (v) => setState(() => _locationId = v),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Deskripsi',
        isRequired: true,
        child: TextField(controller: _description, maxLines: 4),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Catatan admin',
        child: TextField(controller: _notes, maxLines: 3),
      ),
      const SizedBox(height: 24),
      TButton(
        onTap: () async {
          if (_name.text.trim().length < 2 || _locationId == null ||
              _description.text.trim().length < 5) {
            widget.state.showError('Isi nama (minimal 2 karakter), lokasi, dan deskripsi (minimal 5 karakter).');
            return;
          }
          try {
            await widget.state.adminUpdateReport(widget.report.id, {
              'name': _name.text.trim(),
              'locationId': _locationId,
              'description': _description.text.trim(),
              'adminNotes': _notes.text.trim(),
              'status': _statusCode,
              if (_statusCode == 'dibatalkan')
                'statusReason': 'Koreksi oleh admin',
            });
            widget.state.back();
            widget.state.showToast('Perubahan laporan disimpan.');
          } on ApiException catch (err) {
            widget.state.showError(err.message);
          }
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
    const stored = {'tersimpan', 'menunggu_pengambilan', 'dijadwalkan_diambil'};
    final active = state.inventory.where((i) => stored.contains(i.statusCode));
    final archive = state.inventory.where((i) => !stored.contains(i.statusCode));
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    final incoming = active.where((i) => i.statusCode == 'tersimpan' &&
        (i.receivedAt?.isAfter(cutoff) == true ||
            (i.storageDetail?.storageCode ?? '').trim().isEmpty));
    final showIncoming = route == 'admin-incoming';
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
                '${incoming.length} barang',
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
      if ((showIncoming ? incoming : active).isEmpty)
        const Text('Belum ada barang pada daftar ini.'),
      for (final item in showIncoming ? incoming : active)
        _itemRow(item),
      if (!showIncoming && archive.isNotEmpty)
        ExpansionTile(
          title: Text('Riwayat inventaris (${archive.length})'),
          children: [for (final item in archive) _itemRow(item)],
        ),
      const InfoNote(
        text: 'Daftar ini hanya memuat barang yang diserahkan secara fisik ke kantor Lost & Found.',
        icon: 'box',
      ),
    ]);
  }

  Widget _itemRow(InventoryItem item) =>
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
                    child: _inventoryImage(
                      item.image,
                      width: 62,
                      height: 62,
                      headers: state.api.headersForUrl(item.image),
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
        );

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
        child: _inventoryImage(
          item.image,
          width: double.infinity,
          height: 255,
          headers: state.api.headersForUrl(item.image),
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
      if (item.statusCode == 'sudah_diambil')
        TButton(
          onTap: () async {
            try {
              await state.updateInventory(item.id, {'status': 'selesai'});
              state.showToast('Barang ditandai selesai.');
            } on ApiException catch (err) {
              state.showError(err.message);
            }
          },
          child: const Text(
            'Tandai selesai',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        )
      else if (item.statusCode == 'tersimpan')
        TButton(
          kind: 'danger',
          onTap: () async {
            try {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text('Nonaktifkan barang?'),
                  content: Text(
                    '${item.id} • ${item.name}\n\nLaporan terkait akan dibatalkan dan klaim terbuka akan ditutup.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Batal'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Nonaktifkan', style: TextStyle(color: AppColors.red)),
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              await state.updateInventory(item.id, {
                'status': 'tidak_aktif',
                'note': 'Dinonaktifkan oleh admin',
              });
              state.showToast('Barang dinonaktifkan.');
            } on ApiException catch (err) {
              state.showError(err.message);
            }
          },
          child: const Text(
            'Nonaktifkan barang',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        )
      else
        const InfoNote(
          text: 'Status inventory diatur otomatis oleh alur klaim dan serah terima.',
          icon: 'shield',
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
        isRequired: true,
        error: _error && _primary.text.trim().isEmpty,
        child: TextField(
          controller: _primary,
          decoration: tInputDecoration(hint: 'Masukkan data'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: widget.retrieval ? 'NIM / NIP pengambil' : 'Kategori',
        isRequired: true,
        error: _error && _secondary.text.trim().isEmpty,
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
          if (_primary.text.trim().isNotEmpty && _secondary.text.trim().isNotEmpty) {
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.state.adminUsers.isEmpty) {
        widget.state.loadWithFeedback(widget.state.loadAdminUsers());
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _controller.text.toLowerCase();
    final users = widget.state.adminUsers.where((u) {
      final name = u['name']?.toString().toLowerCase() ?? '';
      final nim = u['nimNip']?.toString().toLowerCase() ?? '';
      return name.contains(q) || nim.contains(q);
    }).toList();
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
            onTap: () => widget.state.go('admin-user:${users[i]['id']}'),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  TAvatar(
                    users[i]['initials']?.toString() ??
                        initialsOf(users[i]['name']?.toString() ?? ''),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          users[i]['name']?.toString() ?? 'Pengguna',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${users[i]['nimNip'] ?? ''} • ${users[i]['statusLabel'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TBadge(
                    users[i]['statusLabel']?.toString() ?? '',
                    tone: users[i]['status'] == 'aktif' ? 'green' : 'red',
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
  const AdminUserDetail({super.key, required this.state, required this.userId});

  final AppState state;
  final int userId;

  @override
  State<AdminUserDetail> createState() => _AdminUserDetailState();
}

class _AdminUserDetailState extends State<AdminUserDetail> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.state.loadWithFeedback(widget.state.loadAdminUser(widget.userId));
    });
  }

  Future<void> _toggleStatus(bool active) async {
    setState(() => _busy = true);
    try {
      await widget.state.setUserStatus(
        widget.userId,
        active ? 'ditangguhkan' : 'aktif',
        active ? 'Pelanggaran ketentuan komunitas' : 'Aktivasi oleh admin',
      );
      widget.state.showToast(
        active ? 'Akun ditangguhkan.' : 'Akun diaktifkan kembali.',
      );
    } on ApiException catch (err) {
      widget.state.showError(err.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.state.adminUserDetail;
    if (u['id'].toString() != widget.userId.toString()) {
      return _page([
        AdminHeader(title: 'Detail pengguna', back: true, onBack: widget.state.back),
        const Text('Data pengguna belum tersedia.'),
        TButton(label: 'Muat ulang', onTap: () =>
            widget.state.loadWithFeedback(widget.state.loadAdminUser(widget.userId))),
      ]);
    }
    final counts = (u['counts'] as Map?)?.cast<String, dynamic>() ?? const {};
    final active = u['status'] == 'aktif';
    final activities = (u['recentActivity'] as List?) ?? const [];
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
            TAvatar((u['initials'] ?? 'U').toString(), size: 62),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (u['name'] ?? 'Memuat…').toString(),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${u['nimNip'] ?? '-'} • ${u['civitasType'] ?? u['role'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 7),
                  TBadge(
                    (u['statusLabel'] ?? 'Memuat').toString(),
                    tone: active ? 'green' : 'red',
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
            _stat('${counts['reports'] ?? 0}', 'Laporan'),
            _stat('${counts['conversations'] ?? 0}', 'Percakapan'),
            _stat('${u['rating'] ?? '-'}', 'Rating', last: true),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (activities.isEmpty)
              const Text(
                'Belum ada aktivitas.',
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              )
            else
              for (final a in activities.whereType<Map>())
                Text(
                  '${a['text'] ?? ''} • ${a['at'] ?? ''}',
                  style: const TextStyle(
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
        kind: active ? 'danger' : 'primary',
        label: _busy
            ? 'Memproses…'
            : (active ? 'Tangguhkan akun' : 'Aktifkan kembali'),
        onTap: _busy ? null : () => _toggleStatus(active),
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.state.loadWithFeedback(widget.state.loadAnalytics(period: '30d'));
    });
  }

  String get _period =>
      _range == '7 hari' ? '7d' : (_range == '1 tahun' ? '1y' : '30d');

  @override
  Widget build(BuildContext context) {
    final data = widget.state.analytics;
    final totals =
        (data['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rate =
        (data['successHandoverRate'] as Map?)?.cast<String, dynamic>() ??
        const {};
    final trend = (data['trend'] as List?) ?? const [];
    final byCategory = (data['byCategory'] as List?) ?? const [];
    final byLocation = (data['byLocation'] as List?) ?? const [];
    final rateValue = rate['value'];
    final delta = rate['deltaVsPrev'];
    final trendValues = trend
        .whereType<Map>()
        .map(
          (e) =>
              ((e['lost'] as num?) ?? 0).toInt() +
              ((e['found'] as num?) ?? 0).toInt(),
        )
        .toList();
    final maxTrend = trendValues.fold<int>(0, (m, v) => v > m ? v : m);
    final rankRows = [
      ...byCategory.whereType<Map>().map(
        (e) => {
          'name': e['category']?.toString() ?? '',
          'count': ((e['count'] as num?) ?? 0).toInt(),
        },
      ),
      ...byLocation.whereType<Map>().map(
        (e) => {
          'name': e['location']?.toString() ?? '',
          'count': ((e['count'] as num?) ?? 0).toInt(),
        },
      ),
    ];
    final maxRank = rankRows.fold<int>(
      0,
      (m, r) => (r['count'] as int) > m ? r['count'] as int : m,
    );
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
                  onTap: () {
                    setState(() => _range = option);
                    widget.state.loadWithFeedback(widget.state.loadAnalytics(period: _period));
                  },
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tingkat keberhasilan serah terima',
              style: TextStyle(fontSize: 12, color: Colors.white),
            ),
            const SizedBox(height: 5),
            Text(
              '${rateValue ?? '-'}%',
              style: const TextStyle(
                fontSize: 31,
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              delta == null
                  ? 'Belum ada pembanding'
                  : '${(delta as num) >= 0 ? '+' : ''}$delta% dibanding periode sebelumnya',
              style: const TextStyle(fontSize: 12, color: AppColors.yellow),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _mini(
              data['avgReturnDays'] == null
                  ? '-'
                  : '${data['avgReturnDays']} hari',
              'Rata-rata kembali',
              Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _mini(
              data['matchingEffectiveness'] == null
                  ? '-'
                  : '${data['matchingEffectiveness']}%',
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
            child: _mini(
              '${totals['lost'] ?? 0}',
              'Laporan hilang',
              const Color(0xFFFDEFF0),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _mini(
              '${totals['found'] ?? 0}',
              'Laporan temuan',
              const Color(0xFFEAF4FF),
            ),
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
                    if (trend.isEmpty)
                      const Center(
                        child: Text(
                          'Belum ada data analitik',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < trend.length; i++)
                        Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 18,
                              height:
                                  120 *
                                  (((trend[i] as Map)['lost'] as num? ?? 0) +
                                      ((trend[i] as Map)['found'] as num? ??
                                          0)) /
                                  (maxTrend == 0 ? 1 : maxTrend),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFF4C86E4),
                                    Color(0xFF1759C7),
                                  ],
                                ),
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(8),
                                ),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              (trend[i] as Map)['label']?.toString() ?? '',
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
            for (final row in rankRows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: [
                    SizedBox(
                      width: 90,
                      child: Text(
                        '${row['name']}',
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
                            widthFactor:
                                (row['count'] as int) /
                                (maxRank == 0 ? 1 : maxRank),
                            child: Container(color: AppColors.blue),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${row['count']}',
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
      const InfoNote(
        text: 'Ekspor laporan belum tersedia pada layanan saat ini.',
        icon: 'file',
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
  double? _value;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.state.loadWithFeedback(widget.state.loadMatchConfig());
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.state.matchConfig;
    final minScore = (config['minScore'] as num?)?.toDouble();
    if (minScore == null || minScore < 50 || minScore > 95) {
      return _page([
        AdminHeader(title: 'Konfigurasi matching', back: true, onBack: widget.state.back),
        const Text('Ambang kecocokan belum tersedia.'),
        TButton(label: 'Muat ulang', onTap: () =>
            widget.state.loadWithFeedback(widget.state.loadMatchConfig())),
      ]);
    }
    final value = _value ?? minScore;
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
              '${value.round()}%',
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
              value: value,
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
        label: _saving ? 'Menyimpan…' : 'Simpan konfigurasi',
        onTap: _saving
            ? null
            : () async {
                setState(() => _saving = true);
                try {
                  await widget.state.saveMinimumMatchScore(value.round());
                  widget.state.showToast('Konfigurasi matching diperbarui.');
                } on ApiException catch (err) {
                  widget.state.showError(err.message);
                } finally {
                  if (mounted) setState(() => _saving = false);
                }
              },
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
      final me = state.me;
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
              TAvatar(me?.initials ?? 'AP', size: 62),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me?.name ?? 'Admin',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'NIP ${me?.nimNip ?? '-'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 7),
                    TBadge(
                      me?.lokasiPenugasan?.path ??
                          me?.position ??
                          'Petugas Lost & Found',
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
            ['chat', 'chat', 'Percakapan barang titipan'],
            ['admin-settings', 'settings', 'Pengaturan admin'],
            ['admin-matching', 'sparkle', 'Konfigurasi matching'],
          ],
          onTap: state.go,
        ),
        const SizedBox(height: 20),
        TButton(
          kind: 'secondary',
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
      final logs = state.activityLogs;
      return _page([
        AdminHeader(
          title: 'Log aktivitas',
          back: true,
          onBack: state.back,
          go: state.go,
        ),
        if (logs.isEmpty) ...[
          const EmptyState(
            icon: 'file',
            title: 'Belum ada log dimuat',
            text: 'Muat log aktivitas admin dari server.',
          ),
          TButton(label: 'Muat log', onTap: () => state.loadWithFeedback(state.loadActivityLogs())),
        ],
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
                          logs[i]['description']?.toString() ??
                              logs[i]['action']?.toString() ??
                              'Aktivitas admin',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${formatLogTime(logs[i]['at'])} • ${logs[i]['admin']?.toString() ?? 'Admin'}',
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
