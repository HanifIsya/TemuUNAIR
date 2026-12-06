enum Role { user, admin }

enum ReportType { lost, found }

ReportType reportTypeFrom(String value) =>
    value == 'lost' ? ReportType.lost : ReportType.found;

String reportTypeValue(ReportType type) =>
    type == ReportType.lost ? 'lost' : 'found';

int? _int(dynamic value) => value is num ? value.toInt() : int.tryParse('$value');

String _str(dynamic value, [String fallback = '']) =>
    value == null ? fallback : value.toString();

bool _bool(dynamic value) => value == true;

DateTime? _date(dynamic value) =>
    value is String && value.isNotEmpty ? DateTime.tryParse(value) : null;

List<String> _strings(dynamic value) => value is List
    ? value.where((e) => e != null).map((e) => e.toString()).toList()
    : const [];

class ClaimSummary {
  const ClaimSummary({
    required this.id,
    required this.status,
    required this.statusLabel,
    this.conversationId,
  });

  final String id;
  final String status;
  final String statusLabel;
  final String? conversationId;

  factory ClaimSummary.fromJson(Map<String, dynamic> json) => ClaimSummary(
        id: _str(json['id']),
        status: _str(json['status']),
        statusLabel: _str(json['statusLabel']),
        conversationId: json['conversationId']?.toString(),
      );
}

class Report {
  final String id;
  final ReportType type;
  final String name;
  final String category;
  final String color;
  final String location;
  final String date;
  final String description;
  final String status;
  final String statusCode;
  final int? score;
  final int? searchScore;
  final String? image;
  final String owner;
  final String source;
  final String? inventoryId;
  final String? adminNotes;

  final int? categoryId;
  final String? colorCode;
  final int? locationId;
  final String? occurredDate;
  final String? occurredTime;
  final DateTime? createdAt;
  final bool isMine;
  final bool isSaved;

  final String? locationText;
  final String? additionalInfo;
  final String? condition;
  final String? conditionLabel;
  final String? reporterName;
  final String? reporterInitials;
  final String? reporterAffiliation;
  final bool reporterVerified;
  final bool canEdit;
  final bool canCancel;
  final bool canClaim;
  final ClaimSummary? myClaim;
  final int openClaimsCount;

  final bool canManage;
  final String? reporterId;
  final String? reporterNimNip;
  final String? createdByName;
  final Depositor? depositor;
  final String? rejectReason;
  final DateTime? verifiedAt;
  final String? verifiedByName;
  final String? ciriKhusus;
  final String? nomorSeri;

  const Report({
    required this.id,
    required this.type,
    required this.name,
    required this.category,
    required this.color,
    required this.location,
    required this.date,
    required this.description,
    required this.status,
    this.statusCode = '',
    this.score,
    this.searchScore,
    this.image,
    required this.owner,
    this.source = 'user',
    this.inventoryId,
    this.adminNotes,
    this.categoryId,
    this.colorCode,
    this.locationId,
    this.occurredDate,
    this.occurredTime,
    this.createdAt,
    this.isMine = false,
    this.isSaved = false,
    this.locationText,
    this.additionalInfo,
    this.condition,
    this.conditionLabel,
    this.reporterName,
    this.reporterInitials,
    this.reporterAffiliation,
    this.reporterVerified = false,
    this.canEdit = false,
    this.canCancel = false,
    this.canClaim = false,
    this.myClaim,
    this.openClaimsCount = 0,
    this.canManage = false,
    this.reporterId,
    this.reporterNimNip,
    this.createdByName,
    this.depositor,
    this.rejectReason,
    this.verifiedAt,
    this.verifiedByName,
    this.ciriKhusus,
    this.nomorSeri,
  });

  factory Report.fromJson(Map<String, dynamic> json) {
    final reporter = json['reporter'] is Map ? json['reporter'] as Map<String, dynamic> : const <String, dynamic>{};
    final claim = json['myClaim'];
    final depositor = json['depositor'];
    final createdBy = json['createdBy'];
    return Report(
      id: _str(json['id']),
      type: reportTypeFrom(_str(json['type'], 'found')),
      name: _str(json['name']),
      category: _str(json['category']),
      color: _str(json['color']),
      location: _str(json['location']),
      date: _str(json['date']),
      description: _str(json['description']),
      status: _str(json['statusLabel'], _str(json['status'])),
      statusCode: _str(json['status']),
      score: _int(json['score']),
      searchScore: _int(json['searchScore']),
      image: json['image']?.toString(),
      owner: _str(json['owner']),
      source: _str(json['source'], 'user'),
      inventoryId: json['inventoryId']?.toString(),
      adminNotes: json['adminNotes']?.toString(),
      categoryId: _int(json['categoryId']),
      colorCode: json['colorCode']?.toString(),
      locationId: _int(json['locationId']),
      occurredDate: json['occurredDate']?.toString(),
      occurredTime: json['occurredTime']?.toString(),
      createdAt: _date(json['createdAt']),
      isMine: _bool(json['isMine']),
      isSaved: _bool(json['isSaved']),
      locationText: json['locationText']?.toString(),
      additionalInfo: json['additionalInfo']?.toString(),
      condition: json['condition']?.toString(),
      conditionLabel: json['conditionLabel']?.toString(),
      reporterName: reporter['name']?.toString(),
      reporterInitials: reporter['initials']?.toString(),
      reporterAffiliation: reporter['affiliation']?.toString(),
      reporterVerified: _bool(reporter['verified']),
      canEdit: _bool(json['canEdit']),
      canCancel: _bool(json['canCancel']),
      canClaim: _bool(json['canClaim']),
      myClaim: claim is Map<String, dynamic> ? ClaimSummary.fromJson(claim) : null,
      openClaimsCount: _int(json['openClaimsCount']) ?? 0,
      canManage: _bool(json['canManage']),
      reporterId: reporter['id']?.toString() ?? json['reporterId']?.toString(),
      reporterNimNip: reporter['nimNip']?.toString(),
      createdByName: createdBy is Map ? createdBy['name']?.toString() : null,
      depositor: depositor is Map<String, dynamic> ? Depositor.fromJson(depositor) : null,
      rejectReason: json['rejectReason']?.toString(),
      verifiedAt: _date(json['verifiedAt']),
      verifiedByName: json['verifiedBy'] is Map ? (json['verifiedBy'] as Map)['name']?.toString() : null,
      ciriKhusus: json['ciriKhusus']?.toString(),
      nomorSeri: json['nomorSeri']?.toString(),
    );
  }

  Report copyWith({
    String? id,
    ReportType? type,
    String? name,
    String? category,
    String? color,
    String? location,
    String? date,
    String? description,
    String? status,
    String? statusCode,
    int? score,
    int? searchScore,
    String? image,
    String? owner,
    String? source,
    String? inventoryId,
    String? adminNotes,
    bool? isSaved,
    bool? isMine,
    bool? canClaim,
    ClaimSummary? myClaim,
    int? openClaimsCount,
  }) {
    return Report(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      category: category ?? this.category,
      color: color ?? this.color,
      location: location ?? this.location,
      date: date ?? this.date,
      description: description ?? this.description,
      status: status ?? this.status,
      statusCode: statusCode ?? this.statusCode,
      score: score ?? this.score,
      searchScore: searchScore ?? this.searchScore,
      image: image ?? this.image,
      owner: owner ?? this.owner,
      source: source ?? this.source,
      inventoryId: inventoryId ?? this.inventoryId,
      adminNotes: adminNotes ?? this.adminNotes,
      categoryId: categoryId,
      colorCode: colorCode,
      locationId: locationId,
      occurredDate: occurredDate,
      occurredTime: occurredTime,
      createdAt: createdAt,
      isMine: isMine ?? this.isMine,
      isSaved: isSaved ?? this.isSaved,
      locationText: locationText,
      additionalInfo: additionalInfo,
      condition: condition,
      conditionLabel: conditionLabel,
      reporterName: reporterName,
      reporterInitials: reporterInitials,
      reporterAffiliation: reporterAffiliation,
      reporterVerified: reporterVerified,
      canEdit: canEdit,
      canCancel: canCancel,
      canClaim: canClaim ?? this.canClaim,
      myClaim: myClaim ?? this.myClaim,
      openClaimsCount: openClaimsCount ?? this.openClaimsCount,
      canManage: canManage,
      reporterId: reporterId,
      reporterNimNip: reporterNimNip,
      createdByName: createdByName,
      depositor: depositor,
      rejectReason: rejectReason,
      verifiedAt: verifiedAt,
      verifiedByName: verifiedByName,
      ciriKhusus: ciriKhusus,
      nomorSeri: nomorSeri,
    );
  }
}

class Depositor {
  const Depositor({this.name, this.nimNip, this.phone});

  final String? name;
  final String? nimNip;
  final String? phone;

  factory Depositor.fromJson(Map<String, dynamic> json) => Depositor(
        name: json['name']?.toString(),
        nimNip: json['nimNip']?.toString(),
        phone: json['phone']?.toString(),
      );
}

class Message {
  final int id;
  final bool mine;
  final String text;
  final String time;
  final String kind;
  final String? attachmentUrl;
  final DateTime? createdAt;

  const Message({
    required this.id,
    required this.mine,
    required this.text,
    required this.time,
    this.kind = 'text',
    this.attachmentUrl,
    this.createdAt,
  });

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: _int(json['id']) ?? 0,
        mine: _bool(json['mine']),
        text: _str(json['text']),
        time: _str(json['time']),
        kind: _str(json['kind'], 'text'),
        attachmentUrl: json['attachmentUrl']?.toString(),
        createdAt: _date(json['createdAt']),
      );
}

class InventoryItem {
  final String id;
  final String reportId;
  final String name;
  final String image;
  final String storage;
  final String condition;
  final String status;
  final String statusCode;
  final String? conditionCode;
  final String? category;
  final StorageDetail? storageDetail;
  final DateTime? receivedAt;
  final String? receivedBy;
  final Depositor? depositor;
  final String source;
  final bool overdue;
  final bool canManage;

  const InventoryItem({
    required this.id,
    required this.reportId,
    required this.name,
    required this.image,
    required this.storage,
    required this.condition,
    required this.status,
    this.statusCode = '',
    this.conditionCode,
    this.category,
    this.storageDetail,
    this.receivedAt,
    this.receivedBy,
    this.depositor,
    this.source = 'admin_titip',
    this.overdue = false,
    this.canManage = false,
  });

  factory InventoryItem.fromJson(Map<String, dynamic> json) => InventoryItem(
        id: _str(json['id']),
        reportId: _str(json['reportId']),
        name: _str(json['name']),
        image: _str(json['image']),
        storage: _str(json['storage']),
        condition: _str(json['condition']),
        status: _str(json['statusLabel'], _str(json['status'])),
        statusCode: _str(json['status']),
        conditionCode: json['conditionCode']?.toString(),
        category: json['category']?.toString(),
        storageDetail: json['storageDetail'] is Map<String, dynamic>
            ? StorageDetail.fromJson(json['storageDetail'] as Map<String, dynamic>)
            : null,
        receivedAt: _date(json['receivedAt']),
        receivedBy: json['receivedBy']?.toString(),
        depositor: json['depositor'] is Map<String, dynamic>
            ? Depositor.fromJson(json['depositor'] as Map<String, dynamic>)
            : null,
        source: _str(json['source'], 'admin_titip'),
        overdue: _bool(json['overdue']),
        canManage: _bool(json['canManage']),
      );

  InventoryItem copyWith({String? status, String? statusCode}) => InventoryItem(
        id: id,
        reportId: reportId,
        name: name,
        image: image,
        storage: storage,
        condition: condition,
        status: status ?? this.status,
        statusCode: statusCode ?? this.statusCode,
        conditionCode: conditionCode,
        category: category,
        storageDetail: storageDetail,
        receivedAt: receivedAt,
        receivedBy: receivedBy,
        depositor: depositor,
        source: source,
        overdue: overdue,
        canManage: canManage,
      );
}

class StorageDetail {
  const StorageDetail({
    this.locationId,
    this.location,
    this.room,
    this.cabinet,
    this.storageCode,
  });

  final int? locationId;
  final String? location;
  final String? room;
  final String? cabinet;
  final String? storageCode;

  factory StorageDetail.fromJson(Map<String, dynamic> json) => StorageDetail(
        locationId: _int(json['locationId']),
        location: json['location']?.toString(),
        room: json['room']?.toString(),
        cabinet: json['cabinet']?.toString(),
        storageCode: json['storageCode']?.toString(),
      );
}

class Conversation {
  final String id;
  final String name;
  final String initials;
  final String affiliation;
  final String itemId;
  final String itemName;
  final String itemImage;
  final String reportStatus;
  final String transactionStatus;
  final String preview;
  final String time;
  final int unread;

  final String reportStatusCode;
  final String transactionStatusCode;
  final String? claimId;
  final String myRole;
  final String? avatarUrl;
  final bool locked;
  final DateTime? lockedAt;
  final DateTime? lastMessageAt;
  final String? activeHandoverId;

  const Conversation({
    required this.id,
    required this.name,
    required this.initials,
    required this.affiliation,
    required this.itemId,
    required this.itemName,
    required this.itemImage,
    required this.reportStatus,
    required this.transactionStatus,
    required this.preview,
    required this.time,
    required this.unread,
    this.reportStatusCode = '',
    this.transactionStatusCode = '',
    this.claimId,
    this.myRole = 'owner',
    this.avatarUrl,
    this.locked = false,
    this.lockedAt,
    this.lastMessageAt,
    this.activeHandoverId,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        id: _str(json['id']),
        name: _str(json['name']),
        initials: _str(json['initials']),
        affiliation: _str(json['affiliation']),
        itemId: _str(json['itemId']),
        itemName: _str(json['itemName']),
        itemImage: _str(json['itemImage']),
        reportStatus: _str(json['reportStatus']),
        transactionStatus: _str(json['transactionStatus']),
        preview: _str(json['preview']),
        time: _str(json['time']),
        unread: _int(json['unread']) ?? 0,
        reportStatusCode: _str(json['reportStatusCode']),
        transactionStatusCode: _str(json['transactionStatusCode']),
        claimId: json['claimId']?.toString(),
        myRole: _str(json['myRole'], 'owner'),
        avatarUrl: json['avatarUrl']?.toString(),
        locked: _bool(json['locked']),
        lockedAt: _date(json['lockedAt']),
        lastMessageAt: _date(json['lastMessageAt']),
        activeHandoverId: json['activeHandoverId']?.toString(),
      );

  Conversation copyWith({
    String? transactionStatus,
    String? preview,
    String? time,
    int? unread,
    bool? locked,
    String? activeHandoverId,
  }) {
    return Conversation(
      id: id,
      name: name,
      initials: initials,
      affiliation: affiliation,
      itemId: itemId,
      itemName: itemName,
      itemImage: itemImage,
      reportStatus: reportStatus,
      transactionStatus: transactionStatus ?? this.transactionStatus,
      preview: preview ?? this.preview,
      time: time ?? this.time,
      unread: unread ?? this.unread,
      reportStatusCode: reportStatusCode,
      transactionStatusCode: transactionStatusCode,
      claimId: claimId,
      myRole: myRole,
      avatarUrl: avatarUrl,
      locked: locked ?? this.locked,
      lockedAt: lockedAt,
      lastMessageAt: lastMessageAt,
      activeHandoverId: activeHandoverId ?? this.activeHandoverId,
    );
  }
}

class NotificationLink {
  const NotificationLink({required this.route, this.refId});

  final String route;
  final String? refId;

  factory NotificationLink.fromJson(Map<String, dynamic> json) => NotificationLink(
        route: _str(json['route']),
        refId: json['refId']?.toString(),
      );
}

class AppNotification {
  final int id;
  final String type;
  final String title;
  final String text;
  final bool unread;
  final DateTime? createdAt;
  final NotificationLink? link;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.text,
    required this.unread,
    this.createdAt,
    this.link,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: _int(json['id']) ?? 0,
        type: _str(json['type']),
        title: _str(json['title']),
        text: _str(json['text']),
        unread: _bool(json['unread']),
        createdAt: _date(json['createdAt']),
        link: json['link'] is Map<String, dynamic>
            ? NotificationLink.fromJson(json['link'] as Map<String, dynamic>)
            : null,
      );

  AppNotification copyWith({bool? unread}) => AppNotification(
        id: id,
        type: type,
        title: title,
        text: text,
        unread: unread ?? this.unread,
        createdAt: createdAt,
        link: link,
      );
}

class LocationRef {
  const LocationRef({required this.id, required this.name, this.path});

  final int id;
  final String name;
  final String? path;

  factory LocationRef.fromJson(Map<String, dynamic> json) => LocationRef(
        id: _int(json['id']) ?? 0,
        name: _str(json['name']),
        path: json['path']?.toString(),
      );
}

class UserProfile {
  final int id;
  final String nimNip;
  final String name;
  final String initials;
  final String? email;
  final String? phone;
  final String role;
  final bool isSuperAdmin;
  final String? civitasType;
  final String? faculty;
  final String? studyProgram;
  final String? position;
  final LocationRef? lokasiPenugasan;
  final String? avatarUrl;
  final String status;
  final String statusLabel;
  final bool verified;
  final Map<String, bool> notificationPrefs;

  const UserProfile({
    required this.id,
    required this.nimNip,
    required this.name,
    required this.initials,
    this.email,
    this.phone,
    required this.role,
    this.isSuperAdmin = false,
    this.civitasType,
    this.faculty,
    this.studyProgram,
    this.position,
    this.lokasiPenugasan,
    this.avatarUrl,
    this.status = 'aktif',
    this.statusLabel = 'Aktif',
    this.verified = false,
    this.notificationPrefs = const {},
  });

  bool get isAdmin => role == 'admin';

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.first;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final prefs = json['notificationPrefs'];
    return UserProfile(
      id: _int(json['id']) ?? 0,
      nimNip: _str(json['nimNip']),
      name: _str(json['name']),
      initials: _str(json['initials']),
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      role: _str(json['role'], 'user'),
      isSuperAdmin: _bool(json['isSuperAdmin']),
      civitasType: json['civitasType']?.toString(),
      faculty: json['faculty']?.toString(),
      studyProgram: json['studyProgram']?.toString(),
      position: json['position']?.toString(),
      lokasiPenugasan: json['lokasiPenugasan'] is Map<String, dynamic>
          ? LocationRef.fromJson(json['lokasiPenugasan'] as Map<String, dynamic>)
          : null,
      avatarUrl: json['avatarUrl']?.toString(),
      status: _str(json['status'], 'aktif'),
      statusLabel: _str(json['statusLabel'], 'Aktif'),
      verified: _bool(json['verified']),
      notificationPrefs: prefs is Map
          ? prefs.map((key, value) => MapEntry(key.toString(), value == true))
          : const {},
    );
  }
}

class Category {
  const Category({required this.id, required this.name, this.slug, this.sortOrder = 0});

  final int id;
  final String name;
  final String? slug;
  final int sortOrder;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: _int(json['id']) ?? 0,
        name: _str(json['name']),
        slug: json['slug']?.toString(),
        sortOrder: _int(json['sortOrder']) ?? 0,
      );
}

class ColorOption {
  const ColorOption({required this.code, required this.label});

  final String code;
  final String label;

  factory ColorOption.fromJson(Map<String, dynamic> json) =>
      ColorOption(code: _str(json['code']), label: _str(json['label']));
}

class LocationOption {
  const LocationOption({
    required this.id,
    required this.name,
    this.parentId,
    this.path = '',
    this.kind = '',
    this.isMeetingPoint = false,
    this.isStorage = false,
  });

  final int id;
  final String name;
  final int? parentId;
  final String path;
  final String kind;
  final bool isMeetingPoint;
  final bool isStorage;

  factory LocationOption.fromJson(Map<String, dynamic> json) => LocationOption(
        id: _int(json['id']) ?? 0,
        name: _str(json['name']),
        parentId: _int(json['parentId']),
        path: _str(json['path']),
        kind: _str(json['kind']),
        isMeetingPoint: _bool(json['isMeetingPoint']),
        isStorage: _bool(json['isStorage']),
      );
}

class ConditionOption {
  const ConditionOption({required this.code, required this.label});

  final String code;
  final String label;

  factory ConditionOption.fromJson(Map<String, dynamic> json) =>
      ConditionOption(code: _str(json['code']), label: _str(json['label']));
}

class AppMeta {
  const AppMeta({
    this.categories = const [],
    this.colors = const [],
    this.locations = const [],
    this.meetingPoints = const [],
    this.conditions = const [],
    this.suggestedKeywords = const [],
    this.matchMinScore = 75,
  });

  final List<Category> categories;
  final List<ColorOption> colors;
  final List<LocationOption> locations;
  final List<LocationOption> meetingPoints;
  final List<ConditionOption> conditions;
  final List<String> suggestedKeywords;
  final int matchMinScore;

  factory AppMeta.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(dynamic raw, T Function(Map<String, dynamic>) parse) =>
        raw is List ? raw.whereType<Map<String, dynamic>>().map(parse).toList() : <T>[];
    return AppMeta(
      categories: list(json['categories'], Category.fromJson),
      colors: list(json['colors'], ColorOption.fromJson),
      locations: list(json['locations'], LocationOption.fromJson),
      meetingPoints: list(json['meetingPoints'], LocationOption.fromJson),
      conditions: list(json['conditions'], ConditionOption.fromJson),
      suggestedKeywords: _strings(json['suggestedKeywords']),
      matchMinScore: _int(json['matchMinScore']) ?? 75,
    );
  }

  Category? categoryById(int? id) {
    if (id == null) return null;
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  LocationOption? locationById(int? id) {
    if (id == null) return null;
    for (final l in [...locations, ...meetingPoints]) {
      if (l.id == id) return l;
    }
    return null;
  }

  ColorOption? colorByCode(String? code) {
    for (final c in colors) {
      if (c.code == code) return c;
    }
    return null;
  }
}

class Claim {
  final String id;
  final String status;
  final String statusLabel;
  final Report? foundReport;
  final Report? lostReport;
  final String claimantName;
  final String claimantInitials;
  final String claimantAffiliation;
  final String? claimantNimNip;
  final int? matchScore;
  final String? proofText;
  final String? ciriAnswer;
  final List<String> proofImages;
  final String? referenceCiriKhusus;
  final String verifier;
  final bool disputed;
  final bool onHold;
  final bool canReview;
  final bool canCancel;
  final String? reviewNote;
  final String? conversationId;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  const Claim({
    required this.id,
    required this.status,
    required this.statusLabel,
    this.foundReport,
    this.lostReport,
    this.claimantName = '',
    this.claimantInitials = '',
    this.claimantAffiliation = '',
    this.claimantNimNip,
    this.matchScore,
    this.proofText,
    this.ciriAnswer,
    this.proofImages = const [],
    this.referenceCiriKhusus,
    this.verifier = 'penemu',
    this.disputed = false,
    this.onHold = false,
    this.canReview = false,
    this.canCancel = false,
    this.reviewNote,
    this.conversationId,
    this.createdAt,
    this.reviewedAt,
  });

  factory Claim.fromJson(Map<String, dynamic> json) {
    final claimant = json['claimant'] is Map<String, dynamic>
        ? json['claimant'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return Claim(
      id: _str(json['id']),
      status: _str(json['status']),
      statusLabel: _str(json['statusLabel'], _str(json['status'])),
      foundReport: json['foundReport'] is Map<String, dynamic>
          ? Report.fromJson(json['foundReport'] as Map<String, dynamic>)
          : null,
      lostReport: json['lostReport'] is Map<String, dynamic>
          ? Report.fromJson(json['lostReport'] as Map<String, dynamic>)
          : null,
      claimantName: _str(claimant['name']),
      claimantInitials: _str(claimant['initials']),
      claimantAffiliation: _str(claimant['affiliation']),
      claimantNimNip: claimant['nimNip']?.toString(),
      matchScore: _int(json['matchScore']),
      proofText: json['proofText']?.toString(),
      ciriAnswer: json['ciriAnswer']?.toString(),
      proofImages: _strings(json['proofImages']),
      referenceCiriKhusus: json['referenceCiriKhusus']?.toString(),
      verifier: _str(json['verifier'], 'penemu'),
      disputed: _bool(json['disputed']),
      onHold: _bool(json['onHold']),
      canReview: _bool(json['canReview']),
      canCancel: _bool(json['canCancel']),
      reviewNote: json['reviewNote']?.toString(),
      conversationId: json['conversationId']?.toString(),
      createdAt: _date(json['createdAt']),
      reviewedAt: _date(json['reviewedAt']),
    );
  }
}

class Handover {
  final String id;
  final String status;
  final String statusLabel;
  final String method;
  final String itemId;
  final String itemName;
  final String? itemImage;
  final String? claimId;
  final String? conversationId;
  final String? inventoryId;
  final DateTime? scheduledAt;
  final String dateLabel;
  final String timeLabel;
  final String location;
  final int? locationId;
  final String? note;
  final String myRole;
  final bool proposedByMe;
  final bool canAccept;
  final bool canShowQr;
  final bool canScan;
  final DateTime? qrExpiresAt;
  final DateTime? completedAt;
  final int? rating;

  const Handover({
    required this.id,
    required this.status,
    required this.statusLabel,
    this.method = 'qr',
    this.itemId = '',
    this.itemName = '',
    this.itemImage,
    this.claimId,
    this.conversationId,
    this.inventoryId,
    this.scheduledAt,
    this.dateLabel = '',
    this.timeLabel = '',
    this.location = '',
    this.locationId,
    this.note,
    this.myRole = 'owner',
    this.proposedByMe = false,
    this.canAccept = false,
    this.canShowQr = false,
    this.canScan = false,
    this.qrExpiresAt,
    this.completedAt,
    this.rating,
  });

  factory Handover.fromJson(Map<String, dynamic> json) {
    final item = json['item'] is Map<String, dynamic>
        ? json['item'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return Handover(
      id: _str(json['id']),
      status: _str(json['status']),
      statusLabel: _str(json['statusLabel'], _str(json['status'])),
      method: _str(json['method'], 'qr'),
      itemId: _str(item['id']),
      itemName: _str(item['name']),
      itemImage: item['image']?.toString(),
      claimId: json['claimId']?.toString(),
      conversationId: json['conversationId']?.toString(),
      inventoryId: json['inventoryId']?.toString(),
      scheduledAt: _date(json['scheduledAt']),
      dateLabel: _str(json['dateLabel']),
      timeLabel: _str(json['timeLabel']),
      location: _str(json['location']),
      locationId: _int(json['locationId']),
      note: json['note']?.toString(),
      myRole: _str(json['myRole'], 'owner'),
      proposedByMe: _bool(json['proposedByMe']),
      canAccept: _bool(json['canAccept']),
      canShowQr: _bool(json['canShowQr']),
      canScan: _bool(json['canScan']),
      qrExpiresAt: _date(json['qrExpiresAt']),
      completedAt: _date(json['completedAt']),
      rating: _int(json['rating']),
    );
  }
}

class UploadResult {
  const UploadResult({
    required this.id,
    required this.url,
    required this.visibility,
    this.mime,
    this.sizeBytes,
  });

  final int id;
  final String url;
  final String visibility;
  final String? mime;
  final int? sizeBytes;

  factory UploadResult.fromJson(Map<String, dynamic> json) => UploadResult(
        id: _int(json['id']) ?? 0,
        url: _str(json['url']),
        visibility: _str(json['visibility']),
        mime: json['mime']?.toString(),
        sizeBytes: _int(json['sizeBytes']),
      );
}

class PageResult {
  const PageResult({required this.items, required this.total, this.page = 1, this.limit = 20});

  final List<dynamic> items;
  final int total;
  final int page;
  final int limit;

  factory PageResult.fromJson(Map<String, dynamic> json) => PageResult(
        items: json['items'] is List ? json['items'] as List : const [],
        total: _int(json['total']) ?? 0,
        page: _int(json['page']) ?? 1,
        limit: _int(json['limit']) ?? 20,
      );

  List<Report> get reports =>
      items.whereType<Map<String, dynamic>>().map(Report.fromJson).toList();
}