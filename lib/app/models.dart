enum Role { user, admin }

enum ReportType { lost, found }

ReportType reportTypeFrom(String value) =>
    value == 'lost' ? ReportType.lost : ReportType.found;

String reportTypeValue(ReportType type) =>
    type == ReportType.lost ? 'lost' : 'found';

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
  final int? score;
  final String? image;
  final String owner;
  final String source;
  final String? inventoryId;
  final String? adminNotes;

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
    this.score,
    this.image,
    required this.owner,
    this.source = 'user',
    this.inventoryId,
    this.adminNotes,
  });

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
    int? score,
    String? image,
    String? owner,
    String? source,
    String? inventoryId,
    String? adminNotes,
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
      score: score ?? this.score,
      image: image ?? this.image,
      owner: owner ?? this.owner,
      source: source ?? this.source,
      inventoryId: inventoryId ?? this.inventoryId,
      adminNotes: adminNotes ?? this.adminNotes,
    );
  }
}

class Message {
  final int id;
  final bool mine;
  final String text;
  final String time;

  const Message({
    required this.id,
    required this.mine,
    required this.text,
    required this.time,
  });
}

class InventoryItem {
  final String id;
  final String reportId;
  final String name;
  final String image;
  final String storage;
  final String condition;
  final String status;

  const InventoryItem({
    required this.id,
    required this.reportId,
    required this.name,
    required this.image,
    required this.storage,
    required this.condition,
    required this.status,
  });

  InventoryItem copyWith({String? status}) => InventoryItem(
    id: id,
    reportId: reportId,
    name: name,
    image: image,
    storage: storage,
    condition: condition,
    status: status ?? this.status,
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
  });

  Conversation copyWith({
    String? transactionStatus,
    String? preview,
    String? time,
    int? unread,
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
    );
  }
}

class AppNotification {
  final int id;
  final String type;
  final String title;
  final String text;
  final bool unread;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.text,
    required this.unread,
  });

  AppNotification copyWith({bool? unread}) => AppNotification(
    id: id,
    type: type,
    title: title,
    text: text,
    unread: unread ?? this.unread,
  );
}
