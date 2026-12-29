import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:togetherly/features/alarms/data/alarms_repository.dart';
import 'package:togetherly/features/alarms/domain/smart_alarm.dart';
import 'package:togetherly/features/authentication/domain/auth_user.dart';
import 'package:togetherly/features/authentication/domain/user_profile.dart';
import 'package:togetherly/features/authentication/presentation/auth_controller.dart';
import 'package:togetherly/features/location/data/location_repository.dart';
import 'package:togetherly/features/location/domain/location_models.dart';
import 'package:togetherly/features/location/presentation/camera_assistance_screen.dart';
import 'package:togetherly/features/location/presentation/location_controller.dart';
import 'package:togetherly/features/partner_care/data/care_calendar_privacy_repository.dart';
import 'package:togetherly/features/partner_care/domain/care_models.dart';
import 'package:togetherly/features/partner_care/presentation/care_controller.dart';
import 'package:togetherly/features/partner_connection/domain/couple_connection.dart';
import 'package:togetherly/features/partner_connection/presentation/partner_connection_controller.dart';
import 'package:togetherly/features/routines/data/routines_repository.dart';
import 'package:togetherly/features/routines/domain/routine.dart';
import 'package:togetherly/features/routines/presentation/routines_controller.dart';
import 'package:togetherly/features/routines/presentation/routines_screen.dart';
import 'package:togetherly/features/settings/presentation/privacy_controls_screen.dart';

class _MockRoutinesRepo extends Mock implements RoutinesRepository {}

class _MockAlarmsRepo extends Mock implements AlarmsRepository {}

class _MockLocationRepo extends Mock implements LocationRepository {}

class _MockCareRepo extends Mock implements CareCalendarPrivacyRepository {}

void main() {
  group('Routines & Alarms Domain Logic', () {
    test('computeDailyCompletionPercent calculates scheduled completion rate',
        () {
      const routines = [
        PersonalRoutine(
          id: 'r1',
          userId: 'u1',
          title: 'Wake Up',
          description: '',
          category: 'Wake Up',
          scheduledTime: '06:30',
          repeatDays: [1, 2, 3, 4, 5, 6, 7],
          isShared: true,
          isEnabled: true,
          reminderEnabled: true,
        ),
        PersonalRoutine(
          id: 'r2',
          userId: 'u1',
          title: 'Exercise',
          description: '',
          category: 'Exercise',
          scheduledTime: '07:00',
          repeatDays: [1, 2, 3, 4, 5, 6, 7],
          isShared: true,
          isEnabled: true,
          reminderEnabled: true,
        ),
      ];
      const completions = [
        RoutineCompletion(
          id: 'c1',
          routineId: 'r1',
          userId: 'u1',
          completedDate: '2026-12-29',
          status: RoutineCompletionStatus.completed,
        ),
      ];

      expect(
        computeDailyCompletionPercent(
          routines: routines,
          completions: completions,
          dateKey: '2026-12-29',
          weekday: 2,
        ),
        50,
      );
    });

    test('SmartAlarm.fromSupabaseMap parses alarm fields cleanly', () {
      final alarm = SmartAlarm.fromSupabaseMap({
        'id': 'a1',
        'user_id': 'u1',
        'title': 'Morning Walk',
        'alarm_time': '06:45',
        'repeat_days': [1, 3, 5],
        'sound_name': 'gentle_chime',
        'vibration': true,
        'is_enabled': true,
      });
      expect(alarm.hour, 6);
      expect(alarm.minute, 45);
      expect(alarm.notificationId, greaterThanOrEqualTo(0));
    });
  });

  group('Location, Camera Consent & Privacy Models', () {
    test('LocationSharingSession.isActiveNow respects expiration', () {
      final active = LocationSharingSession(
        userId: 'u1',
        isSharing: true,
        sharingMode: 'temporary',
        historyEnabled: false,
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
      final expired = LocationSharingSession(
        userId: 'u1',
        isSharing: true,
        sharingMode: 'temporary',
        historyEnabled: false,
        expiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      expect(active.isActiveNow, isTrue);
      expect(expired.isActiveNow, isFalse);
    });

    test('LocationUpdatePoint.isStale marks old points as stale', () {
      final stale = LocationUpdatePoint(
        id: 'l1',
        userId: 'u1',
        latitude: 28.6,
        longitude: 77.2,
        recordedAt: DateTime.now().subtract(const Duration(minutes: 20)),
      );
      expect(stale.isStale, isTrue);
    });
  });

  group('Feature Widget Tests', () {
    testWidgets('RoutinesScreen displays progress and routines', (tester) async {
      final routinesRepo = _MockRoutinesRepo();
      final alarmsRepo = _MockAlarmsRepo();
      when(() => routinesRepo.watchMyRoutines('u1')).thenAnswer(
        (_) => Stream.value(const [
          PersonalRoutine(
            id: 'r1',
            userId: 'u1',
            title: 'Drink Water',
            description: 'Morning hydration',
            category: 'Water',
            scheduledTime: '08:00',
            repeatDays: [1, 2, 3, 4, 5, 6, 7],
            isShared: true,
            isEnabled: true,
            reminderEnabled: true,
          ),
        ]),
      );
      when(() => routinesRepo.watchUserCompletions('u1'))
          .thenAnswer((_) => Stream.value(const []));
      when(() => routinesRepo.watchSharingSettings('u1'))
          .thenAnswer((_) => Stream.value(null));
      when(() => alarmsRepo.watchMyAlarms('u1'))
          .thenAnswer((_) => Stream.value(const []));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => Stream.value(
                const AuthUser(
                  uid: 'u1',
                  email: 'u1@example.com',
                  emailVerified: true,
                ),
              ),
            ),
            partnerProfileProvider.overrideWith((ref) => Stream.value(null)),
            routinesRepositoryProvider.overrideWithValue(routinesRepo),
            alarmsRepositoryProvider.overrideWithValue(alarmsRepo),
          ],
          child: const MaterialApp(home: RoutinesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Today’s Progress'), findsOneWidget);
      expect(find.text('Drink Water'), findsOneWidget);
    });

    testWidgets(
        'CameraAssistanceScreen requires explicit Accept/Decline for incoming request',
        (tester) async {
      final locRepo = _MockLocationRepo();
      when(() => locRepo.watchCameraSessions('c1')).thenAnswer(
        (_) => Stream.value([
          CameraSession(
            id: 'cs1',
            coupleId: 'c1',
            requesterId: 'u1',
            targetUserId: 'u2',
            status: 'requested',
            createdAt: DateTime.now(),
          ),
        ]),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => Stream.value(
                const AuthUser(
                  uid: 'u2',
                  email: 'u2@example.com',
                  emailVerified: true,
                ),
              ),
            ),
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
                  uid: 'u1',
                  displayName: 'Aarav',
                  email: 'a@example.com',
                  timezone: 'IST',
                  accountStatus: 'active',
                ),
              ),
            ),
            locationRepositoryProvider.overrideWithValue(locRepo),
          ],
          child: const MaterialApp(home: CameraAssistanceScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Incoming Camera Assistance Request'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
    });

    testWidgets('PrivacyControlsScreen shows independent consent toggles',
        (tester) async {
      final careRepo = _MockCareRepo();
      when(() => careRepo.watchConsentRecords('u1')).thenAnswer(
        (_) => Stream.value(const ConsentRecords(userId: 'u1')),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (ref) => Stream.value(
                const AuthUser(
                  uid: 'u1',
                  email: 'u1@example.com',
                  emailVerified: true,
                ),
              ),
            ),
            coupleConnectionProvider.overrideWith((ref) => Stream.value(null)),
            careRepositoryProvider.overrideWithValue(careRepo),
          ],
          child: const MaterialApp(home: PrivacyControlsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Share Routines'), findsOneWidget);
      expect(find.text('Share Location'), findsOneWidget);
      expect(find.text('Receive Phone-Ring Requests'), findsOneWidget);
      expect(find.text('Allow Camera Assistance Requests'), findsOneWidget);
    });
  });
}
