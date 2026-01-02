enum CallStatus {
  pending,
  dialing,
  answered,
  unanswered,
  skipped,
  failed,
}

class ContactListModel {
  int? id;
  String name;
  DateTime createdAt;
  int totalCount;

  ContactListModel({
    this.id,
    required this.name,
    required this.createdAt,
    required this.totalCount,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.toIso8601String(),
      'total_count': totalCount,
    };
  }

  factory ContactListModel.fromMap(Map<String, dynamic> map) {
    return ContactListModel(
      id: map['id'],
      name: map['name'],
      createdAt: DateTime.parse(map['created_at']),
      totalCount: map['total_count'],
    );
  }
}

class ContactModel {
  int? id;
  int? listId;
  String name;
  String phoneNumber;
  String? notes;
  CallStatus status;
  int retryCount;
  DateTime? lastCalledAt;

  ContactModel({
    this.id,
    this.listId,
    required this.name,
    required this.phoneNumber,
    this.notes,
    this.status = CallStatus.pending,
    this.retryCount = 0,
    this.lastCalledAt,
  });

  Map<String, dynamic> toMap(int listId) {
    return {
      'id': id,
      'list_id': listId,
      'name': name,
      'phone_number': phoneNumber,
      'notes': notes,
      'status': status.name,
      'retry_count': retryCount,
      'last_called_at': lastCalledAt?.toIso8601String(),
    };
  }

  factory ContactModel.fromMap(Map<String, dynamic> map) {
    return ContactModel(
      id: map['id'],
      listId: map['list_id'],
      name: map['name'] ?? '',
      phoneNumber: map['phone_number'] ?? '',
      notes: map['notes'],
      status: CallStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => CallStatus.pending,
      ),
      retryCount: map['retry_count'] ?? 0,
      lastCalledAt: map['last_called_at'] != null ? DateTime.parse(map['last_called_at']) : null,
    );
  }

  factory ContactModel.fromList(List<dynamic> row) {

    
    String name = '';
    String phone = '';
    String? notes;

    if (row.isNotEmpty) {
      if (row.length >= 2) {
        name = row[0].toString();
        phone = row[1].toString();
        if (row.length > 2) {
          notes = row[2].toString();
        }
      } else if (row.length == 1) {
        phone = row[0].toString();
        name = 'Unknown';
      }
    }
    
    // Cleanup phone number
    phone = phone.replaceAll(RegExp(r'[^0-9+]'), '');

    return ContactModel(
      name: name,
      phoneNumber: phone,
      notes: notes,
    );
  }
}
