import 'package:cloud_firestore/cloud_firestore.dart';

enum InvitationStatus {
  pending,
  accepted,
  rejected,
  expired,
  cancelled;

  static InvitationStatus fromString(String? value) {
    return switch (value) {
      'accepted' => InvitationStatus.accepted,
      'rejected' => InvitationStatus.rejected,
      'expired' => InvitationStatus.expired,
      'cancelled' => InvitationStatus.cancelled,
      _ => InvitationStatus.pending,
    };
  }
}

/// Represents a partner invitation document (`partnerInvitations/{invitationId}`).
class PartnerInvitation {
  const PartnerInvitation({
    required this.invitationId,
    required this.senderId,
    required this.status,
    required this.expiresAt,
    this.recipientId,
    this.createdAt,
    this.acceptedAt,
    this.rawCode,
    this.senderDisplayName,
  });

  final String invitationId;
  final String senderId;
  final String? recipientId;
  final InvitationStatus status;
  final DateTime expiresAt;
  final DateTime? createdAt;
  final DateTime? acceptedAt;

  /// Only available in-memory to the sender right after creation; never stored in Firestore.
  final String? rawCode;
  final String? senderDisplayName;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  factory PartnerInvitation.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return PartnerInvitation(
      invitationId: doc.id,
      senderId: (data['senderId'] as String?) ?? '',
      recipientId: data['recipientId'] as String?,
      status: InvitationStatus.fromString(data['status'] as String?),
      expiresAt: _parseTimestamp(data['expiresAt']) ?? DateTime.now(),
      createdAt: _parseTimestamp(data['createdAt']),
      acceptedAt: _parseTimestamp(data['acceptedAt']),
    );
  }

  factory PartnerInvitation.fromSupabaseMap(Map<String, dynamic> data) {
    return PartnerInvitation(
      invitationId: (data['id'] as String?) ?? '',
      senderId: (data['sender_id'] as String?) ?? '',
      recipientId: data['recipient_id'] as String?,
      status: InvitationStatus.fromString(data['status'] as String?),
      expiresAt: _parseTimestamp(data['expires_at']) ?? DateTime.now(),
      createdAt: _parseTimestamp(data['created_at']),
      acceptedAt: _parseTimestamp(data['accepted_at']),
      rawCode: data['code'] as String?,
      senderDisplayName: data['sender_display_name'] as String?,
    );
  }

  static DateTime? _parseTimestamp(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  PartnerInvitation copyWith({
    InvitationStatus? status,
    String? recipientId,
    String? rawCode,
    String? senderDisplayName,
  }) {
    return PartnerInvitation(
      invitationId: invitationId,
      senderId: senderId,
      recipientId: recipientId ?? this.recipientId,
      status: status ?? this.status,
      expiresAt: expiresAt,
      createdAt: createdAt,
      acceptedAt: acceptedAt,
      rawCode: rawCode ?? this.rawCode,
      senderDisplayName: senderDisplayName ?? this.senderDisplayName,
    );
  }
}
