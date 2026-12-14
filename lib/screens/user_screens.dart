import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart' hide Stepper;

import '../app/api.dart';
import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/photo_color.dart';
import '../app/menu.dart';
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
    final recommendations = state.recommendations;
    final featured = recommendations.firstOrNull;
    final latest = reports.where((r) => r.id != featured?.id).toList();
    final user = state.me;
    final keywords = state.meta.suggestedKeywords.take(3).toList();
    return _page([
      AppHeader(
        title: 'Halo, ${user?.firstName ?? 'Pengguna'}',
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
              child: TAvatar(user?.initials ?? 'TU', size: 44),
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
      if (keywords.isNotEmpty) ...[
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
              for (final keyword in keywords)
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
      ],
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
                  kind: 'secondary',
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
      if (featured != null)
        ReportCard(
          report: featured,
          onOpen: () => state.go('item:${featured.id}'),
          api: state.api,
        )
      else
        const EmptyState(
          icon: 'search',
          title: 'Belum ada rekomendasi',
          text:
               'Buat laporan kehilangan atau temuan agar sistem dapat mencarikan kecocokan.',
        ),
      const SectionTitle(title: 'Baru dilaporkan'),
      if (latest.isEmpty)
        const EmptyState(
          icon: 'box',
          title: 'Belum ada laporan baru',
          text: 'Laporan yang dibagikan pengguna akan muncul di sini.',
          action: 'Lapor temuan',
        )
      else
        SizedBox(
          height: 212,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: latest.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final report = latest[index];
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
                          headers: state.api.headersForUrl(report.image ?? ''),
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
          for (final (index, category)
              in state.meta.categories.take(4).toList().indexed) ...[
            if (index > 0) const SizedBox(width: 7),
            _category(
              context,
              category.name,
              const ['sparkle', 'file', 'bookmark', 'box'][index % 4],
              const [
                Color(0xFFEAF6FF),
                Color(0xFFF1EDFF),
                Color(0xFFFFF0E7),
                Color(0xFFE8F7F2),
              ][index % 4],
              const [
                Color(0xFF1671BA),
                Color(0xFF7356B6),
                Color(0xFFB56B36),
                Color(0xFF20856E),
              ][index % 4],
            ),
          ],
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
  Timer? _debounce;
  String _filter = 'Semua';
  String _sort = 'Kecocokan';
  int? _categoryId;
  int? _locationId;
  DateTime? _dateFrom;
  DateTime? _dateTo;
  List<Report> _results = [];
  int _searchId = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
    _results = widget.state.reports;
    if (widget.initialQuery.trim().length >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _run());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  String get _query => _controller.text.trim();
  String? get _typeValue =>
      _filter == 'Hilang' ? 'lost' : (_filter == 'Ditemukan' ? 'found' : null);
  String get _sortValue => _sort == 'Terbaru' ? 'recent' : 'relevance';

  void _onChanged(String _) {
    _searchId++;
    setState(() => _error = null);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), _run);
    if (_query.length < 2) {
      setState(() => _results = widget.state.reports);
    }
  }

  Future<void> _run() async {
    if (!mounted) return;
    _debounce?.cancel();
    final request = ++_searchId;
    final q = _query;
    if (q.length > 200 || (_dateFrom != null && _dateTo != null &&
        _dateFrom!.isAfter(_dateTo!))) {
      setState(() {
        _loading = false;
        _error = q.length > 200 ? 'Pencarian maksimal 200 karakter.'
            : 'Tanggal awal tidak boleh melewati tanggal akhir.';
      });
      return;
    }
    if (q.length < 2) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = q.isEmpty ? null : 'Masukkan minimal 2 karakter untuk mencari.';
          _results = widget.state.reports;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.state.searchReports(
        q,
        type: _typeValue,
        categoryId: _categoryId,
        locationId: _locationId,
        dateFrom: _dateFrom == null ? null : _ymd(_dateFrom!),
        dateTo: _dateTo == null ? null : _ymd(_dateTo!),
        sort: _sortValue,
      );
      if (!mounted || request != _searchId) return;
      setState(() {
        _results = list;
        _loading = false;
      });
    } on ApiException catch (err) {
      if (!mounted || request != _searchId) return;
      setState(() {
        _loading = false;
        _error = err.message;
      });
    } catch (_) {
      if (!mounted || request != _searchId) return;
      setState(() {
        _loading = false;
        _error = 'Pencarian gagal. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _searchByPhoto() async {
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
    } catch (_) {
      if (mounted) widget.state.showError('Galeri tidak dapat dibuka. Periksa izin akses foto.');
      return;
    }
    if (!mounted || picked == null) return;
    _debounce?.cancel();
    final request = ++_searchId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await picked.readAsBytes();
      final upload = await widget.state.uploadImage(
        bytes,
        picked.name.isEmpty ? 'referensi.jpg' : picked.name,
        'report',
      );
      final list = await widget.state.searchByPhoto(
        upload.id,
        type: _typeValue ?? 'found',
      );
      if (!mounted || request != _searchId) return;
      if (list == null) {
        setState(() => _loading = false);
        widget.state.showError(
          'Layanan AI belum tersedia. Coba pencarian kata kunci.',
        );
        return;
      }
      setState(() {
        _results = list;
        _loading = false;
        _controller.text = 'foto referensi';
      });
    } on ApiException catch (err) {
      if (!mounted || request != _searchId) return;
      setState(() {
        _loading = false;
        _error = err.message;
      });
    } catch (_) {
      if (!mounted || request != _searchId) return;
      setState(() {
        _loading = false;
        _error = 'Gagal menganalisis foto. Coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _results.where((r) => r.statusCode != 'selesai');
    final results = active.where((r) => (r.searchScore ?? 100) >= 10).toList();
    final weak = active.where((r) => (r.searchScore ?? 100) < 10).toList();
    final completed = _results.where((r) => r.statusCode == 'selesai').toList();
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
                onChanged: _onChanged,
                onSubmitted: (_) => _run(),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Nama atau ciri barang',
                  hintStyle: TextStyle(color: Color(0xFF8992A3), fontSize: 14),
                ),
                style: const TextStyle(fontSize: 14, color: AppColors.ink),
              ),
            ),
            if (_query.isNotEmpty)
              Tap(
                onTap: () {
                  _controller.clear();
                  setState(() => _results = widget.state.reports);
                  _run();
                },
                child: const TIcon('close', size: 20, color: AppColors.muted),
              ),
            const SizedBox(width: 8),
            Tap(
              onTap: _loading ? null : _searchByPhoto,
              child: const TIcon('camera', size: 21, color: AppColors.blue),
            ),
            const SizedBox(width: 10),
            Tap(
              onTap: _showFilters,
              child: const TIcon('filter', size: 20, color: AppColors.muted),
            ),
          ],
        ),
      ),
      if (_query.isEmpty) ...[
        if (widget.state.recentSearches.isNotEmpty) ...[
          SectionTitle(
            title: 'Pencarian terbaru',
            action: 'Hapus',
            onAction: () => widget.state.clearRecentSearches(),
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
                for (final item in widget.state.recentSearches)
                  Container(
                    constraints: const BoxConstraints(minHeight: 47),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFEDF0F4)),
                      ),
                    ),
                    child: Tap(
                      onTap: () {
                        _controller.text = item;
                        _run();
                      },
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
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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
        if (widget.state.meta.suggestedKeywords.isNotEmpty) ...[
          const SectionTitle(title: 'Saran kata kunci'),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final chip in widget.state.meta.suggestedKeywords)
                Tap(
                  onTap: () {
                    _controller.text = chip;
                    _run();
                  },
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
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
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
                    _query.isEmpty ? 'Kecocokan teratas' : 'Hasil pencarian',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _loading
                        ? 'Mencari…'
                        : '${results.length} hasil utama',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Tap(
              onTap: () {
                setState(
                  () => _sort = _sort == 'Kecocokan' ? 'Terbaru' : 'Kecocokan',
                );
                if (_query.length >= 2) _run();
              },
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
      if (_error != null) InlineError(_error!),
      if (_loading && results.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_results.isEmpty)
        EmptyState(
          icon: 'search',
          title: 'Belum ada hasil',
          text: 'Coba kata kunci lain atau ubah filter pencarian.',
          action: 'Hapus pencarian',
          onAction: () {
            _controller.clear();
            setState(() => _results = widget.state.reports);
          },
        )
      else
        Column(
          children: [
            for (final report in results)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ReportCard(
                  report: report,
                  onOpen: () => widget.state.go('item:${report.id}'),
                  api: widget.state.api,
                ),
              ),
          ],
        ),
      if (!_loading && _error == null && weak.isNotEmpty)
        ExpansionTile(
          title: Text('Relevansi rendah (${weak.length})'),
          children: [
            for (final report in weak)
              ReportCard(
                report: report,
                onOpen: () => widget.state.go('item:${report.id}'),
                api: widget.state.api,
              ),
          ],
        ),
      if (!_loading && _error == null && completed.isNotEmpty)
        ExpansionTile(
          title: Text('Sudah selesai (${completed.length})'),
          children: [
            for (final report in completed)
              ReportCard(
                report: report,
                onOpen: () => widget.state.go('item:${report.id}'),
                api: widget.state.api,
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
        return StatefulBuilder(
          builder: (context, setLocal) {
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
                  Segmented(
                    options: const ['Semua', 'Hilang', 'Ditemukan'],
                    value: _filter,
                    onChange: (v) {
                      setState(() => _filter = v);
                      setLocal(() {});
                    },
                  ),
                  const SizedBox(height: 13),
                  const Text(
                    'Kategori',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 7),
                  _dropdown<int?>(
                    value: _categoryId,
                    options: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Semua kategori'),
                      ),
                      for (final c in widget.state.meta.categories)
                        DropdownMenuItem<int?>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                    ],
                    onChanged: (v) {
                      setState(() => _categoryId = v);
                      setLocal(() {});
                    },
                  ),
                  const SizedBox(height: 13),
                  const Text(
                    'Lokasi',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 7),
                  _dropdown<int?>(
                    value: _locationId,
                    options: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Semua lokasi UNAIR'),
                      ),
                      for (final l in widget.state.meta.locations)
                        DropdownMenuItem<int?>(
                          value: l.id,
                          child: Text(l.name),
                        ),
                    ],
                    onChanged: (v) {
                      setState(() => _locationId = v);
                      setLocal(() {});
                    },
                  ),
                  const SizedBox(height: 13),
                  const Text(
                    'Rentang tanggal',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: Tap(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                              initialDate: _dateFrom ?? DateTime.now(),
                            );
                            if (picked != null) {
                              setLocal(() => _dateFrom = picked);
                            }
                          },
                          child: _dateBox(
                            _dateFrom == null
                                ? 'Dari tanggal'
                                : _ymd(_dateFrom!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Tap(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                              initialDate: _dateTo ?? DateTime.now(),
                            );
                            if (picked != null) {
                              setLocal(() => _dateTo = picked);
                            }
                          },
                          child: _dateBox(
                            _dateTo == null ? 'Sampai tanggal' : _ymd(_dateTo!),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TButton(
                    label: 'Terapkan filter',
                    onTap: () {
                      Navigator.of(context).pop();
                      _run();
                    },
                  ),
                  if (_categoryId != null ||
                      _locationId != null ||
                      _dateFrom != null ||
                      _dateTo != null) ...[
                    const SizedBox(height: 8),
                    TButton(
                      kind: 'ghost',
                      label: 'Reset filter',
                      onTap: () {
                        setState(() {
                          _categoryId = null;
                          _locationId = null;
                          _dateFrom = null;
                          _dateTo = null;
                          _filter = 'Semua';
                        });
                        setLocal(() {});
                        Navigator.of(context).pop();
                        _run();
                      },
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
    if (mounted) _run();
  }

  Widget _dropdown<T>({
    required T value,
    required List<DropdownMenuItem<T>> options,
    required ValueChanged<T?> onChanged,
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
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          items: options,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _dateBox(String label) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFDBE2EB)),
      ),
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        style: const TextStyle(fontSize: 13, color: AppColors.muted),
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

  List<Report> get _mine => widget.state.myReports;

  @override
  void initState() {
    super.initState();
    if (widget.state.myReports.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => widget.state.loadMyReports(),
      );
    }
  }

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
            _summaryStat(
              '${widget.state.summary['totalReports'] ?? mine.length}',
              'Total laporan',
            ),
            _summaryStat(
              '${widget.state.summary['matched'] ?? mine.where((r) => r.statusCode == 'potensi_cocok').length}',
              'Sudah cocok',
            ),
            _summaryStat(
              '${widget.state.summary['completed'] ?? mine.where((r) => r.statusCode == 'selesai').length}',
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
                        ItemThumb(
                          report: report,
                          headers: widget.state.api.headersForUrl(
                            report.image ?? '',
                          ),
                        ),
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
                                    tone: report.statusCode == 'selesai'
                                        ? 'green'
                                        : report.statusCode == 'dibatalkan'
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
      try {
        await widget.state.cancelReport(report.id);
        widget.state.showToast('Laporan dibatalkan.');
      } on ApiException catch (err) {
        widget.state.showError(err.message);
      }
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
  const ReportForm({super.key, required this.state, required this.type, this.pickPhoto});

  final Future<XFile?> Function(ImageSource source)? pickPhoto;

  final AppState state;
  final ReportType type;

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  int _step = 1;
  bool _analyzing = false;
  bool _submitting = false;
  Uint8List? _photoBytes;
  int? _photoUploadId;
  int? _categoryId;
  int? _locationId;
  String? _colorCode;
  String? _conditionCode;
  DateTime? _occurredDate;
  TimeOfDay? _occurredTime;
  final Set<String> _errors = {};

  final _name = TextEditingController();
  final _category = TextEditingController();
  final _color = TextEditingController();
  final _colorOther = TextEditingController();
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
      _colorOther,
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
    final errors = <String>{};
    if (_step == 1) {
      if (_name.text.trim().length < 2) errors.add('name');
      if (_categoryId == null) errors.add('category');
      if (_colorCode == null) errors.add('color');
      if (_colorCode == 'lainnya' && _colorOther.text.trim().isEmpty) {
        errors.add('color');
      }
      if (_isFound && _photoUploadId == null) errors.add('photo');
      if (_isFound && _conditionCode == null) errors.add('condition');
    } else if (_step == 2) {
      if (_locationId == null) errors.add('location');
      if (_occurredDate == null) errors.add('date');
      if (_occurredTime == null) errors.add('time');
      if (_description.text.trim().length < 10) errors.add('description');
      if (_isFound && _characteristic.text.trim().isEmpty) {
        errors.add('ciriKhusus');
      }
    }
    setState(
      () => _errors
        ..clear()
        ..addAll(errors),
    );
    if (errors.isEmpty) setState(() => _step++);
  }

  Future<void> _upload() async {
    if (_analyzing) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const TIcon('camera', color: AppColors.blue),
              title: const Text('Ambil foto dengan kamera'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const TIcon('image', color: AppColors.blue),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
            ListTile(
              title: const Text('Batal'),
              onTap: () => Navigator.pop(sheet),
            ),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;
    final XFile? picked;
    try {
      picked = await (widget.pickPhoto?.call(source) ??
          ImagePicker().pickImage(source: source, maxWidth: 1600));
    } catch (_) {
      if (mounted) {
        widget.state.showError(
          source == ImageSource.camera
              ? 'Kamera tidak dapat dibuka. Periksa izin kamera atau pilih dari galeri.'
              : 'Galeri tidak dapat dibuka. Periksa izin akses foto.',
        );
      }
      return;
    }
    if (!mounted || picked == null) return;
    setState(() => _analyzing = true);
    try {
      final bytes = await picked.readAsBytes();
      final upload = await widget.state.uploadImage(
        bytes,
        picked.name.isEmpty ? 'foto.jpg' : picked.name,
        'report',
      );
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoUploadId = upload.id;
        _errors.remove('photo');
      });
      Map<String, dynamic>? result;
      try {
        result = await widget.state.autofillPhoto(upload.id);
      } on ApiException catch (err) {
        if (err.isUnauthorized) return;
        // Foto sudah tersimpan; kegagalan AI tidak membatalkan unggahan.
      }
      final suggestions = result;
      final colorCode = suggestions?['colorCode']?.toString() ??
          await suggestPhotoColor(bytes);
      if (!mounted) return;
      final suggested = colorCode == null ? null : widget.state.meta.colorByCode(colorCode);
      if (_colorCode == null && suggested != null) {
        setState(() {
          _colorCode = suggested.code;
          _color.text = suggested.label;
          _colorOther.text = suggestions?['colorOther']?.toString() ?? '';
          _errors.remove('color');
        });
      }
      if (suggestions != null) {
        final categoryId = suggestions['categoryId'];
        setState(() {
          if (suggestions['name'] != null && _name.text.trim().isEmpty) {
            _name.text = suggestions['name'].toString();
          }
          if (_categoryId == null && categoryId is num) {
            _categoryId = categoryId.toInt();
            _category.text =
                suggestions['category']?.toString() ??
                widget.state.meta.categoryById(_categoryId!)?.name ??
                '';
          }
          final attrs = suggestions['attributes'];
          if (attrs is List &&
              attrs.isNotEmpty &&
              _description.text.trim().isEmpty) {
            _description.text = attrs.join(', ');
          }
        });
      } else {
        widget.state.showError(
          'Foto terunggah. Layanan AI tidak tersedia; lengkapi detail manual.',
        );
      }
    } on ApiException catch (err) {
      if (mounted) widget.state.showError(err.message);
    } catch (_) {
      if (mounted) widget.state.showError('Gagal mengunggah foto. Coba pilih ulang foto.');
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _submit() async {
    if (_categoryId == null ||
        _colorCode == null ||
        _locationId == null ||
        _occurredDate == null ||
        _occurredTime == null) {
      setState(() => _step = 1);
      _validate();
      return;
    }
    setState(() {
      _submitError = null;
      _submitting = true;
    });
    try {
      final date =
          '${_occurredDate!.year.toString().padLeft(4, '0')}-${_occurredDate!.month.toString().padLeft(2, '0')}-${_occurredDate!.day.toString().padLeft(2, '0')}';
      final time =
          '${_occurredTime!.hour.toString().padLeft(2, '0')}:${_occurredTime!.minute.toString().padLeft(2, '0')}';
      await widget.state.createReport(
        type: widget.type,
        name: _name.text.trim(),
        categoryId: _categoryId!,
        colorCode: _colorCode!,
        colorOther: _colorCode == 'lainnya' ? _colorOther.text.trim() : null,
        locationId: _locationId!,
        occurredDate: date,
        occurredTime: time,
        description: _description.text.trim(),
        ciriKhusus: _characteristic.text.trim().isEmpty
            ? null
            : _characteristic.text.trim(),
        condition: _isFound ? _conditionCode : null,
        imageUploadId: _photoUploadId,
      );
      if (!mounted) return;
      widget.state.go('report-success');
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _submitError = err.statusCode == 408 || err.statusCode == 0
            ? 'Pengiriman belum terkonfirmasi. Periksa Laporan Saya sebelum mengirim ulang.'
            : err.message;
      });
    } catch (_) {
      if (mounted) setState(() => _submitError = 'Periksa Laporan Saya sebelum mengirim ulang.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _submitError;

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
                ? () => setState(() {
                    _submitError = null;
                    _errors.clear();
                    _step--;
                  })
                : widget.state.back,
          ),
          Stepper(step: _step),
          if (_step == 1) _stepOne(),
          if (_step == 2) _stepTwo(),
          if (_step == 3) _stepThree(),
          if (_submitError != null) InlineError(_submitError!),
          const SizedBox(height: 24),
          TButton(
            onTap: _submitting || _analyzing
                ? null
                : () => _step < 3 ? _validate() : _submit(),
            disabled: _submitting || _analyzing,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_submitting)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else
                  const TIcon('next', size: 18, color: Colors.white),
                const SizedBox(width: 9),
                Text(
                  _submitting
                      ? 'Mengirim…'
                      : (_step < 3 ? 'Lanjutkan' : 'Kirim laporan'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
                        'Unggah foto untuk meminta saran detail barang. Ketersediaan saran bergantung pada layanan AI.',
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
                  if (_photoBytes != null)
                    Image.memory(_photoBytes!, fit: BoxFit.cover)
                  else
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const TIcon('camera', size: 34, color: AppColors.blue),
                        const SizedBox(height: 6),
                        FieldLabel(
                          _isFound ? 'Foto barang ditemukan' : 'Tambahkan foto (opsional)',
                          isRequired: _isFound,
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
        if (_errors.contains('photo'))
          const InlineError('Tambahkan foto barang temuan untuk melanjutkan.'),
        const SizedBox(height: 16),
        TField(
          label: 'Nama barang',
          isRequired: true,
          errorText: 'Nama barang minimal 2 karakter.',
          error: _errors.contains('name'),
          child: TextField(
            controller: _name,
            maxLength: 120,
            decoration: tInputDecoration(hint: 'Contoh: AirPods Pro'),
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Kategori',
          isRequired: true,
          error: _errors.contains('category'),
          child: _dropdown(
            _category,
            [for (final c in widget.state.meta.categories) c.name],
            'Pilih kategori',
            onChanged: (value) {
              final match = widget.state.meta.categories
                  .where((c) => c.name == value)
                  .firstOrNull;
              setState(() => _categoryId = match?.id);
            },
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Warna dominan',
          isRequired: true,
          error: _errors.contains('color'),
          child: _dropdown(
            _color,
            [for (final c in widget.state.meta.colors) c.label],
            'Pilih warna',
            onChanged: (value) {
              final match = widget.state.meta.colors
                  .where((c) => c.label == value)
                  .firstOrNull;
              setState(() => _colorCode = match?.code);
            },
          ),
        ),
        if (_colorCode == 'lainnya') ...[
          const SizedBox(height: 12),
          TField(
            label: 'Sebutkan warna',
            isRequired: true,
            error: _errors.contains('color'),
            child: TextField(
              controller: _colorOther,
              maxLength: 40,
              decoration: tInputDecoration(hint: 'Contoh: hijau tosca'),
            ),
          ),
        ],
        if (_isFound) ...[
          const SizedBox(height: 16),
          TField(
            label: 'Kondisi barang',
            isRequired: true,
            error: _errors.contains('condition'),
            errorText: 'Pilih kondisi barang temuan.',
            child: _dropdown(
              _condition,
              [for (final c in widget.state.meta.conditions) c.label],
              'Pilih kondisi',
              onChanged: (value) {
                final match = widget.state.meta.conditions
                    .where((c) => c.label == value)
                    .firstOrNull;
                setState(() {
                  _conditionCode = match?.code;
                  if (match != null) _errors.remove('condition');
                });
              },
            ),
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
          isRequired: true,
          error: _errors.contains('location'),
          child: _dropdown(
            _location,
            [for (final l in widget.state.meta.locations) l.name],
            'Pilih lokasi',
            onChanged: (value) {
              final match = widget.state.meta.locations
                  .where((l) => l.name == value)
                  .firstOrNull;
              setState(() => _locationId = match?.id);
            },
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TField(
                label: 'Tanggal',
                isRequired: true,
                error: _errors.contains('date'),
                child: _dateField(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TField(
                label: 'Waktu',
                isRequired: true,
                error: _errors.contains('time'),
                child: _timeField(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Deskripsi detail',
          isRequired: true,
          errorText: 'Deskripsi minimal 10 karakter.',
          error: _errors.contains('description'),
          child: TextField(
            controller: _description,
            maxLength: 2000,
            maxLines: 4,
            decoration: tInputDecoration(
              hint: 'Jelaskan bentuk, merek, dan kondisi barang...',
            ),
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Ciri khusus untuk verifikasi',
          isRequired: _isFound,
          error: _errors.contains('ciriKhusus'),
          errorText: 'Ciri khusus barang temuan wajib diisi.',
          child: TextField(
            controller: _characteristic,
            maxLength: 1000,
            onChanged: (value) {
              if (_errors.contains('ciriKhusus') && value.trim().isNotEmpty) {
                setState(() => _errors.remove('ciriKhusus'));
              }
            },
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
                  child: _photoBytes != null
                      ? Image.memory(
                          _photoBytes!,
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
    String hint, {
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
          onChanged: (value) {
            setState(() => controller.text = value ?? '');
            if (value != null) onChanged?.call(value);
          },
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
        if (picked != null) {
          setState(() {
            _occurredDate = picked;
            _date.text = formatIndonesianDate(picked);
          });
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
          setState(() {
            _occurredTime = picked;
            _time.text =
                '${picked.hour.toString().padLeft(2, '0')}.${picked.minute.toString().padLeft(2, '0')}';
          });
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

class ItemDetail extends StatefulWidget {
  const ItemDetail({
    super.key,
    required this.state,
    required this.report,
    this.relatedReportId,
  });

  final AppState state;
  final Report report;
  final String? relatedReportId;

  @override
  State<ItemDetail> createState() => _ItemDetailState();
}

class _ItemDetailState extends State<ItemDetail> {
  late Report _report = widget.report;
  Future<List<Report>>? _matches;
  bool _loading = false;
  bool _contacting = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final fresh = await widget.state.loadReport(widget.report.id);
      if (!mounted) return;
      setState(() {
        _report = fresh;
        _matches = fresh.isMine ? widget.state.loadReportMatches(fresh) : null;
      });
    } on ApiException catch (err) {
      if (mounted && !err.isUnauthorized) {
        widget.state.showError('Detail belum diperbarui. ${err.message}');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final saved = widget.state.saved.contains(report.id);
    return _page([
      AppHeader(
        title: 'Detail barang',
        back: true,
        onBack: widget.state.back,
        action: Tap(
          onTap: () async {
            await widget.state.toggleSave(report.id);
            if (mounted) setState(() {});
          },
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
              headers: widget.state.api.headersForUrl(report.image ?? ''),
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
            if (_loading)
              const Positioned(
                right: 12,
                top: 12,
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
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
      if (report.myClaim != null) ...[
        const SizedBox(height: 10),
        TBadge(
          report.myClaim!.status == 'disetujui'
              ? report.status
              : report.myClaim!.statusLabel,
          tone: report.myClaim!.status == 'disetujui' ? 'green' : 'yellow',
        ),
      ],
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
      if (report.locationText != null && report.locationText!.isNotEmpty) ...[
        const SizedBox(height: 8),
        _detailCell('Detail lokasi', report.locationText!),
      ],
      if (report.additionalInfo != null &&
          report.additionalInfo!.isNotEmpty) ...[
        const SizedBox(height: 8),
        _detailCell('Info tambahan', report.additionalInfo!),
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
      if ((report.ciriKhusus != null && report.ciriKhusus!.isNotEmpty) ||
          (report.nomorSeri != null && report.nomorSeri!.isNotEmpty)) ...[
        const SectionTitle(title: 'Informasi privat'),
        if (report.ciriKhusus != null && report.ciriKhusus!.isNotEmpty)
          _detailCell('Ciri khusus', report.ciriKhusus!),
        if (report.nomorSeri != null && report.nomorSeri!.isNotEmpty) ...[
          const SizedBox(height: 8),
          _detailCell('Nomor seri', report.nomorSeri!),
        ],
      ],
      SectionTitle(
        title: report.type == ReportType.lost ? 'Pelapor' : 'Penemu',
      ),
      Container(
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
                report.reporterInitials ?? initialsOf(report.owner),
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
                  Row(
                    children: [
                      const TIcon('shield', size: 14, color: AppColors.green),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          report.reporterAffiliation ??
                              'Identitas UNAIR terverifikasi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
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
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (_matches != null) ...[
        const SectionTitle(title: 'Rekomendasi kecocokan'),
        FutureBuilder<List<Report>>(
          future: _matches,
          builder: (context, snapshot) {
            final matches = snapshot.data;
            if (snapshot.hasError) {
              return EmptyState(
                icon: 'search',
                title: 'Rekomendasi belum bisa dimuat',
                text: 'Periksa koneksi internet lalu coba kembali.',
                action: 'Coba lagi',
                onAction: _refresh,
              );
            }
            if (matches == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (matches.isEmpty) {
              return const EmptyState(
                icon: 'search',
                title: 'Belum ada laporan yang cukup cocok',
                text: 'Laporan yang memenuhi ambang kecocokan akan muncul di sini.',
              );
            }
            return Column(
              children: [
                for (final match in matches)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ReportCard(
                      report: match,
                      api: widget.state.api,
                      onOpen: () => widget.state.go('item:${match.id}:${report.id}'),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
      ],
      Row(
        children: [
          Expanded(
            child: TButton(
              kind: 'secondary',
              onTap: _showFlagDialog,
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
          if (!report.isMine && report.statusCode != 'selesai') ...[
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TButton(
                onTap: _contacting || _loading ? null : _contactReporter,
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
        ],
      ),
      const SizedBox(height: 13),
      Tap(
        onTap: () => widget.state.go('privacy'),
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

  Future<void> _contactReporter() async {
    setState(() => _contacting = true);
    try {
      final state = widget.state;
      var relatedId = widget.relatedReportId;
      if (relatedId == null) {
        final seeker = _report.type == ReportType.found;
        final options = await state.contactOptions(
          seeker ? ReportType.lost : ReportType.found,
        );
        if (!mounted) return;
        if (!seeker && options.isEmpty) {
          state.go('report-found');
          state.showError('Buat laporan temuan sebelum menghubungi pelapor.');
          return;
        }
        if (options.isNotEmpty) {
          final choice = await showModalBottomSheet<String>(
            context: context,
            builder: (sheet) => SafeArea(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    title: Text(seeker ? 'Pilih laporan kehilangan' : 'Pilih laporan temuan'),
                    subtitle: const Text('Laporan yang dipilih akan selesai bersama transaksi QR.'),
                  ),
                  for (final report in options)
                    ListTile(
                      title: Text(report.name),
                      subtitle: Text('${report.id} • ${report.location} • ${report.date}'),
                      onTap: () => Navigator.pop(sheet, report.id),
                    ),
                  if (seeker)
                    ListTile(
                      title: const Text('Chat tanpa menautkan laporan'),
                      onTap: () => Navigator.pop(sheet, ''),
                    ),
                ],
              ),
            ),
          );
          if (!mounted || choice == null) return;
          relatedId = choice.isEmpty ? null : choice;
        }
      }
      await state.contactReporter(_report.id, relatedReportId: relatedId);
    } on ApiException catch (err) {
      if (mounted) widget.state.showError(err.message);
    } finally {
      if (mounted) setState(() => _contacting = false);
    }
  }

  Future<void> _showFlagDialog() async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.bg,
        title: const Text('Laporkan informasi'),
        scrollable: true,
        content: ReasonField(reason, minimum: 10, maximum: 1000),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: reason,
            builder: (context, value, _) => TextButton(
              onPressed: value.text.trim().length < 10 ? null : () => Navigator.pop(context, true),
              child: const Text('Kirim'),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && reason.text.trim().length >= 10) {
      try {
        await widget.state.flagReport(_report.id, reason.text.trim());
      } on ApiException catch (err) {
        widget.state.showError(err.message);
      }
    }
    reason.dispose();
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.state.loadNotifications();
    });
  }

  String _timeAgo(DateTime? at) {
    if (at == null) return '';
    final diff = DateTime.now().difference(at.toLocal());
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }

  void _open(AppNotification n) {
    final link = n.link;
    if (link == null) return;
    final ref = link.refId;
    switch (link.route) {
      case 'item':
        if (ref != null) widget.state.go('item:$ref');
        break;
      case 'chat-room':
        if (ref != null) widget.state.go('chat-room:$ref');
        break;
      case 'appointment':
      case 'qr-code':
      case 'handover-complete':
        if (ref != null) widget.state.openHandover(ref);
        break;
      case 'claim-detail':
      case 'claim-review':
        widget.state.go('claims');
        break;
      case 'admin-claim':
        widget.state.go('admin-reports');
        break;
    }
  }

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
                _open(n);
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
                          Text(
                            _timeAgo(n.createdAt),
                            style: const TextStyle(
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
    final me = state.me;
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
            TAvatar(me?.initials ?? 'TU', size: 62),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    me?.name ?? 'Pengguna',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${me?.nimNip ?? '-'} • ${me?.faculty ?? ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 7),
                  TBadge(
                    me?.verified == true
                        ? 'Terverifikasi UNAIR'
                        : 'Belum terverifikasi',
                    tone: me?.verified == true ? 'green' : 'yellow',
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
            _stat(
              '${state.summary['lostReports'] ?? 0}',
              'Laporan hilang',
              () => state.go('my-lost'),
            ),
            _stat(
              '${state.summary['foundReports'] ?? 0}',
              'Laporan temuan',
              () => state.go('my-found'),
            ),
            _stat(
              '${state.summary['completed'] ?? 0}',
              'Diselesaikan',
              () => state.go('handovers'),
              last: true,
            ),
          ],
        ),
      ),
      ProfileGroup(
        title: 'Aktivitas',
        items: const [
          ['my-lost', 'search', 'Laporan kehilangan'],
          ['my-found', 'box', 'Laporan temuan'],
          ['saved', 'bookmark', 'Barang tersimpan'],
          ['chat', 'chat', 'Percakapan'],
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
        kind: 'secondary',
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
        ? state.savedReports
        : route == 'my-lost'
        ? state.myReports.where((r) => r.type == ReportType.lost).toList()
        : route == 'my-found'
        ? state.myReports.where((r) => r.type == ReportType.found).toList()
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
                api: state.api,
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
            controller: TextEditingController(text: state.me?.name ?? ''),
            readOnly: true,
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Email UNAIR',
          child: TextField(
            controller: TextEditingController(text: state.me?.email ?? ''),
            readOnly: true,
          ),
        ),
        const SizedBox(height: 16),
        TField(
          label: 'Nomor telepon',
          child: TextField(
            controller: TextEditingController(text: state.me?.phone ?? ''),
            readOnly: true,
          ),
        ),
        const SizedBox(height: 16),
        TButton(label: 'Kembali ke profil', onTap: () => state.go('profile')),
      ],
    );
  }

  Widget _settings(BuildContext context) {
    return _NotificationSettings(state: state);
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
        'Data laporan digunakan untuk pencocokan, verifikasi kepemilikan, dan keamanan serah terima.',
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
              'Autentikasi, laporan, chat, dan serah terima tersimpan melalui layanan Temu UNAIR. Analisis foto memerlukan layanan AI yang tersedia.',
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

class _NotificationSettings extends StatefulWidget {
  const _NotificationSettings({required this.state});

  final AppState state;

  @override
  State<_NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<_NotificationSettings> {
  late Map<String, bool> _preferences = _readPreferences();

  Map<String, bool> _readPreferences() => {
    'match': widget.state.me?.notificationPrefs['match'] ?? false,
    'chat': widget.state.me?.notificationPrefs['chat'] ?? false,
    'handoverReminder':
        widget.state.me?.notificationPrefs['handoverReminder'] ?? false,
  };

  Future<void> _setPreference(String key, bool value) async {
    final previous = Map<String, bool>.from(_preferences);
    setState(() => _preferences[key] = value);
    try {
      await widget.state.patchSettings(_preferences);
      if (mounted) setState(() => _preferences = _readPreferences());
    } on ApiException catch (err) {
      if (mounted) setState(() => _preferences = previous);
      widget.state.showError(err.message);
    } catch (_) {
      if (mounted) setState(() => _preferences = previous);
      widget.state.showError('Pengaturan notifikasi gagal disimpan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    const options = [
      ('match', 'Notifikasi kecocokan', 'Saat ada laporan yang cocok.'),
      ('chat', 'Notifikasi pesan', 'Saat menerima pesan baru.'),
      (
        'handoverReminder',
        'Pengingat serah terima',
        'Sebelum jadwal serah terima.',
      ),
    ];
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
              for (final (index, option) in options.indexed)
                Container(
                  constraints: const BoxConstraints(minHeight: 65),
                  decoration: BoxDecoration(
                    border: index == options.length - 1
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
                              option.$2,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              option.$3,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _PreferenceSwitch(
                        value: _preferences[option.$1] ?? false,
                        onChanged: (value) => _setPreference(option.$1, value),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Perubahan disimpan ke pengaturan akunmu.',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    );
  }
}

class _PreferenceSwitch extends StatelessWidget {
  const _PreferenceSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 42,
        height: 23,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: value ? AppColors.blue : const Color(0xFFD3D9E3),
          borderRadius: BorderRadius.circular(99),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 150),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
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
