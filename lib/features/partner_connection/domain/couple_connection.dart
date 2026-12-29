import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a private couple workspace (`couples/{coupleId}`).
class CoupleConnection {
  const CoupleConnection({
    required this.coupleId,
    required this.memberIds,
    required this.connectionStatus,
    this.createdAt,
    this.updatedAt,
  });

  final String coupleId;
  final List<String> memberIds;
  final String connectionStatus;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isConnected => connectionStatus == 'connected';

  String? partnerUidFor(String currentUid) {
    for (final id in memberIds) {
      if (id != currentUid) return id;
    }
    return null;
  }

  factory CoupleConnection.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawMembers = data['memberIds'];
    final members = rawMembers is List
        ? rawMembers.whereType<String>().toList(growable: false)
        : const <String>[];

    return CoupleConnection(
      coupleId: doc.id,
      memberIds: members,
      connectionStatus: (data['connectionStatus'] as String?) ?? 'disconnected',
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }

  factory CoupleConnection.fromSupabaseMap(Map<String, dynamic> data) {
    final rawMembers = data['member_ids'];
    final members = rawMembers is List
        ? rawMembers.whereType<String>().toList(growable: false)
        : const <String>[];

    return CoupleConnection(
      coupleId: (data['id'] as String?) ?? '',
      memberIds: members,
      connectionStatus: (data['connection_status'] as String?) ?? 'disconnected',
      createdAt: _parseTimestamp(data['created_at']),
      updatedAt: _parseTimestamp(data['updated_at']),
    );
  }

  static DateTime? _parseTimestamp(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
