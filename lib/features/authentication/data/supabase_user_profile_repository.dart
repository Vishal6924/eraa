import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_error_mapper.dart';
import '../domain/user_profile.dart';
import 'user_profile_repository.dart';

/// Supabase PostgreSQL implementation of [UserProfileRepository] (`public.profiles`).
class SupabaseUserProfileRepository implements UserProfileRepository {
  SupabaseUserProfileRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<UserProfile?> watchUserProfile(String uid) {
    return _client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', uid)
        .map((rows) {
          if (rows.isEmpty) return null;
          return UserProfile.fromSupabaseMap(rows.first);
        });
  }

  @override
  Future<UserProfile?> fetchUserProfile(String uid) async {
    try {
      final row = await _client
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();
      if (row == null) return null;
      return UserProfile.fromSupabaseMap(row);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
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
      final existing = await fetchUserProfile(uid);
      if (existing != null) return;

      await _client.from('profiles').insert({
        'id': uid,
        'display_name': displayName.trim(),
        'email': email.trim(),
        'profile_image': profileImage,
        'timezone': timezone ?? DateTime.now().timeZoneName,
        'couple_id': null,
        'account_status': 'active',
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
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
      final updates = <String, dynamic>{};
      if (displayName != null) {
        updates['display_name'] = displayName.trim();
      }
      if (timezone != null) {
        updates['timezone'] = timezone.trim();
      }
      if (profileImage != null) {
        updates['profile_image'] = profileImage;
      }
      if (updates.isEmpty) return;

      await _client.from('profiles').update(updates).eq('id', uid);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> deleteUserProfile(String uid) async {
    // Profile deletion is handled atomically via the `delete-account` Edge Function
    // when deleting the auth.users record (ON DELETE CASCADE).
  }
}
