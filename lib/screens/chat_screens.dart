import 'dart:async';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app/api.dart';
import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/models.dart';
import '../app/theme.dart';
import '../app/utils.dart';
import '../app/widgets.dart';

class ChatList extends StatelessWidget {
  const ChatList({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final conversations = state.conversations;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            title: 'Chat',
            back: state.stack.length > 1,
            onBack: state.back,
            onNotify: () => state.go('notifications'),
          ),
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
          if (conversations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Text(
                'Belum ada percakapan',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          for (final c in conversations)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Tap(
                onTap: () => state.go('chat-room:${c.id}'),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: c.locked ? const Color(0xFFEDF8F3) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: c.locked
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
                      if (c.locked)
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
  Timer? _poll;
  bool _refreshing = false;
  bool _refreshFailed = false;
  final _controller = TextEditingController();
  XFile? _attachment;
  Uint8List? _attachmentBytes;
  bool _sending = false;

  Conversation get _conversation {
    for (final c in widget.state.conversations) {
      if (c.id == widget.conversationId) return c;
    }
    return Conversation(
      id: widget.conversationId,
      name: 'Percakapan',
      initials: 'TU',
      affiliation: '',
      itemId: '',
      itemName: '',
      itemImage: '',
      reportStatus: '',
      transactionStatus: '',
      preview: '',
      time: '',
      unread: 0,
    );
  }

  bool get _locked => _conversation.locked;

  Widget _itemImage(
    String url, {
    required double width,
    required double height,
  }) {
    final fallback = Container(
      width: width,
      height: height,
      color: const Color(0xFFEAF2FF),
      alignment: Alignment.center,
      child: const TIcon('image', size: 22, color: AppColors.blue),
    );
    if (url.isEmpty) return fallback;
    Widget errorBuilder(
      BuildContext context,
      Object error,
      StackTrace? stackTrace,
    ) => fallback;
    return url.startsWith('http')
        ? Image.network(
            url,
            width: width,
            height: height,
            fit: BoxFit.cover,
            headers: widget.state.api.headersForUrl(url),
            errorBuilder: errorBuilder,
          )
        : Image.asset(
            url,
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: errorBuilder,
          );
  }

  Future<void> _pickAttachment() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _attachment = picked;
        _attachmentBytes = bytes;
      });
    } catch (_) {
      widget.state.showError('Foto tidak dapat dibuka. Coba pilih foto lain.');
    }
  }

  @override
  void initState() {
    super.initState();
    widget.state.activeConversationId = widget.conversationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshMessages());
    });
    _poll = Timer.periodic(const Duration(seconds: 8), (_) => _refreshMessages());
  }

  Future<void> _refreshMessages() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final list = await widget.state.loadMessages(widget.conversationId);
      if (list.isNotEmpty) {
        await widget.state.markConversationRead(
          widget.conversationId,
          list.last.id,
        );
      }
      if (mounted) setState(() => _refreshFailed = false);
    } on ApiException catch (err) {
      if (mounted && !_refreshFailed && !err.isUnauthorized) {
        _refreshFailed = true;
        widget.state.showError('Chat belum diperbarui. Aplikasi akan mencoba lagi otomatis.');
      }
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_locked || _sending) return;
    final text = _controller.text.trim();
    final attachment = _attachment;
    final bytes = _attachmentBytes;
    if (text.isEmpty && (attachment == null || bytes == null)) {
      widget.state.showError('Tulis pesan atau pilih foto sebelum mengirim.');
      return;
    }
    if (text.length > 2000) {
      widget.state.showError('Pesan maksimal 2000 karakter.');
      return;
    }
    setState(() => _sending = true);
    try {
      int? uploadId;
      if (attachment != null && bytes != null) {
        final upload = await widget.state.uploadImage(
          bytes,
          attachment.name.isEmpty ? 'lampiran.jpg' : attachment.name,
          'chat',
        );
        uploadId = upload.id;
      }
      await widget.state.sendMessage(
        widget.conversationId,
        text,
        attachmentUploadId: uploadId,
      );
      if (!mounted) return;
      _controller.clear();
      if (mounted) {
        setState(() {
          _attachment = null;
          _attachmentBytes = null;
        });
      }
    } on ApiException catch (err) {
      widget.state.showError(err.message);
    } catch (_) {
      widget.state.showError('Pesan gagal dikirim.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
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
                        child: _itemImage(
                          conversation.itemImage,
                          width: 54,
                          height: 54,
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
              if (messages.isNotEmpty && messages.first.createdAt != null)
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
                    child: Text(
                      formatIndonesianDate(messages.first.createdAt!.toLocal()),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              if (messages.isNotEmpty && messages.first.createdAt != null)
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
                          if (message.kind == 'image' &&
                              message.attachmentUrl != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Image.network(
                                message.attachmentUrl!,
                                width: 220,
                                height: 170,
                                fit: BoxFit.cover,
                                headers: widget.state.api.headersForUrl(
                                  message.attachmentUrl!,
                                ),
                                errorBuilder: (_, _, _) => const SizedBox(
                                  width: 220,
                                  height: 90,
                                  child: Center(
                                    child: TIcon(
                                      'image',
                                      size: 28,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (message.text.isNotEmpty) ...[
                            if (message.kind == 'image')
                              const SizedBox(height: 6),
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
                          ],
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
                              'Serah terima telah selesai diverifikasi. Percakapan ini dikunci.',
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
                   onTap: () {
                     final handover = conversation.activeHandoverId;
                     if (handover == null) {
                       widget.state.go('appointment');
                     } else {
                       widget.state.openHandover(handover);
                     }
                   },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4C5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                     child: Row(
                       children: [
                         const TIcon('calendar', size: 22, color: Color(0xFF796000)),
                         const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                 conversation.activeHandoverId == null
                                     ? 'Ajukan serah terima'
                                     : 'Lihat jadwal serah terima',
                                 style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF796000),
                                ),
                              ),
                               const SizedBox(height: 2),
                               const Text(
                                'Atur waktu dan lokasi yang aman',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF796000),
                                ),
                              ),
                            ],
                          ),
                        ),
                         const TIcon('next', size: 18, color: Color(0xFF796000)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!_locked && _attachmentBytes != null && _attachment != null)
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
                  child: Image.memory(
                    _attachmentBytes!,
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _attachment!.name.isEmpty
                        ? 'Lampiran foto'
                        : _attachment!.name,
                    style: TextStyle(fontSize: 12, color: AppColors.ink),
                  ),
                ),
                Tap(
                  onTap: () => setState(() {
                    _attachment = null;
                    _attachmentBytes = null;
                  }),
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
                  onTap: _sending ? null : _pickAttachment,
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
  int? _locationId;
  String? _dateIso;
  String? _timeValue;
  String? _error;
  bool _submitting = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_dateIso == null || _timeValue == null || _locationId == null) {
      setState(() => _error = 'Pilih tanggal, waktu, dan lokasi pertemuan.');
      return;
    }
    if (widget.state.activeConversationId == null) {
      setState(() => _error = 'Buka kembali percakapan untuk membuat jadwal.');
      return;
    }
    if (!DateTime.parse('${_dateIso}T$_timeValue:00+07:00').isAfter(DateTime.now())) {
      setState(() => _error = 'Pilih jadwal yang belum lewat (WIB).');
      return;
    }
    setState(() {
      _error = null;
      _submitting = true;
    });
    try {
      final handover = await widget.state.createHandover(
        widget.state.activeConversationId!,
        scheduledDate: _dateIso!,
        scheduledTime: _timeValue!,
        meetingLocationId: _locationId!,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      widget.state.activeHandover = handover;
      if (!mounted) return;
      widget.state.go('appointment-confirm');
    } on ApiException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Gagal mengajukan jadwal.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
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
                  isRequired: true,
                  error: _error != null && _dateIso == null,
                  child: _picker(_date.isEmpty ? 'Pilih tanggal' : _date, () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(DateTime.now().year - 1),
                      lastDate: DateTime(DateTime.now().year + 1),
                    );
                    if (picked != null) {
                      setState(() {
                        _date = formatIndonesianDate(picked);
                        _dateIso =
                            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                      });
                    }
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TField(
                  label: 'Waktu (WIB)',
                  isRequired: true,
                  error: _error != null && _timeValue == null,
                  child: _picker(_time.isEmpty ? 'Pilih waktu' : _time, () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.now(),
                    );
                    if (picked != null) {
                      setState(() {
                        _timeValue =
                            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                        _time =
                            '${picked.hour.toString().padLeft(2, '0')}.${picked.minute.toString().padLeft(2, '0')}';
                      });
                    }
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TField(
            label: 'Lokasi',
            isRequired: true,
            error: _error != null && _locationId == null,
            child: _dropdown(
              _location,
              [
                for (final p
                    in (widget.state.meta.meetingPoints.isNotEmpty
                        ? widget.state.meta.meetingPoints
                        : widget.state.meta.locations.where(
                            (l) => l.isMeetingPoint,
                          )))
                  p.name,
              ],
              'Pilih lokasi',
              (v) {
                setState(() {
                  _location = v;
                  final points = widget.state.meta.meetingPoints.isNotEmpty
                      ? widget.state.meta.meetingPoints
                      : widget.state.meta.locations
                            .where((l) => l.isMeetingPoint)
                            .toList();
                  _locationId = points
                      .where((p) => p.name == v)
                      .firstOrNull
                      ?.id;
                });
              },
            ),
          ),
          const SizedBox(height: 16),
          TField(
            label: 'Catatan (opsional)',
            child: TextField(
              maxLength: 500,
              controller: _note,
              maxLines: 3,
              decoration: tInputDecoration(
                hint: 'Contoh: Saya memakai jaket biru.',
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            InlineError(_error!),
          ],
          const InfoNote(
            text: 'Penyelesaian hanya dapat dilakukan setelah QR diverifikasi.',
            icon: 'shield',
          ),
          const SizedBox(height: 24),
          TButton(
            onTap: _submitting ? null : _submit,
            disabled: _submitting,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Row(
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

class AppointmentConfirm extends StatefulWidget {
  const AppointmentConfirm({super.key, required this.state});

  final AppState state;

  @override
  State<AppointmentConfirm> createState() => _AppointmentConfirmState();
}

class _AppointmentConfirmState extends State<AppointmentConfirm> {
  bool _busy = false;

  Future<void> _changeSchedule({required bool accept}) async {
    final state = widget.state;
    final handover = state.activeHandover;
    if (handover == null || _busy) return;
    setState(() => _busy = true);
    try {
      state.activeHandover = accept
          ? await state.acceptHandover(handover.id)
          : await state.rejectHandover(handover.id);
      state.showToast(accept ? 'Jadwal disetujui.' : 'Jadwal dibatalkan.');
    } on ApiException catch (err) {
      state.showError(err.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final handover = state.activeHandover;
    final status = handover?.status;
    final canAccept = handover?.canAccept == true;
    final canShowQr = handover?.canShowQr == true;
    final canScan = handover?.canScan == true;
    var recipientName = 'pihak terkait';
    for (final conversation in state.conversations) {
      if (conversation.id == state.activeConversationId) {
        recipientName = conversation.name;
        break;
      }
    }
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
          Center(
            child: TBadge(
              handover?.statusLabel.toUpperCase() ?? 'MENUNGGU KONFIRMASI',
              tone: status == 'terjadwal' ? 'green' : 'yellow',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            canAccept ? 'Usulan jadwal serah terima' : 'Jadwal serah terima',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 27,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            status == 'menunggu_konfirmasi'
                ? canAccept
                      ? '$recipientName mengusulkan waktu dan lokasi di bawah ini.'
                      : 'Menunggu $recipientName menyetujui jadwal.'
                : 'Periksa waktu dan lokasi serah terima.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          _summary([
            ['Tanggal', state.activeHandover?.dateLabel ?? '-'],
            ['Waktu', state.activeHandover?.timeLabel ?? '-'],
            ['Lokasi', state.activeHandover?.location ?? '-'],
            ['Barang', state.activeHandover?.itemName ?? '-'],
          ]),
          TButton(
            onTap: _busy
                ? null
                : () {
                    if (canAccept) {
                      _changeSchedule(accept: true);
                    } else if (canShowQr || canScan) {
                      state.go(canShowQr ? 'qr-code' : 'qr-scanner');
                    } else {
                      final conversation = handover?.conversationId;
                      state.go(conversation == null ? 'chat' : 'chat-room:$conversation');
                    }
                  },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  canAccept
                      ? 'Setujui jadwal'
                      : canShowQr
                      ? 'Tampilkan QR'
                      : canScan
                      ? 'Pindai QR'
                      : 'Kembali ke percakapan',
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
          if (status == 'menunggu_konfirmasi' || status == 'terjadwal')
            TButton(
              kind: 'ghost',
              label: canAccept ? 'Tolak jadwal' : 'Batalkan jadwal',
              onTap: _busy ? null : () => _changeSchedule(accept: false),
            ),
          const SizedBox(height: 8),
          TButton(
            kind: 'ghost',
            label: 'Muat status terbaru',
            onTap: () async {
              final id = state.activeHandover?.id;
              if (id == null) return;
              try {
                state.activeHandover = await state.loadHandover(id);
                state.showToast(
                  'Status diperbarui: ${state.activeHandover!.statusLabel}',
                );
              } on ApiException catch (err) {
                state.showError(err.message);
              }
            },
          ),
        ],
      ),
    );
  }
}

class QRPage extends StatefulWidget {
  const QRPage({super.key, required this.state});

  final AppState state;

  @override
  State<QRPage> createState() => _QRPageState();
}

class _QRPageState extends State<QRPage> {
  Map<String, dynamic>? _qr;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final id = widget.state.activeHandover?.id;
    if (id == null) {
      setState(() {
        _loading = false;
        _error = 'Tidak ada serah terima aktif. Buka dari percakapan.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final qr = await widget.state.handoverQr(id);
      if (!mounted) return;
      setState(() {
        _qr = qr;
        _loading = false;
      });
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = err.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final expires = _qr?['expiresAt']?.toString();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            title: 'QR serah terima',
            back: true,
            onBack: widget.state.back,
          ),
          const Center(child: TBadge('JADWAL DISETUJUI', tone: 'green')),
          const SizedBox(height: 12),
          const Text(
            'Tunjukkan QR ini',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Penemu atau petugas memindai QR ini untuk memverifikasi serah terima.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
          ),
          const SizedBox(height: 22),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            InlineError(_error!)
          else ...[
            Center(
              child: Container(
                width: 225,
                height: 225,
                padding: const EdgeInsets.all(12),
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
                child: QrImageView(
                  data: _qr?['qrPayload']?.toString() ?? '',
                  version: QrVersions.auto,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: TBadge(
                _qr?['handoverId']?.toString() ?? '-',
                tone: 'blue',
              ),
            ),
            const SizedBox(height: 20),
            _summary([
              [
                'Barang',
                (_qr?['item'] is Map
                        ? (_qr!['item'] as Map)['name']?.toString()
                        : null) ??
                    '-',
              ],
              [
                'Berlaku hingga',
                expires == null ? '-' : _formatExpiry(expires),
              ],
            ]),
            TButton(kind: 'secondary', label: 'Perbarui kode QR', onTap: _load),
            const SizedBox(height: 8),
            TButton(
              label: 'Kembali ke percakapan',
              onTap: () => widget.state.go('chat'),
            ),
          ],
        ],
      ),
    );
  }

  String _formatExpiry(String iso) {
    final date = DateTime.tryParse(iso)?.toLocal();
    if (date == null) return iso;
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}.${date.minute.toString().padLeft(2, '0')}';
  }

  Widget _summary(List<List<String>> rows) {
    return Container(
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
}

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _manual = TextEditingController();
  bool _processing = false;
  String? _error;
  String? _lastPayload;

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  Future<void> _handle(String payload) async {
    final value = payload.trim();
    if (value.isEmpty || _processing || value == _lastPayload) return;
    _lastPayload = value;
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final result = await widget.state.scanHandover(
        value,
        handoverId: widget.state.activeHandover?.id,
      );
      final handover = result['handover'];
      if (handover is Map<String, dynamic>) {
        widget.state.activeHandover = Handover.fromJson(handover);
      }
      if (!mounted) return;
      widget.state.go('handover-complete');
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = 'QR tidak dapat diverifikasi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0D1729),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const SizedBox(height: 30),
            const Text(
              'Pindai QR serah terima',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Arahkan kamera ke kode QR milik pemilik barang.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFBBC7D9), fontSize: 13),
            ),
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 280,
                child: MobileScanner(
                  onDetect: (capture) {
                    if (capture.barcodes.isEmpty) return;
                    final raw = capture.barcodes.first.rawValue;
                    if (raw != null) _handle(raw);
                  },
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _processing
                  ? 'Memverifikasi kode transaksi…'
                  : 'Atau tempelkan kode QR secara manual.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFBBC7D9), fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _manual,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'temuunair:v1:TRX-...',
                hintStyle: const TextStyle(color: Color(0xFF7F8CA3)),
                filled: true,
                fillColor: const Color(0xFF162136),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TButton(
              onTap: _processing ? null : () {
                if (_manual.text.trim().isEmpty) {
                  setState(() => _error = 'Tempelkan kode QR atau pindai dengan kamera.');
                  return;
                }
                _lastPayload = null;
                _handle(_manual.text);
              },
              disabled: _processing,
              child: Text(
                _processing ? 'Memverifikasi…' : 'Verifikasi kode',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFE5B9BD), fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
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
  bool _sending = false;
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    final handover = widget.state.activeHandover;
    final completed = handover?.completedAt?.toLocal();
    final completedLabel = completed == null
        ? 'Serah terima telah dicatat.'
        : 'Serah terima dicatat pada ${completed.day.toString().padLeft(2, '0')}/${completed.month.toString().padLeft(2, '0')}/${completed.year} ${completed.hour.toString().padLeft(2, '0')}.${completed.minute.toString().padLeft(2, '0')}.';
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
          Text(
            completedLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.6,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 20),
          _summary([
            ['Referensi', handover?.id ?? '-'],
            ['Barang', handover?.itemName ?? '-'],
            ['Lokasi', handover?.location ?? '-'],
          ]),
          if (handover?.myRole == 'owner' && handover?.status == 'selesai' &&
              (handover?.rating == null || _sent)) ...[
          SectionTitle(
            title: _sent
                ? 'Terima kasih! Rating $_rating/5'
                : (_rating > 0
                      ? 'Rating $_rating/5'
                      : 'Bagaimana pengalamanmu?'),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                Tap(
                  onTap: _sent ? null : () => setState(() => _rating = i),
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
          if (_rating > 0 && !_sent) ...[
            const SizedBox(height: 12),
            TButton(
              label: _sending ? 'Mengirim…' : 'Kirim rating',
              onTap: _sending
                  ? null
                  : () async {
                      final id = handover?.id;
                      if (id == null) return;
                      setState(() => _sending = true);
                      try {
                        widget.state.activeHandover = await widget.state
                            .rateHandover(id, _rating);
                        widget.state.showToast(
                          'Rating terkirim. Terima kasih!',
                        );
                        if (mounted) setState(() => _sent = true);
                      } on ApiException catch (err) {
                        widget.state.showError(err.message);
                      } finally {
                        if (mounted) setState(() => _sending = false);
                      }
                    },
            ),
          ],
          ],
          const SizedBox(height: 20),
          TButton(
            label: 'Kembali ke beranda',
            onTap: () => widget.state.go(widget.state.isAdmin ? 'admin-dashboard' : 'home'),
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
