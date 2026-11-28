import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Stepper;

import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/seed.dart';
import '../app/theme.dart';
import '../app/utils.dart';
import '../app/widgets.dart';

Widget _page(List<Widget> children) {
  return SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class Segmented extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChange,
    this.three = false,
  });

  final List<String> options;
  final String value;
  final ValueChanged<String> onChange;
  final bool three;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EDF3),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: Tap(
                onTap: () => onChange(option),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == option ? Colors.white : null,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: value == option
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
                      color: value == option ? AppColors.blue : AppColors.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class UserHome extends StatelessWidget {
  const UserHome({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final reports = state.reports;
    return _page([
      AppHeader(
        title: 'Halo, Maysha',
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButtonBox(
              icon: 'bell',
              badge: state.unreadCount,
              onTap: () => state.go('notifications'),
            ),
            const SizedBox(width: 8),
            Tap(
              onTap: () => state.go('profile'),
              child: const TAvatar('MP', size: 44),
            ),
          ],
        ),
      ),
      const Text(
        'Mari temukan barangmu hari ini.',
        style: TextStyle(fontSize: 15, color: AppColors.muted),
      ),
      const SizedBox(height: 14),
      Tap(
        onTap: () => state.go('search'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFFE0E6EE)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0B17335E),
                blurRadius: 18,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: const Row(
            children: [
              TIcon('search', size: 22, color: AppColors.ink),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Apa yang sedang kamu cari?',
                  style: TextStyle(color: Color(0xFF8992A3), fontSize: 14),
                ),
              ),
              TIcon('filter', size: 22, color: AppColors.ink),
            ],
          ),
        ),
      ),
      const SizedBox(height: 9),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Text(
              'Coba:',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(width: 6),
            for (final keyword in [
              'AirPods putih',
              'Kartu mahasiswa',
              'Tumbler',
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Tap(
                  onTap: () => state.go('search:$keyword'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      keyword,
                      style: const TextStyle(
                        color: AppColors.blue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 15),
      Container(
        constraints: const BoxConstraints(minHeight: 215),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: AppGradients.hero,
          borderRadius: BorderRadius.circular(23),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2B174992),
              blurRadius: 34,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -18,
              bottom: -10,
              child: TIcon(
                'search',
                size: 76,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TBadge(
                  'Pencarian cerdas',
                  tone: 'yellow',
                  icon: 'sparkle',
                  iconSize: 15,
                ),
                const SizedBox(height: 13),
                const Text(
                  'Kehilangan barang?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const SizedBox(
                  width: 230,
                  child: Text(
                    'Buat laporan agar sistem mencarikan kecocokan terbaik untukmu.',
                    style: TextStyle(
                      color: Color(0xFFDCE8FB),
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                TButton(
                  kind: 'primary',
                  width: 150,
                  minHeight: 42,
                  onTap: () => state.go('report-lost'),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Lapor sekarang',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 6),
                      TIcon('next', size: 15, color: AppColors.navy),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const SectionTitle(title: 'Aksi cepat'),
      Row(
        children: [
          Expanded(
            child: _quickAction(
              context,
              'search',
              'Lapor kehilangan',
              'Cari barangmu',
              'report-lost',
              const Color(0xFFEDF4FF),
              AppColors.blue,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _quickAction(
              context,
              'box',
              'Lapor temuan',
              'Bantu pemiliknya',
              'report-found',
              const Color(0xFFFFF5C6),
              const Color(0xFF917000),
            ),
          ),
        ],
      ),
      SectionTitle(
        title: 'Rekomendasi untukmu',
        action: 'Lihat semua',
        onAction: () => state.go('search'),
      ),
      ReportCard(
        report: reports[0],
        onOpen: () => state.go('item:${reports[0].id}'),
      ),
      const SectionTitle(title: 'Baru dilaporkan'),
      SizedBox(
        height: 212,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: reports.length - 1,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final report = reports[index + 1];
            return SizedBox(
              width: 160,
              child: Tap(
                onTap: () => state.go('item:${report.id}'),
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ItemThumb(
                        report: report,
                        width: 142,
                        height: 110,
                        radius: 12,
                      ),
                      const SizedBox(height: 8),
                      TBadge(
                        report.type == ReportType.lost ? 'Hilang' : 'Temuan',
                        tone: report.type == ReportType.lost ? 'red' : 'blue',
                      ),
                      const SizedBox(height: 7),
                      Text(
                        report.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        report.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const SectionTitle(title: 'Jelajahi kategori'),
      Row(
        children: [
          _category(
            context,
            'Elektronik',
            'sparkle',
            const Color(0xFFEAF6FF),
            const Color(0xFF1671BA),
          ),
          const SizedBox(width: 7),
          _category(
            context,
            'Dokumen',
            'file',
            const Color(0xFFF1EDFF),
            const Color(0xFF7356B6),
          ),
          const SizedBox(width: 7),
          _category(
            context,
            'Aksesori',
            'bookmark',
            const Color(0xFFFFF0E7),
            const Color(0xFFB56B36),
          ),
          const SizedBox(width: 7),
          _category(
            context,
            'Lainnya',
            'box',
            const Color(0xFFE8F7F2),
            const Color(0xFF20856E),
          ),
        ],
      ),
    ]);
  }

  Widget _quickAction(
    BuildContext context,
    String icon,
    String title,
    String subtitle,
    String route,
    Color bg,
    Color fg,
  ) {
    return Tap(
      onTap: () => state.go(route),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: TIcon(icon, size: 22, color: fg),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _category(
    BuildContext context,
    String label,
    String icon,
    Color bg,
    Color fg,
  ) {
    return Expanded(
      child: Tap(
        onTap: () => state.go('search:$label'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TIcon(icon, size: 22, color: fg),
              const SizedBox(height: 7),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.state, this.initialQuery = ''});

  final AppState state;
  final String initialQuery;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final TextEditingController _controller;
  String _filter = 'Semua';
  String _sort = 'Kecocokan';
  final List<String> _recent = [
    'AirPods putih',
    'Tumbler biru FST',
    'Kartu mahasiswa',
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _query => _controller.text.trim();

  @override
  Widget build(BuildContext context) {
    final reports = widget.state.reports.where((r) {
      final matchFilter =
          _filter == 'Semua' ||
          (_filter == 'Hilang'
              ? r.type == ReportType.lost
              : r.type == ReportType.found);
      final q = _query.toLowerCase();
      final matchQuery =
          q.isEmpty ||
          '${r.name} ${r.description} ${r.category} ${r.color} ${r.location}'
              .toLowerCase()
              .contains(q);
      return matchFilter && matchQuery;
    }).toList();

    return _page([
      AppHeader(
        title: 'Cari barang',
        onNotify: () => widget.state.go('notifications'),
      ),
      Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFE0E6EE)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B17335E),
              blurRadius: 18,
              offset: Offset(0, 4),
            ),
          ],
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
                  hintText: 'Nama, ciri, atau deskripsi barang',
                  hintStyle: TextStyle(color: Color(0xFF8992A3), fontSize: 14),
                ),
                style: const TextStyle(fontSize: 14, color: AppColors.ink),
              ),
            ),
            if (_query.isNotEmpty)
              Tap(
                onTap: () => setState(() => _controller.clear()),
                child: const TIcon('close', size: 20, color: AppColors.muted),
              ),
            const SizedBox(width: 10),
            Tap(
              onTap: () => _showFilters(),
              child: const TIcon('filter', size: 20, color: AppColors.muted),
            ),
          ],
        ),
      ),
      if (_query.isEmpty) ...[
        if (_recent.isNotEmpty) ...[
          SectionTitle(
            title: 'Pencarian terbaru',
            action: 'Hapus',
            onAction: () => setState(_recent.clear),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              children: [
                for (final item in _recent)
                  Container(
                    constraints: const BoxConstraints(minHeight: 47),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFEDF0F4)),
                      ),
                    ),
                    child: Tap(
                      onTap: () => setState(() => _controller.text = item),
                      child: Row(
                        children: [
                          const TIcon(
                            'clock',
                            size: 18,
                            color: AppColors.muted,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              item,
                              style: const TextStyle(
                                fontSize: 13,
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
        ],
        const SectionTitle(title: 'Saran kata kunci'),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final chip in [
              'Elektronik',
              'Dompet',
              'Kunci',
              'Dokumen',
              'Botol',
            ])
              Tap(
                onTap: () => setState(() => _controller.text = chip),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFFDBE2EB)),
                  ),
                  child: Text(
                    chip,
                    style: const TextStyle(fontSize: 12, color: AppColors.ink),
                  ),
                ),
              ),
          ],
        ),
      ],
      Container(
        margin: const EdgeInsets.only(top: 20, bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _query.isEmpty ? 'Kecocokan teratas' : 'Hasil “$_query”',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${reports.length} barang ditemukan',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Tap(
              onTap: () => setState(
                () => _sort = _sort == 'Kecocokan' ? 'Terbaru' : 'Kecocokan',
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const TIcon('filter', size: 16, color: AppColors.blue),
                  const SizedBox(width: 5),
                  Text(
                    _sort,
                    style: const TextStyle(
                      color: AppColors.blue,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (reports.isEmpty)
        EmptyState(
          icon: 'search',
          title: 'Belum ada hasil',
          text: 'Coba kata kunci lain atau ubah filter pencarian.',
          action: 'Hapus pencarian',
          onAction: () => setState(_controller.clear),
        )
      else
        Column(
          children: [
            for (final report in reports)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ReportCard(
                  report: report,
                  onOpen: () => widget.state.go('item:${report.id}'),
                ),
              ),
          ],
        ),
      const InfoNote(
        text: 'Skor kecocokan adalah indikator rekomendasi, bukan jaminan identitas barang.',
      ),
    ]);
  }

  Future<void> _showFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter pencarian',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Tap(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const TIcon(
                        'close',
                        size: 20,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Status',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              StatefulBuilder(
                builder: (context, setLocal) => Segmented(
                  options: const ['Semua', 'Hilang', 'Ditemukan'],
                  value: _filter,
                  onChange: (v) {
                    setState(() => _filter = v);
                    setLocal(() {});
                  },
                ),
              ),
              const SizedBox(height: 13),
              const Text(
                'Kategori',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              _select(['Semua kategori', 'Elektronik', 'Dokumen', 'Aksesori']),
              const SizedBox(height: 13),
              const Text(
                'Lokasi',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              _select([
                'Semua lokasi UNAIR',
                'Kampus A',
                'Kampus B',
                'Kampus C',
              ]),
              const SizedBox(height: 13),
              const Text(
                'Rentang tanggal',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFFDBE2EB)),
                ),
                alignment: Alignment.centerLeft,
                child: const Text(
                  'Pilih tanggal',
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 16),
              TButton(
                label: 'Terapkan filter',
                onTap: () {
                  Navigator.of(context).pop();
                  setState(() {});
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _select(List<String> options) {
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
          value: options.first,
          isExpanded: true,
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (_) {},
        ),
      ),
    );
  }
}

class MyReports extends StatefulWidget {
  const MyReports({super.key, required this.state});

  final AppState state;

  @override
  State<MyReports> createState() => _MyReportsState();
}

class _MyReportsState extends State<MyReports> {
  String _tab = 'Semua';

  List<Report> get _mine => widget.state.reports
      .where(
        (r) =>
            r.owner == 'Maysha Putri' ||
            ['TMU-2474', 'TMU-2458'].contains(r.id),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final mine = _mine;
    final list = mine.where((r) {
      if (_tab == 'Semua') return true;
      if (_tab == 'Hilang') return r.type == ReportType.lost;
      return r.type == ReportType.found;
    }).toList();

    return _page([
      AppHeader(
        title: 'Laporan Saya',
        onNotify: () => widget.state.go('notifications'),
      ),
      const Text(
        'Pantau progres dan kelola laporanmu.',
        style: TextStyle(fontSize: 15, color: AppColors.muted),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: AppGradients.summary,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2517558D),
              blurRadius: 30,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            _summaryStat('${mine.length}', 'Total laporan'),
            _summaryStat(
              '${mine.where((r) => r.status == 'Matched').length}',
              'Sudah cocok',
            ),
            _summaryStat(
              '${mine.where((r) => r.status == 'Resolved').length}',
              'Selesai',
              last: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Segmented(
        options: const ['Semua', 'Hilang', 'Ditemukan'],
        value: _tab,
        onChange: (v) => setState(() => _tab = v),
        three: true,
      ),
      if (list.isEmpty)
        EmptyState(
          icon: 'file',
          title: 'Belum ada laporan',
          text: 'Laporan yang kamu buat akan tampil di sini.',
          action: 'Buat laporan',
          onAction: () => widget.state.go('report'),
        )
      else
        for (final report in list)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x10213E67),
                  blurRadius: 20,
                  offset: Offset(0, 7),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Tap(
                  onTap: () => widget.state.go('item:${report.id}'),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        ItemThumb(report: report),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: [
                                  TBadge(
                                    report.type == ReportType.lost
                                        ? 'Hilang'
                                        : 'Ditemukan',
                                    tone: report.type == ReportType.lost
                                        ? 'red'
                                        : 'blue',
                                  ),
                                  TBadge(
                                    report.status,
                                    tone: report.status == 'Resolved'
                                        ? 'green'
                                        : report.status == 'Cancelled'
                                        ? 'red'
                                        : 'yellow',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text(
                                report.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const TIcon(
                                    'pin',
                                    size: 14,
                                    color: AppColors.muted,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      report.location,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${report.date} • ${report.score != null ? '${math.max(1, (report.score! / 24).round())} potensi cocok' : 'Belum ada kecocokan'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const TIcon('next', size: 20, color: Color(0xFF8B95A7)),
                      ],
                    ),
                  ),
                ),
                Container(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.line)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        _action(
                          'Detail',
                          () => widget.state.go('item:${report.id}'),
                        ),
                        if (![
                          'Resolved',
                          'Cancelled',
                          'Rejected',
                        ].contains(report.status)) ...[
                          _action(
                            'Edit',
                            () => widget.state.go(
                              report.type == ReportType.lost
                                  ? 'report-lost'
                                  : 'report-found',
                            ),
                          ),
                          _action('Kecocokan', () => widget.state.go('search')),
                          _action(
                            'Batalkan',
                            () => _confirmCancel(report),
                            danger: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
    ]);
  }

  Widget _summaryStat(String value, String label, {bool last = false}) {
    return Expanded(
      child: Container(
        decoration: last
            ? null
            : const BoxDecoration(
                border: Border(right: BorderSide(color: Color(0x33FFFFFF))),
              ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFE7F5FF), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(String label, VoidCallback onTap, {bool danger = false}) {
    return Tap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            color: danger ? AppColors.red : AppColors.blue,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _confirmCancel(Report report) async {
    final confirmed = await showDialog<bool>(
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
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Batalkan laporan?',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Tap(
                    onTap: () => Navigator.of(context).pop(false),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const TIcon(
                        'close',
                        size: 20,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Laporan ${report.name} akan berhenti menerima rekomendasi baru. Riwayat tetap tersimpan.',
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 16),
              TButton(
                kind: 'danger',
                label: 'Ya, batalkan laporan',
                onTap: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 8),
              TButton(
                kind: 'ghost',
                label: 'Pertahankan',
                onTap: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true) {
      widget.state.updateReportStatus(report.id, 'Cancelled');
      widget.state.showToast('Laporan dibatalkan.');
    }
  }
}

class ReportChoice extends StatelessWidget {
  const ReportChoice({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _page([
      AppHeader(title: 'Buat laporan', back: true, onBack: state.back),
      const Text(
        'Pilih jenis laporan untuk memulai.',
        style: TextStyle(fontSize: 15, color: AppColors.muted),
      ),
      const SizedBox(height: 14),
      _choice(
        icon: 'search',
        title: 'Barang hilang',
        subtitle: 'Buat laporan untuk mendapat rekomendasi barang yang cocok.',
        tone: const Color(0xFFFDECEE),
        color: const Color(0xFFB44650),
        onTap: () => state.go('report-lost'),
      ),
      const SizedBox(height: 12),
      _choice(
        icon: 'box',
        title: 'Barang ditemukan',
        subtitle: 'Unggah foto dan bantu barang kembali ke pemiliknya.',
        tone: const Color(0xFFEAF2FF),
        color: AppColors.blue,
        onTap: () => state.go('report-found'),
      ),
      const InfoNote(
        text: 'Informasi sensitif akan disembunyikan dan digunakan untuk verifikasi kepemilikan.',
        icon: 'shield',
      ),
    ]);
  }

  Widget _choice({
    required String icon,
    required String title,
    required String subtitle,
    required Color tone,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: tone,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: TIcon(icon, size: 32, color: color),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.muted,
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

class ReportForm extends StatefulWidget {
  const ReportForm({super.key, required this.state, required this.type});

  final AppState state;
  final ReportType type;

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  int _step = 1;
  bool _analyzing = false;
  String _photo = '';
  final Set<String> _errors = {};

  final _name = TextEditingController();
  final _category = TextEditingController();
  final _color = TextEditingController();
  final _condition = TextEditingController();
  final _location = TextEditingController();
  final _date = TextEditingController();
  final _time = TextEditingController();
  final _description = TextEditingController();
  final _characteristic = TextEditingController();

  bool get _isFound => widget.type == ReportType.found;

  @override
  void dispose() {
    for (final c in [
      _name,
      _category,
      _color,
      _condition,
      _location,
      _date,
      _time,
      _description,
      _characteristic,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _validate() {
    final needed = _step == 1
        ? ['name', 'category', 'color']
        : (_step == 2
              ? ['location', 'date', 'time', 'description']
              : <String>[]);
    final errors = <String>{};
    for (final key in needed) {
      final value = switch (key) {
        'name' => _name.text,
        'category' => _category.text,
        'color' => _color.text,
        'location' => _location.text,
        'date' => _date.text,
        'time' => _time.text,
        'description' => _description.text,
        _ => '',
      };
      if (value.trim().isEmpty) errors.add(key);
    }
    if (_isFound && _step == 1 && _photo.isEmpty) errors.add('photo');
    setState(
      () => _errors
        ..clear()
        ..addAll(errors),
    );
    if (errors.isEmpty) setState(() => _step++);
  }

  void _upload() {
    setState(() => _photo = imgEarbuds);
    if (_isFound) {
      setState(() => _analyzing = true);
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() {
          _name.text = 'AirPods Pro Gen 2';
          _category.text = 'Elektronik';
          _color.text = 'Putih';
          _condition.text = 'Baik';
          _analyzing = false;
        });
      });
    }
  }

  void _submit() {
    final report = Report(
      id: 'TMU-${math.Random().nextInt(900) + 3000}',
      type: widget.type,
      name: _name.text,
      category: _category.text,
      color: _color.text,
      location: _location.text,
      date: '${_date.text}, ${_time.text}',
      description: _description.text,
      status: 'Menunggu verifikasi',
      image: _photo.isNotEmpty ? _photo : imageForCategory(_category.text),
      owner: 'Maysha Putri',
    );
    widget.state.submitReport(report);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            title: _isFound ? 'Lapor barang temuan' : 'Lapor barang hilang',
            back: true,
            onBack: _step > 1
                ? () => setState(() => _step--)
                : widget.state.back,
          ),
          Stepper(step: _step),
          if (_step == 1) _stepOne(),
          if (_step == 2) _stepTwo(),
          if (_step == 3) _stepThree(),
          const SizedBox(height: 24),
          TButton(
            onTap: () => _step < 3 ? _validate() : _submit(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _step < 3 ? 'Lanjutkan' : 'Kirim laporan',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 9),
                const TIcon('next', size: 18, color: Colors.white),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepOne() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isFound) ...[
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEAF2FF), Color(0xFFF2EDFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFD8E4FA)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TIcon('sparkle', size: 22, color: AppColors.blue),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Deteksi foto dengan AI',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Simulasi YOLO dan CLIP akan menyarankan detail yang tetap dapat kamu ubah.',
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
          const SizedBox(height: 16),
        ],
        Tap(
          onTap: _upload,
          child: DashedBox(
            child: Container(
              height: 190,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FBFF),
                borderRadius: BorderRadius.circular(17),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_photo.isNotEmpty)
                    Image.asset(_photo, fit: BoxFit.cover)
                  else
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const TIcon('camera', size: 34, color: AppColors.blue),
                        const SizedBox(height: 6),
                        Text(
                          _isFound
                              ? 'Foto barang ditemukan'
                              : 'Tambahkan foto (opsional)',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Ambil foto atau pilih dari galeri',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  if (_analyzing)
                    Container(
                      color: const Color(0xD9103B80),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Menganalisis objek & ciri visual...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Nama barang',
          error: _errors.contains('name'),
          child: TextField(
            controller: _name,
            decoration: tInputDecoration(hint: 'Contoh: AirPods Pro'),
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Kategori',
          error: _errors.contains('category'),
          child: _dropdown(_category, [
            'Elektronik',
            'Dokumen',
            'Aksesori',
            'Botol minum',
            'Lainnya',
          ], 'Pilih kategori'),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Warna dominan',
          error: _errors.contains('color'),
          child: TextField(
            controller: _color,
            decoration: tInputDecoration(hint: 'Contoh: Putih'),
          ),
        ),
        if (_isFound) ...[
          const SizedBox(height: 16),
          TField(
            label: 'Kondisi barang',
            child: _dropdown(_condition, [
              'Baik',
              'Rusak ringan',
              'Rusak berat',
            ], 'Pilih kondisi'),
          ),
        ],
        if (_errors.isNotEmpty) ...[
          const SizedBox(height: 14),
          const InlineError('Lengkapi semua kolom wajib sebelum melanjutkan.'),
        ],
      ],
    );
  }

  Widget _stepTwo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TField(
          label: _isFound ? 'Lokasi ditemukan' : 'Lokasi kehilangan',
          error: _errors.contains('location'),
          child: _dropdown(_location, [
            'Perpustakaan Kampus B',
            'FST UNAIR',
            'FISIP UNAIR',
            'Kampus C',
          ], 'Pilih lokasi'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TField(
                label: 'Tanggal',
                error: _errors.contains('date'),
                child: _dateField(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TField(
                label: 'Waktu',
                error: _errors.contains('time'),
                child: _timeField(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Deskripsi detail',
          error: _errors.contains('description'),
          child: TextField(
            controller: _description,
            maxLines: 4,
            decoration: tInputDecoration(
              hint: 'Jelaskan bentuk, merek, dan kondisi barang...',
            ),
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Ciri khusus untuk verifikasi',
          child: TextField(
            controller: _characteristic,
            maxLines: 3,
            decoration: tInputDecoration(
              hint: 'Informasi ini tidak ditampilkan secara publik.',
            ),
          ),
        ),
        if (_errors.isNotEmpty) ...[
          const SizedBox(height: 14),
          const InlineError('Lengkapi semua kolom wajib sebelum melanjutkan.'),
        ],
      ],
    );
  }

  Widget _stepThree() {
    final rows = <List<String>>[
      ['Lokasi', _location.text],
      ['Tanggal', _date.text],
      ['Waktu', _time.text],
      ['Deskripsi', _description.text],
      if (_isFound) ['Kondisi', _condition.text],
    ];
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TBadge(
            _isFound ? 'BARANG DITEMUKAN' : 'BARANG HILANG',
            tone: _isFound ? 'blue' : 'red',
          ),
          const SizedBox(height: 8),
          const Text(
            'Periksa laporanmu',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _photo.isNotEmpty
                      ? Image.asset(
                          _photo,
                          width: 62,
                          height: 62,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          width: 62,
                          height: 62,
                          color: const Color(0xFFEAF2FF),
                          alignment: Alignment.center,
                          child: const TIcon(
                            'image',
                            size: 24,
                            color: AppColors.blue,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _name.text,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_category.text} • ${_color.text}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (final row in rows)
            RowItem(a: row[0], b: row[1].isEmpty ? '-' : row[1]),
          const InfoNote(
            text: 'Dengan mengirim, kamu menyatakan informasi ini benar.',
            icon: 'shield',
          ),
        ],
      ),
    );
  }

  Widget _dropdown(
    TextEditingController controller,
    List<String> options,
    String hint,
  ) {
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
          value: options.contains(controller.text) ? controller.text : null,
          isExpanded: true,
          hint: Text(
            hint,
            style: const TextStyle(fontSize: 14, color: Color(0xFF8992A3)),
          ),
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (value) => setState(() => controller.text = value ?? ''),
        ),
      ),
    );
  }

  Widget _dateField() {
    return Tap(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: now,
          firstDate: DateTime(now.year - 2),
          lastDate: DateTime(now.year + 1),
        );
        if (picked != null) {
          setState(() => _date.text = formatIndonesianDate(picked));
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
          _date.text.isEmpty ? 'Pilih tanggal' : _date.text,
          style: TextStyle(
            fontSize: 14,
            color: _date.text.isEmpty ? const Color(0xFF8992A3) : AppColors.ink,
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
            () => _time.text =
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
          _time.text.isEmpty ? 'Pilih waktu' : _time.text,
          style: TextStyle(
            fontSize: 14,
            color: _time.text.isEmpty ? const Color(0xFF8992A3) : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class ItemDetail extends StatelessWidget {
  const ItemDetail({super.key, required this.state, required this.report});

  final AppState state;
  final Report report;

  @override
  Widget build(BuildContext context) {
    final saved = state.saved.contains(report.id);
    return _page([
      AppHeader(
        title: 'Detail barang',
        back: true,
        onBack: state.back,
        action: Tap(
          onTap: () => state.toggleSave(report.id),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              IconButtonBox(icon: 'bookmark'),
              if (saved)
                Positioned(
                  right: 7,
                  top: 7,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: AppColors.yellow,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      Container(
        height: 255,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0xFFEAF2FF),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ItemThumb(
              report: report,
              width: double.infinity,
              height: 255,
              radius: 0,
            ),
            if (report.score != null)
              Positioned(
                left: 12,
                bottom: 12,
                child: TBadge(
                  '${report.score}% cocok',
                  tone: 'green',
                  icon: 'sparkle',
                  iconSize: 15,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      TBadge(
        report.type == ReportType.lost ? 'BARANG HILANG' : 'BARANG DITEMUKAN',
        tone: report.type == ReportType.lost ? 'red' : 'blue',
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
      if (report.score != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: const Color(0xFFE7F6F0),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              const TIcon('sparkle', size: 22, color: Color(0xFF247957)),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kemungkinan kecocokan tinggi',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF247957),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Berdasarkan atribut, lokasi, waktu, dan kemiripan visual.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF247957)),
                    ),
                  ],
                ),
              ),
              Text(
                '${report.score}%',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF247957),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(child: _detailCell('Kategori', report.category)),
          const SizedBox(width: 8),
          Expanded(child: _detailCell('Warna', report.color)),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: _detailCell('Lokasi', report.location)),
          const SizedBox(width: 8),
          Expanded(child: _detailCell('Waktu', report.date)),
        ],
      ),
      const SectionTitle(title: 'Deskripsi'),
      Text(
        report.description,
        style: const TextStyle(
          fontSize: 14,
          height: 1.7,
          color: Color(0xFF536077),
        ),
      ),
      SectionTitle(
        title: report.type == ReportType.lost ? 'Pelapor' : 'Penemu',
      ),
      Tap(
        onTap: () => state.go('chat-room'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: const BoxDecoration(
                  color: Color(0xFFEAF2FF),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  initialsOf(report.owner),
                  style: const TextStyle(
                    color: AppColors.blue,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.owner,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Row(
                      children: [
                        TIcon('shield', size: 14, color: AppColors.green),
                        SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Identitas UNAIR terverifikasi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.green,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const TIcon('next', size: 20, color: AppColors.muted),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          Expanded(
            child: TButton(
              kind: 'secondary',
              onTap: () => state.go('report-suspicious'),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TIcon('shield', size: 18, color: AppColors.navy),
                  SizedBox(width: 6),
                  Text(
                    'Laporkan',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TButton(
              onTap: () => state.go('chat-room'),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TIcon('chat', size: 18, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'Hubungi pelapor',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 13),
      Tap(
        onTap: () => state.go('privacy'),
        child: const Center(
          child: Text(
            'Lihat panduan keamanan & privasi',
            style: TextStyle(
              color: AppColors.blue,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _detailCell(String label, String value) {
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

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final list = widget.state.notifications
        .where((n) => _filter == 'all' || n.type == _filter)
        .toList();
    return _page([
      AppHeader(
        title: 'Notifikasi',
        back: true,
        onBack: widget.state.back,
        action: Tap(
          onTap: widget.state.markAllRead,
          child: const Text(
            'Tandai dibaca',
            style: TextStyle(
              color: AppColors.blue,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final entry in const [
              ['all', 'Semua'],
              ['match', 'Kecocokan'],
              ['chat', 'Pesan'],
              ['appointment', 'Janji temu'],
            ])
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: Tap(
                  onTap: () => setState(() => _filter = entry[0]),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _filter == entry[0]
                          ? AppColors.blue
                          : Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: _filter == entry[0]
                            ? AppColors.blue
                            : const Color(0xFFDBE2EB),
                      ),
                    ),
                    child: Text(
                      entry[1],
                      style: TextStyle(
                        fontSize: 12,
                        color: _filter == entry[0]
                            ? Colors.white
                            : AppColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (list.isEmpty)
        const EmptyState(
          icon: 'bell',
          title: 'Tidak ada notifikasi',
          text: 'Notifikasi kategori ini belum tersedia.',
        )
      else
        for (final n in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tap(
              onTap: () {
                widget.state.markRead(n.id);
                if (n.type == 'chat') {
                  widget.state.go('chat-room');
                } else if (n.type == 'appointment') {
                  widget.state.go('qr-code');
                } else {
                  widget.state.go('item:TMU-2481');
                }
              },
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: n.unread ? const Color(0xFFEEF4FF) : Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: n.unread ? const Color(0xFFD7E5FC) : AppColors.line,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 39,
                      height: 39,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6EFFF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: TIcon(
                        n.type == 'chat'
                            ? 'chat'
                            : n.type == 'appointment'
                            ? 'calendar'
                            : 'sparkle',
                        size: 20,
                        color: AppColors.blue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            n.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            n.text,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.45,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            '5 menit lalu',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF8993A4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (n.unread)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 6),
                        decoration: const BoxDecoration(
                          color: AppColors.blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
    ]);
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _page([
      AppHeader(title: 'Profil', onNotify: () => state.go('notifications')),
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
                    '042211533001 • Fakultas Sains dan Teknologi',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 7),
                  const TBadge(
                    'Identitas UNAIR terverifikasi',
                    tone: 'green',
                    icon: 'shield',
                    iconSize: 14,
                  ),
                ],
              ),
            ),
            Tap(
              onTap: () => state.go('edit-profile'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Text(
                  'Ubah',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
            _stat('2', 'Laporan hilang', () => state.go('my-lost')),
            _stat('3', 'Laporan temuan', () => state.go('my-found')),
            _stat('1', 'Diselesaikan', () => state.go('handovers'), last: true),
          ],
        ),
      ),
      ProfileGroup(
        title: 'Aktivitas',
        items: const [
          ['my-lost', 'search', 'Laporan kehilangan'],
          ['my-found', 'box', 'Laporan temuan'],
          ['saved', 'bookmark', 'Barang tersimpan'],
          ['transactions', 'file', 'Riwayat transaksi'],
          ['handovers', 'shield', 'Riwayat serah terima'],
        ],
        onTap: state.go,
      ),
      ProfileGroup(
        title: 'Akun & bantuan',
        items: const [
          ['settings', 'settings', 'Pengaturan'],
          ['help', 'help', 'Pusat bantuan'],
          ['privacy', 'lock', 'Privasi & keamanan'],
          ['about', 'sparkle', 'Tentang Temu UNAIR'],
        ],
        onTap: state.go,
      ),
      const SizedBox(height: 20),
      TButton(
        onTap: () => state.go('logout'),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TIcon('logout', size: 18, color: Color(0xFFBB444F)),
            SizedBox(width: 8),
            Text(
              'Keluar dari akun',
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

  Widget _stat(
    String value,
    String label,
    VoidCallback onTap, {
    bool last = false,
  }) {
    return Expanded(
      child: Tap(
        onTap: onTap,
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
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfileGroup extends StatelessWidget {
  const ProfileGroup({
    super.key,
    required this.title,
    required this.items,
    required this.onTap,
  });

  final String title;
  final List<List<String>> items;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title: title),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++)
                Container(
                  constraints: const BoxConstraints(minHeight: 54),
                  decoration: BoxDecoration(
                    border: i == items.length - 1
                        ? null
                        : const Border(
                            bottom: BorderSide(color: Color(0xFFEDF0F4)),
                          ),
                  ),
                  child: Tap(
                    onTap: () => onTap(items[i][0]),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF2FF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: TIcon(
                            items[i][1],
                            size: 20,
                            color: AppColors.blue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            items[i][2],
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const TIcon('next', size: 20, color: AppColors.muted),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class GenericUserPage extends StatelessWidget {
  const GenericUserPage({super.key, required this.state, required this.route});

  final AppState state;
  final String route;

  @override
  Widget build(BuildContext context) {
    final info =
        menuMap[route] ??
        const MenuInfo('Informasi', 'Informasi Temu UNAIR.', 'file');
    final selected = route == 'saved'
        ? state.reports.where((r) => state.saved.contains(r.id)).toList()
        : route == 'my-lost'
        ? state.reports.where((r) => r.type == ReportType.lost).toList()
        : route == 'my-found'
        ? state.reports.where((r) => r.type == ReportType.found).toList()
        : state.reports.take(2).toList();

    return _page([
      AppHeader(title: info.title, back: true, onBack: state.back),
      Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF2FF),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            TIcon(info.icon, size: 22, color: AppColors.blue),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                info.subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Color(0xFF53647D),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (route == 'edit-profile') _editProfile(context),
      if (route == 'settings') _settings(context),
      if (route == 'help') _help(context),
      if (route == 'privacy') _privacy(context),
      if (route == 'about') _about(context),
      if (![
        'edit-profile',
        'settings',
        'help',
        'privacy',
        'about',
      ].contains(route))
        if (selected.isEmpty)
          EmptyState(
            icon: info.icon,
            title: 'Belum ada aktivitas',
            text: 'Aktivitas baru akan muncul di halaman ini.',
          )
        else
          for (final report in selected)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ReportCard(
                report: report,
                onOpen: () => state.go('item:${report.id}'),
              ),
            ),
    ]);
  }

  Widget _editProfile(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TField(
          label: 'Nama lengkap',
          child: TextField(
            controller: TextEditingController(text: 'Maysha Putri'),
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Email UNAIR',
          child: TextField(
            controller: TextEditingController(text: 'maysha.putri@unair.ac.id'),
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Nomor telepon',
          child: TextField(
            controller: TextEditingController(text: '0812 3456 7890'),
          ),
        ),
        const SizedBox(height: 16),
        TButton(label: 'Simpan perubahan', onTap: () => state.go('profile')),
      ],
    );
  }

  Widget _settings(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                                'Notifikasi kecocokan',
                                'Notifikasi pesan',
                                'Pengingat serah terima',
                                'Gunakan autentikasi biometrik',
                              ][i],
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              i == 3
                                  ? 'Memerlukan dukungan perangkat'
                                  : 'Disarankan untuk tetap aktif',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _Switch(initial: i < 3),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TButton(
          kind: 'secondary',
          label: 'Simulasikan sesi berakhir',
          onTap: () => state.go('session-expired'),
        ),
      ],
    );
  }

  Widget _help(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                  constraints: const BoxConstraints(minHeight: 54),
                  decoration: BoxDecoration(
                    border: i == 3
                        ? null
                        : const Border(
                            bottom: BorderSide(color: Color(0xFFEDF0F4)),
                          ),
                  ),
                  child: Tap(
                    onTap: () => state.go('help-detail'),
                    child: Row(
                      children: [
                        const TIcon('help', size: 20, color: AppColors.blue),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            const [
                              'Bagaimana skor kecocokan bekerja?',
                              'Cara memverifikasi kepemilikan',
                              'Prosedur serah terima aman',
                              'Hubungi petugas Lost & Found',
                            ][i],
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const TIcon('next', size: 20, color: AppColors.muted),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _privacy(BuildContext context) {
    return _article(const [
      [
        'Privasi adalah prioritas kami',
        'Temu UNAIR hanya menampilkan informasi yang diperlukan untuk proses pencarian. Identitas, ciri rahasia barang, dan detail transaksi dilindungi.',
      ],
      [
        'Penggunaan data',
        'Data laporan digunakan untuk pencocokan, verifikasi kepemilikan, dan keamanan serah terima dalam simulasi aplikasi ini.',
      ],
      [
        'Keamanan akun',
        'Jangan pernah membagikan kata sandi Cybercampus atau kode verifikasi kepada pengguna lain.',
      ],
    ]);
  }

  Widget _about(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          const TLogo(size: 96, radius: 26),
          const SizedBox(height: 14),
          const Text(
            'Lost today, found together',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Temu UNAIR adalah ekosistem Lost & Found cerdas dan eksklusif untuk sivitas akademika Universitas Airlangga.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.7,
              color: Color(0xFF536077),
            ),
          ),
          const SizedBox(height: 18),
          _article(const [
            [
              'Teknologi yang membantu',
              'Pencocokan semantik NLP, aturan atribut, CLIP visual similarity, dan deteksi objek YOLO bekerja bersama untuk memberikan rekomendasi yang tetap dapat ditinjau pengguna.',
            ],
            [
              'Versi prototipe',
              'Semua integrasi AI, autentikasi, chat, dan QR pada prototipe ini disimulasikan secara lokal.',
            ],
          ]),
        ],
      ),
    );
  }

  Widget _article(List<List<String>> sections) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final section in sections) ...[
          const SizedBox(height: 18),
          Text(
            section[0],
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            section[1],
            style: const TextStyle(
              fontSize: 14,
              height: 1.7,
              color: Color(0xFF536077),
            ),
          ),
        ],
      ],
    );
  }
}

class _Switch extends StatefulWidget {
  const _Switch({required this.initial});

  final bool initial;

  @override
  State<_Switch> createState() => _SwitchState();
}

class _SwitchState extends State<_Switch> {
  late bool _value = widget.initial;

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
