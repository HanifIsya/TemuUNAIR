import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/theme.dart';
import '../app/widgets.dart';

class FigmaHome extends StatefulWidget {
  const FigmaHome({super.key, required this.state});

  final AppState state;

  @override
  State<FigmaHome> createState() => _FigmaHomeState();
}

class _FigmaHomeState extends State<FigmaHome> {
  bool _finderMode = true;

  AppState get state => widget.state;

  List<Report> get _activeReports => state.myReports
      .where(
        (report) => !const {
          'ditolak',
          'dibatalkan',
          'selesai',
        }.contains(report.statusCode),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final user = state.me;
    final activeReports = _activeReports;
    final featuredReport = activeReports.isEmpty ? null : activeReports.first;
    final recommendation = state.recommendations.isEmpty
        ? null
        : state.recommendations.first;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const TLogo(size: 42, radius: 13),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Text(
                          'TemuUNAIR',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.verified, size: 14, color: AppColors.blue),
                      ],
                    ),
                    Text(
                      'Beranda',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButtonBox(
                icon: 'bell',
                badge: state.unreadCount,
                onTap: () => state.go('notifications'),
              ),
              const SizedBox(width: 8),
              Tap(
                onTap: () => state.go('profile'),
                child: TAvatar(user?.initials ?? '', size: 42),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Halo, ${user?.firstName ?? 'Pengguna'} 👋',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 24,
              height: 1.18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 5),
          const SizedBox(
            width: 260,
            child: Text(
              'Semoga barangmu segera ditemukan kembali.',
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 16),
          _modeSwitcher(),
          const SizedBox(height: 17),
          _hero(),
          const SizedBox(height: 25),
          _sectionHeading(
            title: 'Laporan Saya',
            trailing: '${activeReports.length} Aktif',
            action: 'Riwayat',
            onAction: () => state.go('my-reports'),
          ),
          const SizedBox(height: 10),
          if (featuredReport == null)
            const EmptyState(
              icon: 'file',
              title: 'Belum ada laporan aktif',
              text: 'Laporan yang kamu buat akan tampil di sini.',
              action: 'Buat laporan',
            )
          else
            _reportCard(featuredReport),
          const SizedBox(height: 24),
          _sectionHeading(
            title: 'Kemungkinan Cocok',
            trailing: '✦ Terdeteksi',
            action: 'Lihat semua',
            onAction: () => state.go('search'),
          ),
          const SizedBox(height: 4),
          Text(
            recommendation == null
                ? 'Rekomendasi akan muncul ketika ada laporan yang sesuai.'
                : 'Ditemukan oleh civitas kampus dengan kemiripan data tinggi',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          if (recommendation == null)
            const EmptyState(
              icon: 'search',
              title: 'Belum ada rekomendasi',
              text: 'Kami akan menampilkan kecocokan baru di sini.',
            )
          else
            _recommendationCard(recommendation),
          const SizedBox(height: 22),
          _safetyNotice(),
        ],
      ),
    );
  }

  Widget _modeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EDF3),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          _modeTab('Mode Pencari', 'search', _finderMode, () {
            setState(() => _finderMode = true);
          }),
          _modeTab('Mode Penemu', 'box', !_finderMode, () {
            setState(() => _finderMode = false);
          }),
        ],
      ),
    );
  }

  Widget _modeTab(
    String label,
    String icon,
    bool selected,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: Tap(
        onTap: onTap,
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            color: selected ? Colors.white : null,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x1A1D3153),
                      blurRadius: 9,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TIcon(
                icon,
                size: 17,
                color: selected ? AppColors.blue : AppColors.muted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.blue : AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero() {
    final title = _finderMode
        ? 'Laporkan Barang Hilang'
        : 'Laporkan Barang Temuan';
    final description = _finderMode
        ? 'Ceritakan detail barang agar kecerdasan sistem TemuUNAIR segera mencocokkan dengan laporan civitas kampus.'
        : 'Bantu pemiliknya menemukan barang. Laporkan temuan dan verifikasi melalui alur yang aman.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF101FC2), Color(0xFF1E2EAA)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2B174992),
            blurRadius: 28,
            offset: Offset(0, 13),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -13,
            top: -4,
            child: TIcon(
              'search',
              size: 84,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const TBadge(
                    'PRIORITAS TEMU',
                    tone: 'yellow',
                    icon: 'sparkle',
                    iconSize: 13,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sistem Siaga UNAIR',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFFDCE8FB),
                  fontSize: 12,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 15),
              Tap(
                onTap: () =>
                    state.go(_finderMode ? 'report-lost' : 'report-found'),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE27A),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2811234A),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Buat Laporan Baru',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 7),
                      const TIcon('next', size: 17, color: AppColors.navy),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _heroAction(
                      'search',
                      _finderMode ? 'Cari di Katalog' : 'Lapor Temuan',
                      () => state.go(_finderMode ? 'search' : 'report-found'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _heroAction(
                      'qr',
                      'Scan QR Serah',
                      () => state.go('qr-scanner'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroAction(String icon, String label, VoidCallback onTap) {
    return Tap(
      onTap: onTap,
      child: Container(
        height: 43,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TIcon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeading({
    required String title,
    required String trailing,
    required String action,
    required VoidCallback onAction,
  }) {
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF2FF),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            trailing,
            style: const TextStyle(
              color: AppColors.blue,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const Spacer(),
        Tap(
          onTap: onAction,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                action,
                style: const TextStyle(
                  color: AppColors.blue,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TIcon('next', size: 15, color: AppColors.blue),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reportCard(Report report) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C18345A),
            blurRadius: 15,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ItemThumb(
                report: report,
                width: 78,
                height: 78,
                radius: 12,
                headers: state.api.headersForUrl(report.image ?? ''),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            report.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 15,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (report.category.isNotEmpty)
                          TBadge(report.category, tone: 'blue'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const TIcon('pin', size: 14, color: AppColors.blue),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            report.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const TIcon('clock', size: 13, color: AppColors.muted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            report.date,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F2F5),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                const Icon(Icons.circle, size: 8, color: AppColors.blue),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    report.status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Text(
                  'Realtime',
                  style: TextStyle(fontSize: 10, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Tap(
            onTap: () => state.go('item:${report.id}'),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F3F5),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Lihat Detail Laporan',
                    style: TextStyle(
                      color: AppColors.blue,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 5),
                  TIcon('next', size: 15, color: AppColors.blue),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recommendationCard(Report report) {
    final score = report.score;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C18345A),
            blurRadius: 15,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (score != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1AF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const TIcon('sparkle', size: 15, color: Color(0xFF8B6B00)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$score% Kemiripan Informasi',
                      style: const TextStyle(
                        color: Color(0xFF5E4B00),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TBadge(
                    score >= 85 ? 'Skor Tinggi' : 'Perlu Ditinjau',
                    tone: 'yellow',
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Stack(
                children: [
                  ItemThumb(
                    report: report,
                    width: 78,
                    height: 78,
                    radius: 12,
                    headers: state.api.headersForUrl(report.image ?? ''),
                  ),
                  Positioned(
                    left: 5,
                    top: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.blue,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Text(
                        'TEMU',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const TIcon('pin', size: 14, color: AppColors.blue),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            report.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      report.date,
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
            ],
          ),
          if (report.category.isNotEmpty || report.color.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (report.category.isNotEmpty) _attributeChip(report.category),
                if (report.color.isNotEmpty) _attributeChip(report.color),
              ],
            ),
          ],
          const SizedBox(height: 11),
          Tap(
            onTap: () => state.go('item:${report.id}'),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF0B20C9),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TIcon('check', size: 17, color: Colors.white),
                  SizedBox(width: 7),
                  Text(
                    'Periksa Kecocokan Sekarang',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _attributeChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2F5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TIcon('check', size: 12, color: AppColors.blue),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _safetyNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F2F4),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEAA0),
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: const TIcon('shield', size: 21, color: Color(0xFF806300)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Prosedur Serah Terima Aman',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Seluruh proses pengembalian wajib diverifikasi di titik serah terima kampus untuk mencegah salah klaim.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 7),
                Tap(
                  onTap: () => state.go('help'),
                  child: const Text(
                    'Pelajari Titik Serah Terima Kampus ↗',
                    style: TextStyle(
                      color: AppColors.blue,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
