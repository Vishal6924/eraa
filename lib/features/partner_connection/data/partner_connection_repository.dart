import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/firebase_error_mapper.dart';
import '../domain/couple_connection.dart';
import '../domain/partner_invitation.dart';

/// Abstraction for secure partner invitations and couple connection operations.
abstract class PartnerConnectionRepository {
  Stream<PartnerInvitation?> watchOutgoingPendingInvitation(String uid);
  Stream<PartnerInvitation?> watchIncomingPendingInvitation(String uid);
  Stream<CoupleConnection?> watchCoupleConnection(String coupleId);

  Future<PartnerInvitation> createInvitation();
  Future<PartnerInvitation> submitInvitationCode(String code);
  Future<String> acceptInvitation(String invitationId);
  Future<void> rejectInvitation(String invitationId);
  Future<void> cancelInvitation(String invitationId);
  Future<void> disconnectPartner();
}

class FirebasePartnerConnectionRepository
    implements PartnerConnectionRepository {
  FirebasePartnerConnectionRepository({
    required FirebaseFirestore firestore,
    required FirebaseFunctions functions,
  }) : _db = firestore,
       _cloudFunctions = functions;

  final FirebaseFirestore _db;
  final FirebaseFunctions _cloudFunctions;

  @override
  Stream<PartnerInvitation?> watchOutgoingPendingInvitation(String uid) {
    return _db
        .collection('partnerInvitations')
        .where('senderId', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .snapshots()
        .map((snap) {
          if (snap.docs.isEmpty) return null;
          return PartnerInvitation.fromFirestore(snap.docs.first);
        });
  }

  @override
  Stream<PartnerInvitation?> watchIncomingPendingInvitation(String uid) {
    return _db
        .collection('partnerInvitations')
        .where('recipientId', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .snapshots()
        .map((snap) {
          if (snap.docs.isEmpty) return null;
          return PartnerInvitation.fromFirestore(snap.docs.first);
        });
  }

  @override
  Stream<CoupleConnection?> watchCoupleConnection(String coupleId) {
    return _db.collection('couples').doc(coupleId).snapshots().map((
      doc,
    ) {
      if (!doc.exists) return null;
      return CoupleConnection.fromFirestore(doc);
    });
  }

  @override
  Future<PartnerInvitation> createInvitation() async {
    try {
      final callable = _cloudFunctions.httpsCallable('createPartnerInvitation');
      final response = await callable.call<Map<String, dynamic>>();
      final data = response.data;

      return PartnerInvitation(
        invitationId: data['invitationId'] as String,
        senderId: '',
        status: InvitationStatus.fromString(data['status'] as String?),
        expiresAt: DateTime.fromMillisecondsSinceEpoch(
          (data['expiresAtMillis'] as num).toInt(),
        ),
        rawCode: data['code'] as String?,
      );
    } on FirebaseFunctionsException catch (error) {
      throw _mapFunctionsError(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<PartnerInvitation> submitInvitationCode(String code) async {
    try {
      final callable = _cloudFunctions.httpsCallable('submitInvitationCode');
      final response = await callable.call<Map<String, dynamic>>({
        'code': code.trim(),
      });
      final data = response.data;

      return PartnerInvitation(
        invitationId: data['invitationId'] as String,
        senderId: data['senderId'] as String,
        senderDisplayName: data['senderDisplayName'] as String?,
        status: InvitationStatus.fromString(data['status'] as String?),
        expiresAt: DateTime.fromMillisecondsSinceEpoch(
          (data['expiresAtMillis'] as num).toInt(),
        ),
      );
    } on FirebaseFunctionsException catch (error) {
      throw _mapFunctionsError(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<String> acceptInvitation(String invitationId) async {
    try {
      final callable = _cloudFunctions.httpsCallable('acceptPartnerInvitation');
      final response = await callable.call<Map<String, dynamic>>({
        'invitationId': invitationId,
      });
      return response.data['coupleId'] as String;
    } on FirebaseFunctionsException catch (error) {
      throw _mapFunctionsError(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> rejectInvitation(String invitationId) async {
    try {
      final callable = _cloudFunctions.httpsCallable('rejectPartnerInvitation');
      await callable.call<Map<String, dynamic>>({
        'invitationId': invitationId,
      });
    } on FirebaseFunctionsException catch (error) {
      throw _mapFunctionsError(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> cancelInvitation(String invitationId) async {
    try {
      final callable = _cloudFunctions.httpsCallable('cancelPartnerInvitation');
      await callable.call<Map<String, dynamic>>({
        'invitationId': invitationId,
      });
    } on FirebaseFunctionsException catch (error) {
      throw _mapFunctionsError(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> disconnectPartner() async {
    try {
      final callable = _cloudFunctions.httpsCallable('disconnectPartner');
      await callable.call<Map<String, dynamic>>();
    } on FirebaseFunctionsException catch (error) {
      throw _mapFunctionsError(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  AppException _mapFunctionsError(FirebaseFunctionsException error) {
    final msg = error.message ?? 'Connection request failed. Please try again.';
    return switch (error.code) {
      'unauthenticated' ||
      'permission-denied' => PermissionException(msg, code: error.code),
      'invalid-argument' => ValidationException(msg, code: error.code),
      'unavailable' => NetworkException(msg),
      _ => AuthException(msg, code: error.code, cause: error),
    };
  }
}
