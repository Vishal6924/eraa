import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../authentication/domain/user_profile.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/partner_connection_repository.dart';
import '../data/supabase_partner_connection_repository.dart';
import '../domain/couple_connection.dart';
import '../domain/partner_invitation.dart';

final partnerConnectionRepositoryProvider =
    Provider<PartnerConnectionRepository>((ref) {
      return SupabasePartnerConnectionRepository(
        ref.watch(supabaseClientProvider),
      );
    });

final outgoingPendingInvitationProvider = StreamProvider<PartnerInvitation?>((
  ref,
) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(null);
  return ref
      .watch(partnerConnectionRepositoryProvider)
      .watchOutgoingPendingInvitation(user.uid);
});

final incomingPendingInvitationProvider = StreamProvider<PartnerInvitation?>((
  ref,
) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(null);
  return ref
      .watch(partnerConnectionRepositoryProvider)
      .watchIncomingPendingInvitation(user.uid);
});

final coupleConnectionProvider = StreamProvider<CoupleConnection?>((ref) {
  final profile = ref.watch(currentUserProfileProvider).valueOrNull;
  final coupleId = profile?.coupleId;
  if (coupleId == null || coupleId.isEmpty) {
    return Stream.value(null);
  }
  return ref
      .watch(partnerConnectionRepositoryProvider)
      .watchCoupleConnection(coupleId);
});

final partnerProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final couple = ref.watch(coupleConnectionProvider).valueOrNull;
  if (user == null || couple == null || !couple.isConnected) {
    return Stream.value(null);
  }
  final partnerUid = couple.partnerUidFor(user.uid);
  if (partnerUid == null) return Stream.value(null);
  return ref.watch(userProfileRepositoryProvider).watchUserProfile(partnerUid);
});

class PartnerConnectionActionState {
  const PartnerConnectionActionState({
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
    this.latestCreatedInvitation,
    this.latestClaimedInvitation,
  });

  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;
  final PartnerInvitation? latestCreatedInvitation;
  final PartnerInvitation? latestClaimedInvitation;

  PartnerConnectionActionState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? successMessage,
    PartnerInvitation? latestCreatedInvitation,
    PartnerInvitation? latestClaimedInvitation,
    bool clearCreated = false,
    bool clearClaimed = false,
  }) {
    return PartnerConnectionActionState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      successMessage: successMessage,
      latestCreatedInvitation: clearCreated
          ? null
          : (latestCreatedInvitation ?? this.latestCreatedInvitation),
      latestClaimedInvitation: clearClaimed
          ? null
          : (latestClaimedInvitation ?? this.latestClaimedInvitation),
    );
  }
}

final partnerConnectionControllerProvider =
    StateNotifierProvider<
      PartnerConnectionController,
      PartnerConnectionActionState
    >((ref) {
      return PartnerConnectionController(
        ref.watch(partnerConnectionRepositoryProvider),
      );
    });

class PartnerConnectionController
    extends StateNotifier<PartnerConnectionActionState> {
  PartnerConnectionController(this._repo)
    : super(const PartnerConnectionActionState());

  final PartnerConnectionRepository _repo;

  void clearMessages() {
    state = state.copyWith(errorMessage: null, successMessage: null);
  }

  Future<PartnerInvitation?> createInvitation() async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      final invitation = await _repo.createInvitation();
      state = state.copyWith(
        isLoading: false,
        latestCreatedInvitation: invitation,
        successMessage: 'Invitation code generated.',
      );
      return invitation;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return null;
    }
  }

  Future<PartnerInvitation?> submitInvitationCode(String code) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      final invitation = await _repo.submitInvitationCode(code);
      state = state.copyWith(
        isLoading: false,
        latestClaimedInvitation: invitation,
      );
      return invitation;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return null;
    }
  }

  Future<bool> acceptInvitation(String invitationId) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      await _repo.acceptInvitation(invitationId);
      state = state.copyWith(
        isLoading: false,
        clearClaimed: true,
        clearCreated: true,
        successMessage: 'You are now connected!',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    }
  }

  Future<bool> rejectInvitation(String invitationId) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      await _repo.rejectInvitation(invitationId);
      state = state.copyWith(
        isLoading: false,
        clearClaimed: true,
        successMessage: 'Invitation declined.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    }
  }

  Future<bool> cancelInvitation(String invitationId) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      await _repo.cancelInvitation(invitationId);
      state = state.copyWith(
        isLoading: false,
        clearCreated: true,
        successMessage: 'Invitation cancelled.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    }
  }

  Future<bool> disconnectPartner() async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      successMessage: null,
    );
    try {
      await _repo.disconnectPartner();
      state = state.copyWith(
        isLoading: false,
        clearCreated: true,
        clearClaimed: true,
        successMessage: 'Partner disconnected.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    }
  }
}
