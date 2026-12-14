import 'package:material_ui/material_ui.dart';

import '../app/api.dart';
import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/theme.dart';
import '../app/widgets.dart';

Widget _scroll(List<Widget> children) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );

class ClaimsScreen extends StatefulWidget {
  const ClaimsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsScreenState extends State<ClaimsScreen> {
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await widget.state.loadClaims();
      _loadError = null;
    } on ApiException catch (err) {
      _loadError = err.message;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _approve(Claim claim) async {
    try {
      await widget.state.approveClaim(claim.id, note: 'Data cocok dengan laporan.');
      widget.state.showToast('Klaim disetujui dan percakapan dibuat.');
      await _load();
    } on ApiException catch (err) {
      widget.state.showError(err.message);
    }
  }

  Future<void> _reject(Claim claim) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.bg,
        title: const Text('Tolak klaim?'),
        scrollable: true,
        content: ReasonField(note, minimum: 5, maximum: 500),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: note,
            builder: (context, value, _) => TextButton(
              onPressed: value.text.trim().length < 5 ? null : () => Navigator.pop(context, true),
              child: const Text('Tolak'),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await widget.state.rejectClaim(claim.id, note.text.trim());
        widget.state.showToast('Klaim ditolak.');
        await _load();
      } on ApiException catch (err) {
        widget.state.showError(err.message);
      }
    }
    note.dispose();
  }

  Future<void> _cancel(Claim claim) async {
    try {
      await widget.state.cancelClaim(claim.id);
      widget.state.showToast('Klaim dibatalkan.');
      await _load();
    } on ApiException catch (err) {
      widget.state.showError(err.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final claims = widget.state.claims;
    return _scroll([
      AppHeader(title: 'Klaim saya', back: true, onBack: widget.state.back),
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 50),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_loadError != null) ...[
        InlineError(_loadError!),
        TButton(label: 'Coba lagi', onTap: _load),
      ] else if (claims.isEmpty)
        const EmptyState(
          icon: 'shield',
          title: 'Belum ada klaim',
          text: 'Klaim muncul saat kamu mengajukan verifikasi kepemilikan atau menerima klaim.',
        )
      else
        for (final claim in claims)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          claim.foundReport?.name ?? claim.id,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      TBadge(
                        claim.statusLabel,
                        tone: claim.status == 'disetujui'
                            ? 'green'
                            : claim.status == 'ditolak'
                                ? 'red'
                                : 'yellow',
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${claim.id} • ${claim.foundReport?.id ?? '-'}',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  if (claim.matchScore != null) ...[
                    const SizedBox(height: 6),
                    TBadge('${claim.matchScore}% cocok', tone: 'blue'),
                  ],
                  if (claim.proofText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      claim.proofText!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF536077)),
                    ),
                  ],
                  if (claim.canReview) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TButton(
                            label: 'Setujui',
                            onTap: () => _approve(claim),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TButton(
                            kind: 'danger',
                            label: 'Tolak',
                            onTap: () => _reject(claim),
                          ),
                        ),
                      ],
                    ),
                  ] else if (claim.canCancel) ...[
                    const SizedBox(height: 10),
                    TButton(
                      kind: 'secondary',
                      label: 'Batalkan klaim',
                      onTap: () => _cancel(claim),
                    ),
                  ],
                ],
              ),
            ),
          ),
    ]);
  }
}

class HandoversScreen extends StatefulWidget {
  const HandoversScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HandoversScreen> createState() => _HandoversScreenState();
}

class _HandoversScreenState extends State<HandoversScreen> {
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await widget.state.loadHandovers();
      _loadError = null;
    } on ApiException catch (err) {
      _loadError = err.message;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final handovers = widget.state.handovers;
    return _scroll([
      AppHeader(title: 'Riwayat serah terima', back: true, onBack: widget.state.back),
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 50),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_loadError != null) ...[
        InlineError(_loadError!),
        TButton(label: 'Coba lagi', onTap: _load),
      ] else if (handovers.isEmpty)
        const EmptyState(
          icon: 'shield',
          title: 'Belum ada serah terima',
          text: 'Atur waktu dan lokasi serah terima dari percakapan.',
        )
      else
        for (final h in handovers)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tap(
              onTap: () => widget.state.openHandover(h.id),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    const TIcon('shield', size: 26, color: AppColors.blue),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            h.itemName.isEmpty ? h.id : h.itemName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${h.dateLabel} ${h.timeLabel} • ${h.location}',
                            style: const TextStyle(fontSize: 12, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    TBadge(h.statusLabel, tone: h.status == 'selesai' ? 'green' : 'yellow'),
                  ],
                ),
              ),
            ),
          ),
    ]);
  }
}

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final _email = TextEditingController(text: widget.state.me?.email ?? '');
  late final _phone = TextEditingController(text: widget.state.me?.phone ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _scroll([
      AppHeader(title: 'Ubah profil', back: true, onBack: widget.state.back),
      TField(
        label: 'Email',
        child: TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: tInputDecoration(hint: 'nama@unair.ac.id'),
        ),
      ),
      const SizedBox(height: 16),
      TField(
        label: 'Nomor telepon',
        child: TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: tInputDecoration(hint: '08xxxxxxxxxx'),
        ),
      ),
      const SizedBox(height: 20),
      TButton(
        label: _saving ? 'Menyimpan…' : 'Simpan perubahan',
        onTap: _saving
            ? null
            : () async {
                setState(() => _saving = true);
                try {
                  await widget.state.patchMe(
                    email: _email.text.trim(),
                    phone: _phone.text.trim(),
                  );
                  widget.state.showToast('Profil diperbarui.');
                  widget.state.back();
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
