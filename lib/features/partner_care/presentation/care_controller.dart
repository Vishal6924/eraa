import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import '../data/care_calendar_privacy_repository.dart';
import '../domain/care_models.dart';

final careRepositoryProvider = Provider<CareCalendarPrivacyRepository>((ref) {
  return SupabaseCareCalendarPrivacyRepository(
    ref.watch(supabaseClientProvider),
  );
});

final careMessagesProvider = StreamProvider<List<CareMessage>>((ref) {
  final couple = ref.watch(coupleConnectionProvider).valueOrNull;
  if (couple == null || !couple.isConnected) return Stream.value(const []);
  return ref.watch(careRepositoryProvider).watchCareMessages(couple.coupleId);
});

final sharedCalendarEventsProvider = StreamProvider<List<SharedCalendarEvent>>((
  ref,
) {
  final couple = ref.watch(coupleConnectionProvider).valueOrNull;
  if (couple == null || !couple.isConnected) return Stream.value(const []);
  return ref
      .watch(careRepositoryProvider)
      .watchCalendarEvents(couple.coupleId);
});

final myConsentRecordsProvider = StreamProvider<ConsentRecords?>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(careRepositoryProvider).watchConsentRecords(uid);
});
