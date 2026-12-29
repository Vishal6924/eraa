import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/firebase_error_mapper.dart';
import '../domain/user_profile.dart';

/// Abstraction for user profile persistence in Cloud Firestore (`users/{uid}`).
abstract class UserProfileRepository {
  Stream<UserProfile?> watchUserProfile(String uid);
  Future<UserProfile?> fetchUserProfile(String uid);
  Future<void> createUserProfileIfMissing({
    required String uid,
    required String displayName,
    required String email,
    String? profileImage,
    String? timezone,
  });
  Future<void> updateUserProfile({
    required String uid,
    String? displayName,
    String? timezone,
    String? profileImage,
  });
  Future<void> deleteUserProfile(String uid);
}

class FirestoreUserProfileRepository implements UserProfileRepository {
  FirestoreUserProfileRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  @override
  Stream<UserProfile?> watchUserProfile(String uid) {
    return _users.doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return UserProfile.fromFirestore(snapshot);
    });
  }

  @override
  Future<UserProfile?> fetchUserProfile(String uid) async {
    try {
      final doc = await _users.doc(uid).get();
      if (!doc.exists) return null;
      return UserProfile.fromFirestore(doc);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> createUserProfileIfMissing({
    required String uid,
    required String displayName,
    required String email,
    String? profileImage,
    String? timezone,
  }) async {
    try {
      final docRef = _users.doc(uid);
      await _firestore.runTransaction((transaction) async {
        final existing = await transaction.get(docRef);
        if (existing.exists) return;

        final profile = UserProfile(
          uid: uid,
          displayName: displayName.trim(),
          email: email.trim(),
          profileImage: profileImage,
          timezone: timezone ?? DateTime.now().timeZoneName,
          coupleId: null,
          accountStatus: 'active',
        );
        transaction.set(docRef, profile.toCreateMap());
      });
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> updateUserProfile({
    required String uid,
    String? displayName,
    String? timezone,
    String? profileImage,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (displayName != null) {
        updates['displayName'] = displayName.trim();
      }
      if (timezone != null) {
        updates['timezone'] = timezone.trim();
      }
      if (profileImage != null) {
        updates['profileImage'] = profileImage;
      }

      await _users.doc(uid).set(updates, SetOptions(merge: true));
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> deleteUserProfile(String uid) async {
    try {
      await _users.doc(uid).delete();
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }
}
