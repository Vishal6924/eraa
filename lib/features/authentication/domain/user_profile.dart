import 'package:cloud_firestore/cloud_firestore.dart';

/// Domain model representing a user profile stored at `users/{uid}`.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.timezone,
    required this.accountStatus,
    this.profileImage,
    this.coupleId,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String displayName;
  final String email;
  final String? profileImage;
  final String timezone;
  final String? coupleId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String accountStatus;

  factory UserProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return UserProfile.fromMap(doc.id, data);
  }

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    return UserProfile(
      uid: (data['uid'] as String?) ?? uid,
      displayName: (data['displayName'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      profileImage: data['profileImage'] as String?,
      timezone: (data['timezone'] as String?) ?? 'UTC',
      coupleId: data['coupleId'] as String?,
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
      accountStatus: (data['accountStatus'] as String?) ?? 'active',
    );
  }

  factory UserProfile.fromSupabaseMap(Map<String, dynamic> data) {
    return UserProfile(
      uid: (data['id'] as String?) ?? '',
      displayName: (data['display_name'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      profileImage: data['profile_image'] as String?,
      timezone: (data['timezone'] as String?) ?? 'UTC',
      coupleId: data['couple_id'] as String?,
      createdAt: _parseTimestamp(data['created_at']),
      updatedAt: _parseTimestamp(data['updated_at']),
      accountStatus: (data['account_status'] as String?) ?? 'active',
    );
  }

  static DateTime? _parseTimestamp(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'profileImage': profileImage,
      'timezone': timezone,
      'coupleId': coupleId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'accountStatus': accountStatus,
    };
  }

  UserProfile copyWith({
    String? displayName,
    String? email,
    String? profileImage,
    String? timezone,
    String? coupleId,
    String? accountStatus,
  }) {
    return UserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      profileImage: profileImage ?? this.profileImage,
      timezone: timezone ?? this.timezone,
      coupleId: coupleId ?? this.coupleId,
      createdAt: createdAt,
      updatedAt: updatedAt,
      accountStatus: accountStatus ?? this.accountStatus,
    );
  }
}
