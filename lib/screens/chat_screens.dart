import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/seed.dart';
import '../app/theme.dart';
import '../app/utils.dart';
import '../app/widgets.dart';

class ChatList extends StatelessWidget {
  const ChatList({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final locked = state.handoverCompleted;
    final conversations = conversationMeta.values.map((c) {
      if (c.id == 'dimas' && locked) {
        return c.copyWith(
          transactionStatus: 'Selesai',
          preview: 'Serah terima berhasil. Percakapan dikunci.',
          time: '13.08',
          unread: 0,
        );
      }
      return c;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(title: 'Chat', onNotify: () => state.go('notifications')),
          const Text(
            'Koordinasikan verifikasi dan serah terima.',
            style: TextStyle(fontSize: 15, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFE9EDF3),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1A1D3153),
                          blurRadius: 9,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Text(
                      'Semua',
                      style: TextStyle(
                        color: AppColors.blue,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Tap(
                    onTap: () => state.go('handovers'),
                    child: const SizedBox(
                      height: 40,
                      child: Center(
                        child: Text(
                          'Serah terima',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final c in conversations)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Tap(
                onTap: () => state.go('chat-room:${c.id}'),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: c.id == 'dimas' && locked
                        ? const Color(0xFFEDF8F3)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: c.id == 'dimas' && locked
                          ? const Color(0xFFBFE1D4)
                          : AppColors.line,
                    ),
                  ),
                  child: Row(
                    children: [
                      TAvatar(
                        c.initials,
                        size: 52,
                        online: c.transactionStatus == 'Aktif',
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
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  c.time,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              c.affiliation,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TBadge(
                                c.transactionStatus,
                                tone: c.transactionStatus == 'Selesai'
                                    ? 'green'
                                    : c.transactionStatus == 'Menunggu Jadwal'
                                    ? 'yellow'
                                    : 'blue',
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              c.preview,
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
                      const SizedBox(width: 8),
                      if (c.id == 'dimas' && locked)
                        const TIcon('lock', size: 20, color: AppColors.green)
                      else if (c.unread > 0)
                        Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          height: 20,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(
                            color: AppColors.blue,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${c.unread}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        const TIcon('next', size: 18, color: Color(0xFF8B95A7)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ChatRoom extends StatefulWidget {
  const ChatRoom({
    super.key,
    required this.state,
    required this.conversationId,
  });

  final AppState state;
  final String conversationId;

  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  final _controller = TextEditingController();
  bool _attach = false;

  bool get _locked =>
      widget.conversationId == 'dimas' && widget.state.handoverCompleted;

  Conversation get _conversation {
    final base =
        conversationMeta[widget.conversationId] ?? conversationMeta['dimas']!;
    if (_locked) {
      return base.copyWith(transactionStatus: 'Selesai');
    }
    return base;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    if (_locked) return;
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.state.addMessage(widget.conversationId, text);
    _controller.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final conversation = _conversation;
    final messages = [
      ...(widget.state.messages[widget.conversationId] ?? <Message>[]),
    ]..sort((a, b) => a.id.compareTo(b.id));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              Row(
                children: [
                  IconButtonBox(icon: 'back', onTap: widget.state.back),
                  const SizedBox(width: 9),
                  TAvatar(conversation.initials, size: 42, online: !_locked),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          conversation.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          conversation.affiliation,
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
                  IconButtonBox(
                    icon: 'file',
                    onTap: () => widget.state.go('item:${conversation.itemId}'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Tap(
                onTap: () => widget.state.go('item:${conversation.itemId}'),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          conversation.itemImage,
                          width: 54,
                          height: 54,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Konteks transaksi • ${conversation.reportStatus}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              conversation.itemName,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TBadge(
                        _locked ? 'Selesai' : conversation.transactionStatus,
                        tone: _locked ? 'green' : 'blue',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 17, 20, 12),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7EBF1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'Hari ini',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              for (final message in messages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Align(
                    alignment: message.mine
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.68,
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 11, 12, 8),
                      decoration: BoxDecoration(
                        color: message.mine ? AppColors.blue : Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(15),
                          topRight: const Radius.circular(15),
                          bottomLeft: Radius.circular(message.mine ? 15 : 4),
                          bottomRight: Radius.circular(message.mine ? 4 : 15),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message.text,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.55,
                              color: message.mine
                                  ? Colors.white
                                  : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${message.time}${message.mine ? ' • ✓✓' : ''}',
                              style: TextStyle(
                                fontSize: 11,
                                color: message.mine
                                    ? Colors.white70
                                    : AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (_locked) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8EDF3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      TIcon('lock', size: 18, color: AppColors.muted),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Serah terima berhasil. Pesan baru dinonaktifkan untuk transaksi yang telah selesai.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color: Color(0xFF667189),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE5F6EF), Color(0xFFEEF9FF)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFBEE2D4)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const TIcon('shield', size: 22, color: AppColors.green),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Percakapan Selesai',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Serah terima berhasil diverifikasi pada 12 Oktober 2025, 13.08 WIB. Percakapan ini dikunci.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Tap(
                              onTap: () => widget.state.go('handovers'),
                              child: const Text(
                                'Lihat detail serah terima',
                                style: TextStyle(
                                  color: AppColors.blue,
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
              ] else
                Tap(
                  onTap: () => widget.state.go('appointment'),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4C5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        TIcon('calendar', size: 22, color: Color(0xFF796000)),
                        SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ajukan serah terima',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF796000),
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Atur waktu dan lokasi yang aman',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF796000),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TIcon('next', size: 18, color: Color(0xFF796000)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!_locked && _attach)
          Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    conversation.itemImage,
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'foto-barang.jpg',
                    style: TextStyle(fontSize: 12, color: AppColors.ink),
                  ),
                ),
                Tap(
                  onTap: () => setState(() => _attach = false),
                  child: const TIcon('close', size: 18, color: AppColors.muted),
                ),
              ],
            ),
          ),
        if (_locked)
          Container(
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFFE9EDF2),
              border: Border(top: BorderSide(color: Color(0xFFDCE1E8))),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TIcon('lock', size: 18, color: Color(0xFF758094)),
                SizedBox(width: 8),
                Text(
                  'Chat dikunci setelah serah terima berhasil',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF758094),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                Tap(
                  onTap: () => setState(() => _attach = true),
                  child: const TIcon('image', size: 22, color: AppColors.muted),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 43,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFDCE2EA)),
                    ),
                    alignment: Alignment.centerLeft,
                    child: TextField(
                      controller: _controller,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Tulis pesan...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8992A3),
                        ),
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tap(
                  onTap: _send,
                  child: Container(
                    width: 43,
                    height: 43,
                    decoration: const BoxDecoration(
                      color: AppColors.blue,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const TIcon('send', size: 20, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class AppointmentFlow extends StatefulWidget {
  const AppointmentFlow({super.key, required this.state});

  final AppState state;

  @override
  State<AppointmentFlow> createState() => _AppointmentFlowState();
}

class _AppointmentFlowState extends State<AppointmentFlow> {
  String _date = '';
  String _time = '';
  String _location = '';
  final _note = TextEditingController();
  bool _error = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    if (_date.isEmpty || _time.isEmpty || _location.isEmpty) {
      setState(() => _error = true);
      return;
    }
    widget.state.go('appointment-confirm');
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            title: 'Ajukan serah terima',
            back: true,
            onBack: widget.state.back,
          ),
          Column(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  color: Color(0xFFEAF2FF),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Color(0xFFF2F6FC), spreadRadius: 10),
                  ],
                ),
                alignment: Alignment.center,
                child: const TIcon('calendar', size: 32, color: AppColors.blue),
              ),
              const SizedBox(height: 16),
              const Text(
                'Atur pertemuan',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Pilih tempat publik di lingkungan kampus untuk keamanan kedua pihak.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: TField(
                  label: 'Tanggal',
                  child: _picker(
                    _date.isEmpty ? 'Pilih tanggal' : _date,
                    () async {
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
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TField(
                  label: 'Waktu',
                  child: _picker(_time.isEmpty ? 'Pilih waktu' : _time, () async {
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
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TField(
            label: 'Lokasi',
            child: _dropdown(
              _location,
              [
                'Pos Satpam Kampus B',
                'Lobby Perpustakaan',
                'Kantor Lost & Found',
              ],
              'Pilih lokasi',
              (v) => setState(() => _location = v),
            ),
          ),
          const SizedBox(height: 16),
          TField(
            label: 'Catatan (opsional)',
            child: TextField(
              controller: _note,
              maxLines: 3,
              decoration: tInputDecoration(
                hint: 'Contoh: Saya memakai jaket biru.',
              ),
            ),
          ),
          if (_error) ...[
            const SizedBox(height: 14),
            const InlineError('Pilih tanggal, waktu, dan lokasi pertemuan.'),
          ],
          const InfoNote(
            text: 'Penyelesaian hanya dapat dilakukan setelah QR diverifikasi.',
            icon: 'shield',
          ),
          const SizedBox(height: 24),
          TButton(
            onTap: _submit,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Kirim usulan',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: 9),
                TIcon('next', size: 18, color: Colors.white),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _picker(String text, VoidCallback onTap) {
    return Tap(
      onTap: onTap,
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
          text,
          style: TextStyle(
            fontSize: 14,
            color: text.startsWith('Pilih')
                ? const Color(0xFF8992A3)
                : AppColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _dropdown(
    String value,
    List<String> options,
    String hint,
    ValueChanged<String> onChanged,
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
          value: options.contains(value) ? value : null,
          isExpanded: true,
          hint: Text(
            hint,
            style: const TextStyle(fontSize: 14, color: Color(0xFF8992A3)),
          ),
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (v) => onChanged(v ?? ''),
        ),
      ),
    );
  }
}

class AppointmentConfirm extends StatelessWidget {
  const AppointmentConfirm({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(title: 'Konfirmasi jadwal', back: true, onBack: state.back),
          Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF2FF),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: Color(0xFFF2F6FC), spreadRadius: 10),
              ],
            ),
            alignment: Alignment.center,
            child: const TIcon('calendar', size: 44, color: AppColors.blue),
          ),
          const SizedBox(height: 16),
          const Center(child: TBadge('MENUNGGU KONFIRMASI', tone: 'yellow')),
          const SizedBox(height: 12),
          const Text(
            'Usulan jadwal terkirim',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 27,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Dimas akan menerima notifikasi dan dapat menyetujui atau mengajukan jadwal baru.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          _summary(const [
            ['Tanggal', '12 Oktober 2025'],
            ['Waktu', '13.00 WIB'],
            ['Lokasi', 'Pos Satpam Kampus B'],
            ['Barang', 'AirPods Pro Gen 2'],
          ]),
          TButton(
            onTap: () => state.go('qr-code'),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Simulasikan persetujuan',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: 9),
                TIcon('next', size: 18, color: Colors.white),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TButton(
            kind: 'ghost',
            label: 'Kembali ke percakapan',
            onTap: () => state.go('chat-room'),
          ),
        ],
      ),
    );
  }
}

class QRPage extends StatelessWidget {
  const QRPage({super.key, required this.state});

  final AppState state;

  static const Set<int> _on = {
    0,
    1,
    2,
    7,
    8,
    9,
    14,
    15,
    16,
    4,
    5,
    6,
    11,
    12,
    13,
    18,
    19,
    20,
    24,
    25,
    30,
    32,
    34,
    36,
    38,
    40,
    42,
    43,
    44,
    46,
    48,
  };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(title: 'QR serah terima', back: true, onBack: state.back),
          const Center(child: TBadge('JADWAL DISETUJUI', tone: 'green')),
          const SizedBox(height: 12),
          const Text(
            'Tunjukkan kode ini',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pihak penerima memindai QR untuk memverifikasi serah terima.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
          ),
          const SizedBox(height: 22),
          Center(
            child: Container(
              width: 205,
              height: 205,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x241C345B),
                    blurRadius: 30,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  for (var row = 0; row < 7; row++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var col = 0; col < 7; col++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: _on.contains(row * 7 + col)
                                        ? AppColors.navy
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Center(child: TBadge('TRX-UNAIR-90241', tone: 'blue')),
          const SizedBox(height: 20),
          _summary(const [
            ['Barang', 'AirPods Pro Gen 2'],
            ['Berlaku hingga', '12 Okt, 13.30 WIB'],
          ]),
          TButton(
            onTap: () => state.go('qr-scanner'),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TIcon('camera', size: 18, color: Colors.white),
                SizedBox(width: 8),
                Text(
                  'Buka pemindai QR',
                  style: TextStyle(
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
}

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() => _scanning = true);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    widget.state.completeHandover();
    widget.state.go('handover-complete');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0D1729),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Tap(
                onTap: widget.state.back,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TIcon('back', size: 20, color: Colors.white),
                    SizedBox(width: 6),
                    Text(
                      'Kembali',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 45),
            const Text(
              'Pindai QR serah terima',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Arahkan kamera ke kode QR pihak lain.',
              style: TextStyle(color: Color(0xFFBBC7D9), fontSize: 13),
            ),
            const SizedBox(height: 35),
            SizedBox(
              width: 270,
              height: 270,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0x35FFFFFF)),
                      color: const Color(0x08FFFFFF),
                    ),
                  ),
                  ..._corners(),
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      return Positioned(
                        left: 10,
                        right: 10,
                        top: 10 + _controller.value * 240,
                        child: Container(
                          height: 2,
                          decoration: const BoxDecoration(
                            color: AppColors.yellow,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.yellow,
                                blurRadius: 12,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _scanning
                  ? 'Memverifikasi kode transaksi...'
                  : 'Pastikan kode berada di dalam bingkai.',
              style: const TextStyle(color: Color(0xFFBBC7D9), fontSize: 13),
            ),
            const SizedBox(height: 24),
            TButton(
              onTap: _scanning ? null : _scan,
              disabled: _scanning,
              child: _scanning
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
                          'Memindai...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    )
                  : const Text(
                      'Simulasikan pemindaian',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            const SizedBox(height: 15),
            Tap(
              onTap: () => widget.state.go('qr-error'),
              child: const Text(
                'Simulasikan QR tidak valid',
                style: TextStyle(color: Color(0xFFE5B9BD), fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _corners() {
    const length = 45.0;
    const thickness = 4.0;
    return [
      Positioned(
        left: -3,
        top: -3,
        child: Container(
          width: length,
          height: thickness,
          color: AppColors.yellow,
        ),
      ),
      Positioned(
        left: -3,
        top: -3,
        child: Container(
          width: thickness,
          height: length,
          color: AppColors.yellow,
        ),
      ),
      Positioned(
        right: -3,
        top: -3,
        child: Container(
          width: length,
          height: thickness,
          color: AppColors.yellow,
        ),
      ),
      Positioned(
        right: -3,
        top: -3,
        child: Container(
          width: thickness,
          height: length,
          color: AppColors.yellow,
        ),
      ),
      Positioned(
        left: -3,
        bottom: -3,
        child: Container(
          width: length,
          height: thickness,
          color: AppColors.yellow,
        ),
      ),
      Positioned(
        left: -3,
        bottom: -3,
        child: Container(
          width: thickness,
          height: length,
          color: AppColors.yellow,
        ),
      ),
      Positioned(
        right: -3,
        bottom: -3,
        child: Container(
          width: length,
          height: thickness,
          color: AppColors.yellow,
        ),
      ),
      Positioned(
        right: -3,
        bottom: -3,
        child: Container(
          width: thickness,
          height: length,
          color: AppColors.yellow,
        ),
      ),
    ];
  }
}

class HandoverComplete extends StatefulWidget {
  const HandoverComplete({super.key, required this.state});

  final AppState state;

  @override
  State<HandoverComplete> createState() => _HandoverCompleteState();
}

class _HandoverCompleteState extends State<HandoverComplete> {
  int _rating = 0;

  @override
  Widget build(BuildContext context) {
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
            child: const TIcon('check', size: 48, color: Color(0xFF237B58)),
          ),
          const SizedBox(height: 16),
          const Center(child: Text('VERIFIKASI BERHASIL', style: kOverline)),
          const SizedBox(height: 12),
          const Text(
            'Barang berhasil dikembalikan!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 27,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Serah terima telah dicatat pada 12 Oktober 2025, 13.08 WIB.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          _summary(const [
            ['Referensi', 'TRX-UNAIR-90241'],
            ['Barang', 'AirPods Pro Gen 2'],
            ['Lokasi', 'Pos Satpam Kampus B'],
          ]),
          SectionTitle(
            title: _rating > 0
                ? 'Terima kasih! Rating $_rating/5'
                : 'Bagaimana pengalamanmu?',
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                Tap(
                  onTap: () => setState(() => _rating = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '★',
                      style: TextStyle(
                        fontSize: 30,
                        color: i <= _rating
                            ? const Color(0xFFF0B900)
                            : const Color(0xFFCCD2DC),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          TButton(
            label: 'Kembali ke beranda',
            onTap: () => widget.state.go('home'),
          ),
          const SizedBox(height: 8),
          TButton(
            kind: 'ghost',
            label: 'Lihat riwayat serah terima',
            onTap: () => widget.state.go('handovers'),
          ),
        ],
      ),
    );
  }
}

Widget _summary(List<List<String>> rows) {
  return Container(
    margin: const EdgeInsets.only(bottom: 20),
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.line),
    ),
    child: Column(
      children: [for (final row in rows) RowItem(a: row[0], b: row[1])],
    ),
  );
}
