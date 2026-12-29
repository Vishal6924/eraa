import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/supabase_error_mapper.dart';
import '../domain/couple_connection.dart';
import '../domain/partner_invitation.dart';
import 'partner_connection_repository.dart';

/// Supabase PostgreSQL + Realtime + RPC implementation of [PartnerConnectionRepository].
class SupabasePartnerConnectionRepository
    implements PartnerConnectionRepository {
  SupabasePartnerConnectionRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<PartnerInvitation?> watchOutgoingPendingInvitation(String uid) {
    return _client
        .from('partner_invitations')
        .stream(primaryKey: ['id'])
        .eq('sender_id', uid)
        .map((rows) {
          final pending = rows
              .where((row) => row['status'] == 'pending')
              .toList(growable: false);
          if (pending.isEmpty) return null;
          return PartnerInvitation.fromSupabaseMap(pending.first);
        });
  }

  @override
  Stream<PartnerInvitation?> watchIncomingPendingInvitation(String uid) {
    return _client
        .from('partner_invitations')
        .stream(primaryKey: ['id'])
        .eq('recipient_id', uid)
        .map((rows) {
          final pending = rows
              .where((row) => row['status'] == 'pending')
              .toList(growable: false);
          if (pending.isEmpty) return null;
          return PartnerInvitation.fromSupabaseMap(pending.first);
        });
  }

  @override
  Stream<CoupleConnection?> watchCoupleConnection(String coupleId) {
    return _client
        .from('couples')
        .stream(primaryKey: ['id'])
        .eq('id', coupleId)
        .map((rows) {
          if (rows.isEmpty) return null;
          return CoupleConnection.fromSupabaseMap(rows.first);
        });
  }

  @override
  Future<PartnerInvitation> createInvitation() async {
    try {
      final raw = await _client.rpc<Map<String, dynamic>>(
        'create_partner_invitation',
      );
      final data = _requireOk(raw);
      return PartnerInvitation(
        invitationId: data['invitation_id'] as String,
        senderId: _client.auth.currentUser?.id ?? '',
        status: InvitationStatus.fromString(data['status'] as String?),
        expiresAt:
            DateTime.tryParse((data['expires_at'] as String?) ?? '') ??
            DateTime.now().add(const Duration(hours: 24)),
        rawCode: data['code'] as String?,
      );
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<PartnerInvitation> submitInvitationCode(String code) async {
    try {
      final raw = await _client.rpc<Map<String, dynamic>>(
        'submit_invitation_code',
        params: {'p_code': code.trim()},
      );
      final data = _requireOk(raw);
      return PartnerInvitation(
        invitationId: data['invitation_id'] as String,
        senderId: data['sender_id'] as String,
        senderDisplayName: data['sender_display_name'] as String?,
        status: InvitationStatus.fromString(data['status'] as String?),
        expiresAt:
            DateTime.tryParse((data['expires_at'] as String?) ?? '') ??
            DateTime.now(),
      );
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<String> acceptInvitation(String invitationId) async {
    try {
      final raw = await _client.rpc<Map<String, dynamic>>(
        'accept_partner_invitation',
        params: {'p_invitation_id': invitationId},
      );
      final data = _requireOk(raw);
      return data['couple_id'] as String;
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> rejectInvitation(String invitationId) async {
    try {
      final raw = await _client.rpc<Map<String, dynamic>>(
        'reject_partner_invitation',
        params: {'p_invitation_id': invitationId},
      );
      _requireOk(raw);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> cancelInvitation(String invitationId) async {
    try {
      final raw = await _client.rpc<Map<String, dynamic>>(
        'cancel_partner_invitation',
        params: {'p_invitation_id': invitationId},
      );
      _requireOk(raw);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> disconnectPartner() async {
    try {
      final raw = await _client.rpc<Map<String, dynamic>>(
        'disconnect_partner',
      );
      _requireOk(raw);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  Map<String, dynamic> _requireOk(Map<String, dynamic> data) {
    if (data['ok'] == true) return data;
    final code = data['code'] as String?;
    final message =
        (data['message'] as String?) ??
        'Connection request failed. Please try again.';
    if (code == 'invalid_format' || code == 'self_invitation') {
      throw ValidationException(message, code: code);
    }
    throw AuthException(message, code: code);
  }
}
