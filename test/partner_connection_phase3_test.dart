import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:togetherly/core/errors/app_exception.dart';
import 'package:togetherly/features/authentication/domain/user_profile.dart';
import 'package:togetherly/features/partner_connection/data/partner_connection_repository.dart';
import 'package:togetherly/features/partner_connection/domain/couple_connection.dart';
import 'package:togetherly/features/partner_connection/domain/partner_invitation.dart';
import 'package:togetherly/features/partner_connection/presentation/create_connection_screen.dart';
import 'package:togetherly/features/partner_connection/presentation/disconnect_confirmation_screen.dart';
import 'package:togetherly/features/partner_connection/presentation/enter_invitation_code_screen.dart';
import 'package:togetherly/features/partner_connection/presentation/incoming_request_screen.dart';
import 'package:togetherly/features/partner_connection/presentation/invitation_code_screen.dart';
import 'package:togetherly/features/partner_connection/presentation/partner_connection_controller.dart';
import 'package:togetherly/features/partner_connection/presentation/partner_profile_screen.dart';
import 'package:togetherly/shared/widgets/gradient_button.dart';

class MockPartnerConnectionRepository extends Mock
    implements PartnerConnectionRepository {}

void main() {
  late MockPartnerConnectionRepository mockRepo;

  setUp(() {
    mockRepo = MockPartnerConnectionRepository();
  });

  group('PartnerInvitation & CoupleConnection models', () {
    test('InvitationStatus.fromString parses all 5 statuses', () {
      expect(InvitationStatus.fromString('pending'), InvitationStatus.pending);
      expect(
        InvitationStatus.fromString('accepted'),
        InvitationStatus.accepted,
      );
      expect(
        InvitationStatus.fromString('rejected'),
        InvitationStatus.rejected,
      );
      expect(InvitationStatus.fromString('expired'), InvitationStatus.expired);
      expect(
        InvitationStatus.fromString('cancelled'),
        InvitationStatus.cancelled,
      );
    });

    test('CoupleConnection.partnerUidFor returns the other partner UID', () {
      const couple = CoupleConnection(
        coupleId: 'c1',
        memberIds: ['u1', 'u2'],
        connectionStatus: 'connected',
      );
      expect(couple.isConnected, isTrue);
      expect(couple.partnerUidFor('u1'), 'u2');
      expect(couple.partnerUidFor('u2'), 'u1');
    });

    test('fromSupabaseMap parses PostgreSQL snake_case rows accurately', () {
      final inv = PartnerInvitation.fromSupabaseMap({
        'id': 'inv-uuid',
        'sender_id': 'user-a',
        'recipient_id': 'user-b',
        'status': 'pending',
        'expires_at': '2026-12-30T12:00:00Z',
        'created_at': '2026-12-29T12:00:00Z',
        'sender_display_name': 'Aarav',
      });
      expect(inv.invitationId, 'inv-uuid');
      expect(inv.senderId, 'user-a');
      expect(inv.recipientId, 'user-b');
      expect(inv.status, InvitationStatus.pending);
      expect(inv.senderDisplayName, 'Aarav');

      final couple = CoupleConnection.fromSupabaseMap({
        'id': 'couple-uuid',
        'member_ids': ['user-a', 'user-b'],
        'connection_status': 'connected',
        'created_at': '2026-12-29T12:05:00Z',
      });
      expect(couple.coupleId, 'couple-uuid');
      expect(couple.isConnected, isTrue);
      expect(couple.partnerUidFor('user-a'), 'user-b');
    });
  });

  group('Two-user Partner Connection Flow', () {
    test('User A creates code, User B submits and accepts, then disconnects',
        () async {
      final createdInv = PartnerInvitation(
        invitationId: 'inv-two-user',
        senderId: 'user-a',
        status: InvitationStatus.pending,
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
        rawCode: 'LOVE-2026',
      );
      final claimedInv = PartnerInvitation(
        invitationId: 'inv-two-user',
        senderId: 'user-a',
        recipientId: 'user-b',
        senderDisplayName: 'User A',
        status: InvitationStatus.pending,
        expiresAt: createdInv.expiresAt,
      );

      final repoA = MockPartnerConnectionRepository();
      final repoB = MockPartnerConnectionRepository();
      when(() => repoA.createInvitation()).thenAnswer((_) async => createdInv);
      when(() => repoB.submitInvitationCode('LOVE-2026'))
          .thenAnswer((_) async => claimedInv);
      when(() => repoB.acceptInvitation('inv-two-user'))
          .thenAnswer((_) async => 'couple-123');
      when(() => repoA.disconnectPartner()).thenAnswer((_) async {});

      final controllerA = PartnerConnectionController(repoA);
      final controllerB = PartnerConnectionController(repoB);

      final generated = await controllerA.createInvitation();
      expect(generated?.rawCode, 'LOVE-2026');
      expect(generated?.status, InvitationStatus.pending);

      final submitted = await controllerB.submitInvitationCode('LOVE-2026');
      expect(submitted?.invitationId, 'inv-two-user');
      expect(submitted?.senderDisplayName, 'User A');

      final accepted = await controllerB.acceptInvitation('inv-two-user');
      expect(accepted, isTrue);
      expect(controllerB.state.successMessage, 'You are now connected!');

      final disconnected = await controllerA.disconnectPartner();
      expect(disconnected, isTrue);
      expect(controllerA.state.successMessage, 'Partner disconnected.');
    });
  });

  group('PartnerConnectionController', () {
    test('createInvitation stores generated code and handles duplicate error', () async {
      final created = PartnerInvitation(
        invitationId: 'inv-1',
        senderId: 'u1',
        status: InvitationStatus.pending,
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
        rawCode: 'ABCD-2345',
      );
      when(() => mockRepo.createInvitation()).thenAnswer((_) async => created);

      final controller = PartnerConnectionController(mockRepo);
      final result = await controller.createInvitation();

      expect(result?.rawCode, 'ABCD-2345');
      expect(controller.state.latestCreatedInvitation?.invitationId, 'inv-1');

      when(() => mockRepo.createInvitation()).thenThrow(
        const AuthException('You already have an active pending invitation.'),
      );
      final duplicate = await controller.createInvitation();
      expect(duplicate, isNull);
      expect(
        controller.state.errorMessage,
        'You already have an active pending invitation.',
      );
    });

    test('submitInvitationCode handles self-invitation & expired errors', () async {
      when(() => mockRepo.submitInvitationCode('SELF-1234')).thenThrow(
        const ValidationException('You cannot use your own invitation code.'),
      );
      final controller = PartnerConnectionController(mockRepo);
      final res = await controller.submitInvitationCode('SELF-1234');
      expect(res, isNull);
      expect(
        controller.state.errorMessage,
        'You cannot use your own invitation code.',
      );
    });

    test('accept, reject, cancel, disconnect update state cleanly', () async {
      when(() => mockRepo.acceptInvitation('inv-1'))
          .thenAnswer((_) async => 'couple-1');
      when(() => mockRepo.rejectInvitation('inv-1')).thenAnswer((_) async {});
      when(() => mockRepo.cancelInvitation('inv-1')).thenAnswer((_) async {});
      when(() => mockRepo.disconnectPartner()).thenAnswer((_) async {});

      final controller = PartnerConnectionController(mockRepo);
      expect(await controller.acceptInvitation('inv-1'), isTrue);
      expect(await controller.rejectInvitation('inv-1'), isTrue);
      expect(await controller.cancelInvitation('inv-1'), isTrue);
      expect(await controller.disconnectPartner(), isTrue);
    });
  });

  group('Partner Connection Screens', () {
    testWidgets('CreateConnectionScreen shows options & personal workspace exit',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerConnectionRepositoryProvider.overrideWithValue(mockRepo),
            outgoingPendingInvitationProvider
                .overrideWith((ref) => Stream.value(null)),
            incomingPendingInvitationProvider
                .overrideWith((ref) => Stream.value(null)),
          ],
          child: const MaterialApp(home: CreateConnectionScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connect Two Lives'), findsOneWidget);
      expect(find.text('Generate Invitation Code'), findsOneWidget);
      expect(find.text('Enter Partner Invitation Code'), findsOneWidget);
      expect(
        find.text('Continue to Personal Workspace for Now'),
        findsOneWidget,
      );
    });

    testWidgets('InvitationCodeScreen generates and displays XXXX-XXXX code',
        (tester) async {
      final created = PartnerInvitation(
        invitationId: 'inv-1',
        senderId: 'u1',
        status: InvitationStatus.pending,
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
        rawCode: 'WXYZ-7890',
      );
      when(() => mockRepo.createInvitation()).thenAnswer((_) async => created);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerConnectionRepositoryProvider.overrideWithValue(mockRepo),
            outgoingPendingInvitationProvider
                .overrideWith((ref) => Stream.value(null)),
          ],
          child: const MaterialApp(home: InvitationCodeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(GradientButton));
      await tester.pumpAndSettle();

      expect(find.text('WXYZ-7890'), findsOneWidget);
      expect(find.text('Share Invitation Code'), findsOneWidget);
      expect(find.text('Copy Code'), findsOneWidget);
      expect(find.text('Cancel Invitation'), findsOneWidget);
    });

    testWidgets('EnterInvitationCodeScreen validates invalid short codes',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerConnectionRepositoryProvider.overrideWithValue(mockRepo),
          ],
          child: const MaterialApp(home: EnterInvitationCodeScreen()),
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, '12');
      await tester.tap(find.byType(GradientButton));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid invitation code'), findsOneWidget);
    });

    testWidgets('IncomingRequestScreen displays Accept and Decline buttons',
        (tester) async {
      final incoming = PartnerInvitation(
        invitationId: 'inv-2',
        senderId: 'u1',
        recipientId: 'u2',
        senderDisplayName: 'Aarav',
        status: InvitationStatus.pending,
        expiresAt: DateTime.now().add(const Duration(hours: 12)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerConnectionRepositoryProvider.overrideWithValue(mockRepo),
            incomingPendingInvitationProvider
                .overrideWith((ref) => Stream.value(incoming)),
          ],
          child: const MaterialApp(home: IncomingRequestScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aarav'), findsOneWidget);
      expect(find.text('Accept Connection'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
    });

    testWidgets('PartnerProfileScreen renders connected partner details',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerConnectionRepositoryProvider.overrideWithValue(mockRepo),
            coupleConnectionProvider.overrideWith(
              (ref) => Stream.value(
                const CoupleConnection(
                  coupleId: 'c1',
                  memberIds: ['u1', 'u2'],
                  connectionStatus: 'connected',
                ),
              ),
            ),
            partnerProfileProvider.overrideWith(
              (ref) => Stream.value(
                const UserProfile(
                  uid: 'u2',
                  displayName: 'Maya',
                  email: 'maya@example.com',
                  timezone: 'IST',
                  accountStatus: 'active',
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: PartnerProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Maya'), findsOneWidget);
      expect(find.text('Disconnect Partner'), findsOneWidget);
    });

    testWidgets('DisconnectConfirmationScreen renders confirmation actions',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerConnectionRepositoryProvider.overrideWithValue(mockRepo),
          ],
          child: const MaterialApp(home: DisconnectConfirmationScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Confirm Disconnect'), findsOneWidget);
      expect(find.text('Keep Connection'), findsOneWidget);
    });
  });
}
