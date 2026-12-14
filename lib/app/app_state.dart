import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

class AppState extends ChangeNotifier {
  AppState({ApiClient? api}) : api = api ?? ApiClient() {
    this.api.onUnauthorized = _onUnauthorized;
  }

  final ApiClient api;

  Role? session;
  String publicRoute = 'splash';
  List<String> stack = ['home'];

  UserProfile? me;
  AppMeta meta = const AppMeta();
  Map<String, dynamic> summary = const {};

  /// Daftar utama sesuai peran: feed publik (user) atau seluruh laporan (admin).
  List<Report> reports = [];
  List<Report> recommendations = [];
  List<Report> myReports = [];
  List<Report> savedReports = [];
  final Map<String, Report> _reportCache = {};

  List<InventoryItem> inventory = [];
  List<Conversation> conversations = [];
  final Map<String, List<Message>> messages = {};
  final Map<String, int> _lastFetchedMessageIds = {};
  List<AppNotification> notifications = [];

  List<Claim> claims = [];
  List<Claim> claimsToReview = [];
  List<Handover> handovers = [];
  Handover? activeHandover;
  String? activeConversationId;

  Map<String, dynamic> dashboard = const {};
  Map<String, dynamic> analytics = const {};
  Map<String, dynamic> statistics = const {};
  Map<String, dynamic> matchConfig = const {};
  List<Map<String, dynamic>> adminUsers = [];
  Map<String, dynamic> adminUserDetail = const {};
  List<Map<String, dynamic>> activityLogs = [];
  List<Map<String, dynamic>> contentFlags = [];
  List<Map<String, dynamic>> inventoryHistory = [];

  final Set<String> saved = <String>{};
  List<String> recentSearches = [];

  String adminReportQuery = '';
  bool loading = false;
  String? loadError;
  bool handoverCompleted = false;

  String? toastText;
  bool toastIsError = false;
  Timer? _toastTimer;

  SharedPreferences? _prefs;
  static const _tokenKey = 'temu_token';
  static const _recentKey = 'temu_recent_searches';

  String get route => stack.last;

  bool get isAdmin => me?.isAdmin ?? session == Role.admin;

  void refresh() => notifyListeners();

  Future<SharedPreferences> get _storage async =>
      _prefs ??= await SharedPreferences.getInstance();

  // ---------------------------------------------------------------------------
  // Bootstrap & auth
  // ---------------------------------------------------------------------------

  Future<void> beginFromSplash() async {
    if (session != null) return;
    final prefs = await _storage;
    recentSearches = prefs.getStringList(_recentKey) ?? [];
    final token = prefs.getString(_tokenKey);
    if (token == null || token.isEmpty) {
      publicRoute = 'login';
      notifyListeners();
      return;
    }
    api.token = token;
    try {
      me = UserProfile.fromJson(
        await api.get('/auth/me') as Map<String, dynamic>,
      );
      session = me!.isAdmin ? Role.admin : Role.user;
      stack = [me!.isAdmin ? 'admin-dashboard' : 'home'];
      publicRoute = 'login';
      notifyListeners();
      await loadInitial();
    } catch (_) {
      api.token = null;
      await prefs.remove(_tokenKey);
      publicRoute = 'login';
      notifyListeners();
    }
  }

  Future<void> login(
    String nimNip,
    String password,
    Role role, {
    bool remember = true,
  }) async {
    final data = await api.post(
      '/auth/login',
      body: {
        'nimNip': nimNip,
        'password': password,
        'remember': remember,
        'portal': role == Role.admin ? 'admin' : 'user',
      },
    ) as Map<String, dynamic>;
    api.token = data['token']?.toString();
    me = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    session = me!.isAdmin ? Role.admin : Role.user;
    stack = [me!.isAdmin ? 'admin-dashboard' : 'home'];
    final prefs = await _storage;
    if (remember && api.token != null) {
      await prefs.setString(_tokenKey, api.token!);
    } else {
      await prefs.remove(_tokenKey);
    }
    notifyListeners();
    await loadInitial();
    if (me != null && loadError == null && toastText == null) {
      showToast('Login berhasil. Selamat datang, ${me!.firstName}!');
    }
  }

  Future<void> logout() async {
    try {
      await api.post('/auth/logout');
    } catch (_) {}
    final prefs = await _storage;
    await prefs.remove(_tokenKey);
    api.token = null;
    session = null;
    me = null;
    publicRoute = 'login';
    stack = ['home'];
    _clearSessionData();
    notifyListeners();
  }

  void expireSession() {
    api.token = null;
    session = null;
    me = null;
    publicRoute = 'login';
    stack = ['home'];
    _clearSessionData();
    unawaited(
      _storage.then<void>((prefs) async {
        await prefs.remove(_tokenKey);
      }),
    );
    notifyListeners();
  }

  void _clearSessionData() {
    reports = [];
    recommendations = [];
    myReports = [];
    savedReports = [];
    inventory = [];
    conversations = [];
    messages.clear();
    _lastFetchedMessageIds.clear();
    notifications = [];
    claims = [];
    claimsToReview = [];
    handovers = [];
    activeHandover = null;
    activeConversationId = null;
    dashboard = const {};
    analytics = const {};
    statistics = const {};
    matchConfig = const {};
    adminUsers = [];
    adminUserDetail = const {};
    activityLogs = [];
    contentFlags = [];
    inventoryHistory = [];
    summary = const {};
    saved.clear();
    _reportCache.clear();
  }

  void _onUnauthorized() {
    if (session != null) {
      expireSession();
      showError('Sesi berakhir. Silakan masuk kembali.');
    }
  }

  Future<void> loadInitial() async {
    if (me == null) return;
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      meta = AppMeta.fromJson(await api.get('/meta') as Map<String, dynamic>);
      summary =
          (await api.get('/me/summary') as Map?)?.cast<String, dynamic>() ??
          const {};
      final notifs = await api.get('/notifications');
      notifications = _list(notifs, AppNotification.fromJson);
      if (isAdmin) {
        await Future.wait([_loadAdminCore(), _loadConversations()]);
      } else {
        await Future.wait([_loadUserCore(), _loadConversations()]);
      }
    } on ApiException catch (err) {
      loadError = err.message;
      showError(err.message);
    } catch (err) {
      loadError = 'Gagal memuat data. Coba muat ulang.';
      showError(loadError!);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _loadUserCore() async {
    final results = await Future.wait([
      api.get('/reports', query: {'limit': 50, 'sort': 'recent'}),
      api.get('/reports/recommendations', query: {'limit': 10}),
      api.get('/me/reports', query: {'type': 'all'}),
      api.get('/me/saved'),
    ]);
    reports = _reports(results[0]);
    recommendations = _reports(results[1]);
    myReports = _reports(results[2]);
    savedReports = _reports(results[3]);
    saved
      ..clear()
      ..addAll(myReports.where((r) => r.isSaved).map((r) => r.id))
      ..addAll(savedReports.map((r) => r.id));
    for (final r in [
      ...reports,
      ...recommendations,
      ...myReports,
      ...savedReports,
    ]) {
      _reportCache[r.id] = r;
    }
    handoverCompleted = conversations.any((c) => c.locked);
  }

  Future<void> _loadAdminCore() async {
    final results = await Future.wait([
      api.get('/admin/dashboard'),
      api.get('/admin/reports', query: {'limit': 100}),
      api.get('/admin/inventory', query: {'limit': 100}),
    ]);
    dashboard = (results[0] as Map?)?.cast<String, dynamic>() ?? const {};
    reports = _reports(results[1]);
    inventory = _list(results[2], InventoryItem.fromJson);
    for (final r in reports) {
      _reportCache[r.id] = r;
    }
  }

  Future<void> _loadConversations() async {
    try {
      final data = await api.get('/conversations');
      conversations = _list(data, Conversation.fromJson);
      handoverCompleted = conversations.any((c) => c.locked);
    } on ApiException catch (err) {
      if (!err.isUnauthorized) showError('Percakapan gagal dimuat. ${err.message}');
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) {
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(parse).toList();
    }
    if (data is Map && data['items'] is List) {
      return (data['items'] as List)
          .whereType<Map<String, dynamic>>()
          .map(parse)
          .toList();
    }
    return <T>[];
  }

  List<Report> _reports(dynamic data) {
    final list = data is Map && data['items'] is List ? data['items'] : data;
    if (list is! List) return [];
    return list.whereType<Map<String, dynamic>>().map(Report.fromJson).toList();
  }

  Report _cache(Report report) {
    _reportCache[report.id] = report;
    return report;
  }

  // ---------------------------------------------------------------------------
  // Navigasi & toast
  // ---------------------------------------------------------------------------

  void go(String r) {
    const roots = [
      'home',
      'my-reports',
      'report',
      'chat',
      'profile',
      'admin-dashboard',
      'admin-tools',
      'admin-analytics',
      'admin-profile',
    ];
    final nestedChat = r == 'chat' && (isAdmin || route == 'profile');
    if (roots.contains(r) && !nestedChat) {
      stack = [r];
    } else {
      stack = [...stack, r];
    }
    notifyListeners();
    if (r == 'chat') unawaited(_loadConversations());
  }

  void back() {
    if (stack.length > 1) {
      stack = stack.sublist(0, stack.length - 1);
      notifyListeners();
    }
  }

  void showError(String text) => showToast(text, isError: true);

  Future<void> loadWithFeedback(Future<void> request) async {
    try {
      await request;
    } on ApiException catch (err) {
      if (!err.isUnauthorized) showError(err.message);
    }
  }

  void showToast(String text, {bool isError = false}) {
    toastText = text;
    toastIsError = isError;
    _toastTimer?.cancel();
    _toastTimer = Timer(Duration(milliseconds: isError ? 5500 : 2600), () {
      toastText = null;
      notifyListeners();
    });
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Profil
  // ---------------------------------------------------------------------------

  Future<void> patchMe({
    String? email,
    String? phone,
    String? avatarUrl,
  }) async {
    final data = await api.patch(
      '/me',
      body: {'email': ?email, 'phone': ?phone, 'avatarUrl': ?avatarUrl},
    );
    me = UserProfile.fromJson(data as Map<String, dynamic>);
    notifyListeners();
  }

  Future<void> patchSettings(Map<String, bool> prefs) async {
    final data = await api.patch(
      '/me/settings',
      body: {'notificationPrefs': prefs},
    );
    me = UserProfile.fromJson(data as Map<String, dynamic>);
    notifyListeners();
  }

  Future<UploadResult> uploadImage(
    Uint8List bytes,
    String filename,
    String purpose,
  ) async {
    final data = await api.upload(
      bytes: bytes,
      filename: filename,
      purpose: purpose,
    );
    return UploadResult.fromJson(data as Map<String, dynamic>);
  }

  // ---------------------------------------------------------------------------
  // Pencarian & laporan (user)
  // ---------------------------------------------------------------------------

  int get unreadCount => notifications.where((n) => n.unread).length;

  Future<List<Report>> searchReports(
    String q, {
    String? type,
    int? categoryId,
    String? colorCode,
    int? locationId,
    String? dateFrom,
    String? dateTo,
    String sort = 'relevance',
    int page = 1,
    int limit = 50,
  }) async {
    final data = await api.get(
      '/reports/search',
      query: {
        'q': q,
        'type': type,
        'categoryId': categoryId,
        'colorCode': colorCode,
        'locationId': locationId,
        'dateFrom': dateFrom,
        'dateTo': dateTo,
        'sort': sort,
        'page': page,
        'limit': limit,
      },
    );
    final list = _reports(data);
    for (final r in list) {
      _cache(r);
    }
    if (q.trim().length >= 2) {
      recentSearches = [
        q.trim(),
        ...recentSearches.where((x) => x != q.trim()),
      ].take(8).toList();
      final prefs = await _storage;
      await prefs.setStringList(_recentKey, recentSearches);
    }
    return list;
  }

  Future<void> clearRecentSearches() async {
    recentSearches = [];
    final prefs = await _storage;
    await prefs.remove(_recentKey);
    notifyListeners();
  }

  Future<Map<String, dynamic>?> autofillPhoto(int uploadId) async {
    final data = await api.post(
      '/ai/autofill',
      body: {'uploadId': uploadId},
    ) as Map<String, dynamic>;
    if (data['available'] != true) return null;
    return (data['suggestions'] as Map?)?.cast<String, dynamic>();
  }

  Future<List<Report>?> searchByPhoto(
    int uploadId, {
    String type = 'found',
  }) async {
    final data = await api.post(
      '/ai/search-by-photo',
      body: {'uploadId': uploadId, 'type': type, 'page': 1, 'limit': 50},
    ) as Map<String, dynamic>;
    if (data['available'] != true) return null;
    final results = data['results'];
    final list = _reports(results);
    for (final r in list) {
      _cache(r);
    }
    return list;
  }

  Future<void> loadMyReports({String type = 'all'}) async {
    final data = await api.get('/me/reports', query: {'type': type});
    myReports = _reports(data);
    saved
      ..removeWhere((id) => !myReports.any((r) => r.id == id && r.isSaved))
      ..addAll(myReports.where((r) => r.isSaved).map((r) => r.id));
    notifyListeners();
  }

  Future<void> loadSaved() async {
    final data = await api.get('/me/saved');
    savedReports = _reports(data);
    saved
      ..clear()
      ..addAll(savedReports.map((r) => r.id));
    notifyListeners();
  }

  Report? reportById(String kode) {
    if (_reportCache.containsKey(kode)) return _reportCache[kode];
    for (final list in [reports, recommendations, myReports, savedReports]) {
      for (final r in list) {
        if (r.id == kode) return r;
      }
    }
    return null;
  }

  Future<Report> loadReport(String kode, {bool force = false}) async {
    if (!force && _reportCache.containsKey(kode)) {
      // Detail tetap diambil untuk memastikan flag klaim terbaru.
    }
    final data = await api.get('/reports/$kode');
    final report = _cache(Report.fromJson(data as Map<String, dynamic>));
    return report;
  }

  Future<List<Report>> loadReportMatches(Report report) async {
    final otherSide = report.type == ReportType.lost ? 'found' : 'lost';
    final data = await api.get('/reports/${report.id}/matches', query: {
      'limit': 10,
    });
    final items = data is Map ? data['items'] : null;
    if (items is! List) return [];
    return [
      for (final match in items.whereType<Map<String, dynamic>>())
        if (match[otherSide] case final Map<String, dynamic> other)
          Report.fromJson({...other, 'score': match['score']}),
    ];
  }

  Future<Report> createReport({
    required ReportType type,
    required String name,
    required int categoryId,
    required String colorCode,
    String? colorOther,
    required int locationId,
    String? locationText,
    required String occurredDate,
    String? occurredTime,
    required String description,
    String? ciriKhusus,
    String? nomorSeri,
    String? additionalInfo,
    String? condition,
    int? imageUploadId,
  }) async {
    final data = await api.post(
      '/reports',
      body: {
        'type': reportTypeValue(type),
        'publish': true,
        'name': name,
        'categoryId': categoryId,
        'colorCode': colorCode,
        'colorOther': colorOther,
        'locationId': locationId,
        'locationText': locationText,
        'occurredDate': occurredDate,
        'occurredTime': occurredTime,
        'description': description,
        'ciriKhusus': ciriKhusus,
        'nomorSeri': nomorSeri,
        'additionalInfo': additionalInfo,
        'condition': condition,
        'imageUploadId': imageUploadId,
      },
    );
    final report = Report.fromJson(data as Map<String, dynamic>);
    _cache(report);
    try {
      await _loadUserCore();
    } on ApiException catch (err) {
      if (!err.isUnauthorized) {
        showError('Laporan tersimpan. Muat ulang daftar untuk melihatnya.');
      }
    }
    notifyListeners();
    return report;
  }

  Future<Report> updateReport(String kode, Map<String, dynamic> body) async {
    final data = await api.patch('/reports/$kode', body: body);
    final report = _cache(Report.fromJson(data as Map<String, dynamic>));
    await _loadUserCore();
    notifyListeners();
    return report;
  }

  Future<void> cancelReport(String kode) async {
    await api.post('/reports/$kode/cancel');
    await _loadUserCore();
    notifyListeners();
  }

  Future<void> flagReport(String kode, String reason) async {
    await api.post('/reports/$kode/flags', body: {'reason': reason});
    showToast('Laporan diterima dan akan ditinjau petugas.');
  }

  // Fetch independently: the list shown on "Laporan Saya" may be filtered.
  Future<List<Report>> contactOptions(ReportType type) async {
    final allowed = type == ReportType.lost
        ? const {'aktif', 'potensi_cocok', 'proses_verifikasi'}
        : const {'menunggu_klaim', 'tersimpan_lnf', 'potensi_cocok', 'proses_verifikasi'};
    final options = <Report>[];
    for (var page = 1; ; page++) {
      final result = await api.get('/me/reports', query: {
        'type': reportTypeValue(type), 'page': page, 'limit': 100,
      });
      final items = _reports(result);
      options.addAll(items.where((r) => r.type == type && allowed.contains(r.statusCode)));
      if (items.isEmpty || result is! Map || page * 100 >= (result['total'] ?? 0)) break;
    }
    return options;
  }

  Future<void> contactReporter(String kode, {String? relatedReportId}) async {
    final data = await api.post(
      '/reports/$kode/contact',
      body: {'relatedReportId': ?relatedReportId},
    );
    final conversation = Conversation.fromJson(data as Map<String, dynamic>);
    conversations = [
      conversation,
      ...conversations.where((entry) => entry.id != conversation.id),
    ];
    go('chat-room:${conversation.id}');
  }

  Future<void> toggleSave(String kode) async {
    final nowSaved = !saved.contains(kode);
    if (nowSaved) {
      saved.add(kode);
    } else {
      saved.remove(kode);
    }
    _replaceSavedFlag(kode, nowSaved);
    notifyListeners();
    try {
      if (nowSaved) {
        await api.put('/me/saved/$kode');
      } else {
        await api.delete('/me/saved/$kode');
      }
    } catch (err) {
      if (nowSaved) {
        saved.remove(kode);
      } else {
        saved.add(kode);
      }
      _replaceSavedFlag(kode, !nowSaved);
      notifyListeners();
      if (err is ApiException) showError(err.message);
    }
  }

  void _replaceSavedFlag(String kode, bool value) {
    reports = reports
        .map((r) => r.id == kode ? r.copyWith(isSaved: value) : r)
        .toList();
    recommendations = recommendations
        .map((r) => r.id == kode ? r.copyWith(isSaved: value) : r)
        .toList();
    myReports = myReports
        .map((r) => r.id == kode ? r.copyWith(isSaved: value) : r)
        .toList();
    savedReports = savedReports
        .map((r) => r.id == kode ? r.copyWith(isSaved: value) : r)
        .toList();
    final cached = _reportCache[kode];
    if (cached != null) _reportCache[kode] = cached.copyWith(isSaved: value);
  }

  // ---------------------------------------------------------------------------
  // ---------------------------------------------------------------------------

  Future<Claim> submitClaim(
    String kode, {
    required String proofText,
    required String ciriAnswer,
    String? lostReportId,
    List<int> proofUploadIds = const [],
  }) async {
    final data = await api.post(
      '/reports/$kode/claims',
      body: {
        'lostReportId': lostReportId,
        'proofText': proofText,
        'ciriAnswer': ciriAnswer,
        'proofUploadIds': proofUploadIds,
      },
    );
    return Claim.fromJson(data as Map<String, dynamic>);
  }

  Future<List<Claim>> loadClaims({String role = 'all', String? status}) async {
    final data = await api.get(
      isAdmin ? '/admin/claims' : '/me/claims',
      query: {if (!isAdmin) 'role': role, 'status': status},
    );
    claims = _list(data, Claim.fromJson);
    notifyListeners();
    return claims;
  }

  Future<Claim> loadClaim(String kode) async {
    final data = await api.get('/claims/$kode');
    return Claim.fromJson(data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> approveClaim(String kode, {String? note}) async {
    final data = await api.post('/claims/$kode/approve', body: {'note': note});
    await _loadConversations();
    await _loadUserCore();
    return (data as Map).cast<String, dynamic>();
  }

  Future<Claim> rejectClaim(String kode, String note) async {
    final data = await api.post('/claims/$kode/reject', body: {'note': note});
    return Claim.fromJson(data as Map<String, dynamic>);
  }

  Future<Claim> cancelClaim(String kode) async {
    final data = await api.post('/claims/$kode/cancel');
    return Claim.fromJson(data as Map<String, dynamic>);
  }

  // ---------------------------------------------------------------------------
  // Chat
  // ---------------------------------------------------------------------------

  Future<List<Message>> loadMessages(String conversationId) async {
    final after = _lastFetchedMessageIds[conversationId];
    final token = api.token;
    final data = await Future.wait([
      api.get(
        '/conversations/$conversationId/messages',
        query: {'limit': 100, 'after': ?after},
      ),
      api.get('/conversations/$conversationId'),
    ]);
    if (api.token != token) return [];
    final latest = _list(data[0], Message.fromJson);
    if (latest.isNotEmpty) {
      _lastFetchedMessageIds[conversationId] = latest.last.id;
    }
    final merged = {
      for (final message in messages[conversationId] ?? <Message>[])
        message.id: message,
      for (final message in latest) message.id: message,
    };
    messages[conversationId] = merged.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    if (data[1] case final Map<String, dynamic> json when json['id'] != null) {
      conversations = [
        Conversation.fromJson(json),
        ...conversations.where((entry) => entry.id != conversationId),
      ];
    }
    notifyListeners();
    return latest;
  }

  Future<Message> sendMessage(
    String conversationId,
    String text, {
    int? attachmentUploadId,
  }) async {
    final data = await api.post(
      '/conversations/$conversationId/messages',
      body: {'text': text, 'attachmentUploadId': attachmentUploadId},
    );
    final message = Message.fromJson(data as Map<String, dynamic>);
    final list = messages[conversationId] ?? <Message>[];
    if (!list.any((m) => m.id == message.id)) list.add(message);
    messages[conversationId] = list;
    notifyListeners();
    return message;
  }

  Future<void> markConversationRead(
    String conversationId,
    int lastMessageId,
  ) async {
    await api.post(
      '/conversations/$conversationId/read',
      body: {'lastMessageId': lastMessageId},
    );
    conversations = conversations
        .map((c) => c.id == conversationId ? c.copyWith(unread: 0) : c)
        .toList();
    await loadNotifications();
  }

  // ---------------------------------------------------------------------------
  // Serah terima & QR
  // ---------------------------------------------------------------------------

  Future<Handover> createHandover(
    String conversationId, {
    required String scheduledDate,
    required String scheduledTime,
    required int meetingLocationId,
    String? note,
  }) async {
    final data = await api.post(
      '/conversations/$conversationId/handovers',
      body: {
        'scheduledDate': scheduledDate,
        'scheduledTime': scheduledTime,
        'meetingLocationId': meetingLocationId,
        'note': note,
      },
    );
    return Handover.fromJson(data as Map<String, dynamic>);
  }

  Future<Handover> loadHandover(String kode) async {
    final data = await api.get('/handovers/$kode');
    return Handover.fromJson(data as Map<String, dynamic>);
  }

  Future<void> openHandover(String kode) async {
    try {
      final handover = await loadHandover(kode);
      activeHandover = handover;
      activeConversationId = handover.conversationId;
      go(handover.status == 'selesai' ? 'handover-complete' : 'appointment-confirm');
    } on ApiException catch (err) {
      showError(err.message);
    }
  }

  Future<Handover> acceptHandover(String kode) async {
    final data = await api.post('/handovers/$kode/accept');
    return Handover.fromJson(data as Map<String, dynamic>);
  }

  Future<Handover> rejectHandover(
    String kode, {
    String? reason,
    Map<String, dynamic>? proposeNew,
  }) async {
    final data = await api.post(
      '/handovers/$kode/reject',
      body: {'reason': ?reason, 'proposeNew': ?proposeNew},
    );
    return Handover.fromJson(data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> handoverQr(String kode) async {
    final data = await api.get('/handovers/$kode/qr');
    return (data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> scanHandover(
    String qrPayload, {
    String? handoverId,
  }) async {
    final data = await api.post(
      '/handovers/scan',
      body: {'qrPayload': qrPayload, 'handoverId': ?handoverId},
    );
    final map = (data as Map).cast<String, dynamic>();
    handoverCompleted = true;
    await _loadConversations();
    try {
      if (isAdmin) {
        await _loadAdminCore();
      } else {
        await _loadUserCore();
      }
    } on ApiException catch (err) {
      if (!err.isUnauthorized) {
        showError('Serah terima selesai. Muat ulang daftar untuk melihat perubahan.');
      }
    }
    return map;
  }

  Future<Handover> rateHandover(
    String kode,
    int rating, {
    String? comment,
  }) async {
    final data = await api.post(
      '/handovers/$kode/rating',
      body: {'rating': rating, 'comment': ?comment},
    );
    return Handover.fromJson(data as Map<String, dynamic>);
  }

  Future<List<Handover>> loadHandovers() async {
    final data = await api.get('/me/handovers');
    handovers = _list(data, Handover.fromJson);
    notifyListeners();
    return handovers;
  }

  // ---------------------------------------------------------------------------
  // Notifikasi
  // ---------------------------------------------------------------------------

  Future<void> loadNotifications() async {
    try {
      final data = await api.get('/notifications');
      notifications = _list(data, AppNotification.fromJson);
      notifyListeners();
    } on ApiException catch (err) {
      if (!err.isUnauthorized) showError('Notifikasi gagal dimuat. ${err.message}');
    }
  }

  Future<void> markRead(int id) async {
    try {
      await api.post('/notifications/$id/read');
    } on ApiException catch (err) {
      if (!err.isUnauthorized) showError('Gagal menandai notifikasi. ${err.message}');
      return;
    }
    notifications = notifications
        .map((n) => n.id == id ? n.copyWith(unread: false) : n)
        .toList();
    notifyListeners();
  }

  Future<void> markAllRead() async {
    final ids = notifications.map((n) => n.id).toSet();
    try {
      await api.post('/notifications/read-all');
    } on ApiException catch (err) {
      if (!err.isUnauthorized) showError('Gagal menandai semua notifikasi. ${err.message}');
      return;
    }
    notifications = notifications
        .map((n) => ids.contains(n.id) ? n.copyWith(unread: false) : n)
        .toList();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Admin
  // ---------------------------------------------------------------------------

  Future<void> loadAdminDashboard({String scope = 'mine'}) async {
    dashboard = (await api.get(
      '/admin/dashboard',
      query: {'scope': scope},
    ) as Map).cast<String, dynamic>();
    notifyListeners();
  }

  Future<void> loadAdminReports({
    String? q,
    String? type,
    String? status,
    String scope = 'all',
  }) async {
    final data = await api.get(
      '/admin/reports',
      query: {
        'limit': 100,
        'q': q,
        'type': type,
        'status': status,
        'scope': scope,
      },
    );
    reports = _reports(data);
    adminReportQuery = q ?? '';
    notifyListeners();
  }

  Future<Report> adminCreateReport(Map<String, dynamic> body) async {
    final data =
        await api.post('/admin/reports', body: body) as Map<String, dynamic>;
    final report = Report.fromJson(
      data['report'] is Map<String, dynamic>
          ? data['report'] as Map<String, dynamic>
          : data,
    );
    try {
      await _loadAdminCore();
      showToast('Laporan admin berhasil dibuat.');
    } on ApiException catch (err) {
      if (!err.isUnauthorized) {
        showError('Laporan tersimpan. Muat ulang daftar untuk melihatnya.');
      }
    }
    notifyListeners();
    return report;
  }

  Future<Report> adminUpdateReport(
    String kode,
    Map<String, dynamic> body,
  ) async {
    final data = await api.patch('/admin/reports/$kode', body: body);
    final report = Report.fromJson(data as Map<String, dynamic>);
    await Future.wait([loadAdminReports(), loadAdminDashboard()]);
    notifyListeners();
    return report;
  }

  Future<void> verifyReport(String kode) async {
    await api.post('/admin/reports/$kode/verify');
    await loadAdminReports();
    await loadAdminDashboard();
    notifyListeners();
  }

  Future<void> rejectReport(String kode, String reason) async {
    await api.post('/admin/reports/$kode/reject', body: {'reason': reason});
    await loadAdminReports();
    await loadAdminDashboard();
    notifyListeners();
  }

  Future<void> loadInventory({
    String? q,
    String? status,
    bool? incoming,
    bool? overdue,
    String scope = 'all',
  }) async {
    final data = await api.get(
      '/admin/inventory',
      query: {
        'q': q,
        'status': status,
        'incoming': incoming,
        'overdue': overdue,
        'scope': scope,
        'limit': 100,
      },
    );
    inventory = _list(data, InventoryItem.fromJson);
    notifyListeners();
  }

  Future<InventoryItem> loadInventoryItem(String kode) async {
    final data =
        await api.get('/admin/inventory/$kode') as Map<String, dynamic>;
    final report = data['report'] is Map<String, dynamic>
        ? Report.fromJson(data['report'] as Map<String, dynamic>)
        : null;
    if (report != null) _cache(report);
    return InventoryItem.fromJson(data);
  }

  Future<InventoryItem> updateInventory(
    String kode,
    Map<String, dynamic> body,
  ) async {
    final data = await api.patch('/admin/inventory/$kode', body: body);
    await Future.wait([loadInventory(), loadAdminDashboard(), loadAdminReports()]);
    notifyListeners();
    return InventoryItem.fromJson(data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> inventoryRetrieval(
    String kode,
    Map<String, dynamic> body,
  ) async {
    final data = await api.post('/admin/inventory/$kode/retrieval', body: body);
    await loadInventory();
    return (data as Map).cast<String, dynamic>();
  }

  Future<void> loadAdminUsers({String? q, String? status, String? role}) async {
    final data = await api.get(
      '/admin/users',
      query: {'q': q, 'status': status, 'role': role},
    );
    adminUsers = _list(data, (json) => json);
    notifyListeners();
  }

  Future<void> loadAdminUser(int id) async {
    adminUserDetail = (await api.get('/admin/users/$id') as Map)
        .cast<String, dynamic>();
    notifyListeners();
  }

  Future<void> setUserStatus(int id, String status, String reason) async {
    adminUserDetail = (await api.post(
      '/admin/users/$id/status',
      body: {'status': status, 'reason': reason},
    ) as Map).cast<String, dynamic>();
    await loadAdminUsers();
    notifyListeners();
  }

  Future<void> loadAnalytics({
    String period = '30d',
    String? from,
    String? to,
    int? locationId,
  }) async {
    final data = await api.get(
      '/admin/analytics',
      query: {
        'period': period,
        'from': from,
        'to': to,
        'locationId': locationId,
      },
    );
    analytics = (data as Map).cast<String, dynamic>();
    notifyListeners();
  }

  Future<void> loadStatistics() async {
    if (statistics.isNotEmpty) return;
    statistics = analytics;
    notifyListeners();
  }

  Future<void> loadMatchConfig() async {
    matchConfig = (await api.get('/admin/match-config') as Map)
        .cast<String, dynamic>();
    notifyListeners();
  }

  Future<void> saveMinimumMatchScore(int score) async {
    matchConfig =
        (await api.patch('/admin/match-config', body: {'minScore': score})
                as Map)
            .cast<String, dynamic>();
    await loadAdminDashboard();
    notifyListeners();
  }

  Future<void> loadActivityLogs({String? action, String adminId = 'me'}) async {
    final data = await api.get(
      '/admin/activity-logs',
      query: {'adminId': adminId, 'action': action, 'limit': 100},
    );
    activityLogs = _list(data, (json) => json);
    notifyListeners();
  }

  Future<void> loadFlags({String? status}) async {
    final data = await api.get(
      '/admin/flags',
      query: {'status': status, 'limit': 100},
    );
    contentFlags = _list(data, (json) => json);
    notifyListeners();
  }

  Future<void> updateFlag(int id, String status) async {
    await api.patch('/admin/flags/$id', body: {'status': status});
    await loadFlags();
    notifyListeners();
  }

  Future<void> loadCategories() async {
    final data = await api.get('/admin/categories');
    meta = AppMeta(
      categories: _list(data, Category.fromJson),
      colors: meta.colors,
      locations: meta.locations,
      meetingPoints: meta.meetingPoints,
      conditions: meta.conditions,
      suggestedKeywords: meta.suggestedKeywords,
      matchMinScore: meta.matchMinScore,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }
}
