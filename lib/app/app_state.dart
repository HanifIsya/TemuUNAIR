import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'seed.dart';

class AppState extends ChangeNotifier {
  Role? session;
  String publicRoute = 'splash';
  List<String> stack = ['home'];

  List<Report> reports = List<Report>.from(seedReports);
  List<InventoryItem> inventory = List<InventoryItem>.from(seedInventory);
  String adminReportQuery = '';
  final Set<String> saved = <String>{};

  final Map<String, List<Message>> messages = {
    'dimas': List<Message>.from(seedDimasMessages),
    'rani': List<Message>.from(seedRaniMessages),
    'satria': List<Message>.from(seedSatriaMessages),
  };

  List<AppNotification> notifications = List<AppNotification>.from(
    seedNotifications,
  );
  bool handoverCompleted = false;

  String? toastText;
  Timer? _toastTimer;

  String get route => stack.last;

  void refresh() => notifyListeners();

  void beginFromSplash() {
    if (session == null && publicRoute == 'splash') {
      publicRoute = 'login';
      notifyListeners();
    }
  }

  void expireSession() {
    session = null;
    publicRoute = 'login';
    stack = ['home'];
    notifyListeners();
  }

  int get unreadCount => notifications.where((n) => n.unread).length;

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
    if (roots.contains(r)) {
      stack = [r];
    } else {
      stack = [...stack, r];
    }
    notifyListeners();
  }

  void back() {
    if (stack.length > 1) {
      stack = stack.sublist(0, stack.length - 1);
      notifyListeners();
    }
  }

  void login(Role role) {
    session = role;
    stack = [role == Role.admin ? 'admin-dashboard' : 'home'];
    showToast('Login berhasil. Selamat datang!');
  }

  void logout() {
    session = null;
    publicRoute = 'login';
    stack = ['home'];
    notifyListeners();
  }

  void submitReport(Report r) {
    reports = [r, ...reports];
    stack = ['report-success'];
    notifications = [
      AppNotification(
        id: DateTime.now().millisecondsSinceEpoch,
        type: 'match',
        title: 'Laporan berhasil dikirim',
        text: '${r.name} sedang diverifikasi.',
        unread: true,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  void createAdminReport(Report report, InventoryItem? item) {
    reports = [report, ...reports];
    if (item != null) {
      inventory = [item, ...inventory];
    }
    notifyListeners();
  }

  void updateReport(Report updated) {
    reports = reports.map((r) => r.id == updated.id ? updated : r).toList();
    notifyListeners();
  }

  void updateReportStatus(String id, String status) {
    reports = reports
        .map((r) => r.id == id ? r.copyWith(status: status) : r)
        .toList();
    notifyListeners();
  }

  void updateInventoryStatus(String id, String status) {
    InventoryItem? target;
    inventory = inventory.map((item) {
      if (item.id == id) {
        target = item.copyWith(status: status);
        return target!;
      }
      return item;
    }).toList();
    if (target != null) {
      final resolved = status == 'Sudah diserahkan' || status == 'Selesai';
      reports = reports
          .map(
            (r) => r.id == target!.reportId
                ? r.copyWith(status: resolved ? 'Resolved' : status)
                : r,
          )
          .toList();
    }
    notifyListeners();
  }

  bool toggleSave(String id) {
    final nowSaved = !saved.contains(id);
    if (nowSaved) {
      saved.add(id);
    } else {
      saved.remove(id);
    }
    showToast(nowSaved ? 'Barang disimpan.' : 'Dihapus dari simpanan.');
    return nowSaved;
  }

  void addMessage(String conversationId, String text) {
    final list = messages[conversationId] ?? <Message>[];
    list.add(
      Message(
        id: DateTime.now().millisecondsSinceEpoch,
        mine: true,
        text: text,
        time: 'Sekarang',
      ),
    );
    messages[conversationId] = list;
    notifyListeners();
  }

  void completeHandover() {
    handoverCompleted = true;
    reports = reports
        .map((r) => r.id == 'TMU-2481' ? r.copyWith(status: 'Resolved') : r)
        .toList();
    messages['dimas'] = [
      ...messages['dimas']!,
      const Message(
        id: 999999,
        mine: false,
        text: 'Serah terima telah berhasil diverifikasi. Percakapan ini sekarang dikunci.',
        time: '13.08',
      ),
    ];
    notifyListeners();
  }

  void markAllRead() {
    notifications = notifications
        .map((n) => n.copyWith(unread: false))
        .toList();
    notifyListeners();
  }

  void markRead(int id) {
    notifications = notifications
        .map((n) => n.id == id ? n.copyWith(unread: false) : n)
        .toList();
    notifyListeners();
  }

  void showToast(String text) {
    toastText = text;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2400), () {
      toastText = null;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }
}
