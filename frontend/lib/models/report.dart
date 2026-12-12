// A resident's report as the server describes it. Times arrive as UTC text
// (ISO 8601) and are kept as DateTime; screens show them in local time.

// The server stores UTC. DateTime.parse treats a time without an offset as
// local time, so one is added when missing: the time is never shifted.
DateTime parseUtc(String text) {
  final hasOffset = RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(text);
  return DateTime.parse(hasOffset ? text : '${text}Z');
}

// One row of My Reports.
class ReportSummary {
  final String ticket;
  final String status;
  final String description; // the first 200 characters
  final DateTime updatedAt; // last change

  const ReportSummary({
    required this.ticket,
    required this.status,
    required this.description,
    required this.updatedAt,
  });

  factory ReportSummary.fromJson(Map<String, dynamic> json) {
    return ReportSummary(
      ticket: json['ticket'] as String,
      status: json['status'] as String,
      description: json['description'] as String,
      updatedAt: parseUtc(json['updated_at'] as String),
    );
  }
}

// One item of a staff member's Work Queue. It never says who sent it.
class QueueItem {
  final String ticket;
  final String status;
  final String description; // the first 200 characters
  final String address;
  final String group;
  final DateTime createdAt; // sent

  const QueueItem({
    required this.ticket,
    required this.status,
    required this.description,
    required this.address,
    required this.group,
    required this.createdAt,
  });

  factory QueueItem.fromJson(Map<String, dynamic> json) {
    return QueueItem(
      ticket: json['ticket'] as String,
      status: json['status'] as String,
      description: json['description'] as String,
      address: json['address'] as String,
      group: json['group'] as String,
      createdAt: parseUtc(json['created_at'] as String),
    );
  }
}

// A note staff wrote for the resident.
class ReportNote {
  final String text;
  final DateTime createdAt;

  const ReportNote({required this.text, required this.createdAt});

  factory ReportNote.fromJson(Map<String, dynamic> json) {
    return ReportNote(
      text: json['text'] as String,
      createdAt: parseUtc(json['created_at'] as String),
    );
  }
}

// Everything about one report (Report Details).
class ReportDetails {
  final String ticket;
  final String status;
  final String description;
  final String address;
  final String group;
  final String? category; // null until assigned
  final String? department; // null until assigned
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ReportNote> notes; // oldest first

  const ReportDetails({
    required this.ticket,
    required this.status,
    required this.description,
    required this.address,
    required this.group,
    required this.category,
    required this.department,
    required this.createdAt,
    required this.updatedAt,
    required this.notes,
  });

  factory ReportDetails.fromJson(Map<String, dynamic> json) {
    return ReportDetails(
      ticket: json['ticket'] as String,
      status: json['status'] as String,
      description: json['description'] as String,
      address: json['address'] as String,
      group: json['group'] as String,
      category: json['category'] as String?,
      department: json['department'] as String?,
      createdAt: parseUtc(json['created_at'] as String),
      updatedAt: parseUtc(json['updated_at'] as String),
      notes: [
        for (final note in json['notes'] as List<dynamic>)
          ReportNote.fromJson(note as Map<String, dynamic>),
      ],
    );
  }
}
