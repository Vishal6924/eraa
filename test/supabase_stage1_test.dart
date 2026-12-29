import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:togetherly/core/config/supabase_config.dart';
import 'package:togetherly/core/errors/app_exception.dart';

void main() {
  group('Stage 1: SupabaseConfig publishableKey validation', () {
    test('throws ValidationException when SUPABASE_URL is missing', () {
      expect(
        () => SupabaseConfig.fromEnvironment(
          overrideUrl: '',
          overridePublishableKey: 'sb_publishable_test',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('throws ValidationException when SUPABASE_URL is invalid', () {
      expect(
        () => SupabaseConfig.fromEnvironment(
          overrideUrl: 'not-a-valid-url',
          overridePublishableKey: 'sb_publishable_test',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('throws ValidationException when SUPABASE_PUBLISHABLE_KEY is missing',
        () {
      expect(
        () => SupabaseConfig.fromEnvironment(
          overrideUrl: 'https://demo.supabase.co',
          overridePublishableKey: '   ',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('returns trimmed SupabaseConfig when valid credentials are provided',
        () {
      final config = SupabaseConfig.fromEnvironment(
        overrideUrl: ' https://demo.supabase.co ',
        overridePublishableKey: ' sb_publishable_123456 ',
      );
      expect(config.url, 'https://demo.supabase.co');
      expect(config.publishableKey, 'sb_publishable_123456');
    });

    test('uses consistent SUPABASE_PUBLISHABLE_KEY naming without anonKey', () {
      final configSource = File(
        'lib/core/config/supabase_config.dart',
      ).readAsStringSync();
      final envExample = File('.env.example').readAsStringSync();

      expect(configSource.contains('SUPABASE_PUBLISHABLE_KEY'), isTrue);
      expect(configSource.contains('SUPABASE_ANON_KEY'), isFalse);
      expect(envExample.contains('SUPABASE_PUBLISHABLE_KEY'), isTrue);
      expect(envExample.contains('SUPABASE_ANON_KEY'), isFalse);
    });
  });

  group('Stage 1: PostgreSQL Migration Security & Integrity', () {
    late String schemaSql;
    late String rpcSql;

    setUpAll(() {
      schemaSql = File(
        'supabase/migrations/202612290001_initial_schema_and_rls.sql',
      ).readAsStringSync();
      rpcSql = File(
        'supabase/migrations/202612290002_partner_connection_rpcs.sql',
      ).readAsStringSync();
    });

    test('revokes PUBLIC and anon EXECUTE on all sensitive RPCs', () {
      const userRpcs = [
        'create_partner_invitation()',
        'submit_invitation_code(text)',
        'accept_partner_invitation(uuid)',
        'reject_partner_invitation(uuid)',
        'cancel_partner_invitation(uuid)',
        'disconnect_partner()',
      ];

      for (final fn in userRpcs) {
        expect(
          rpcSql.contains('revoke all on function public.$fn from public, anon'),
          isTrue,
          reason: 'Expected revoke from public, anon on $fn',
        );
        expect(
          rpcSql.contains('grant execute on function public.$fn to authenticated'),
          isTrue,
          reason: 'Expected grant to authenticated on $fn',
        );
      }

      expect(
        rpcSql.contains(
          'revoke all on function public.expire_pending_invitations() from public, anon, authenticated',
        ),
        isTrue,
      );
      expect(
        rpcSql.contains(
          'grant execute on function public.expire_pending_invitations() to service_role',
        ),
        isTrue,
      );
    });

    test('all SECURITY DEFINER functions declare explicit search_path', () {
      final combined = '$schemaSql\n$rpcSql';
      final definerMatches = RegExp(
        r'security definer\s+set search_path\s*=',
        caseSensitive: false,
      ).allMatches(combined).length;
      final totalDefiner = RegExp(
        r'security definer',
        caseSensitive: false,
      ).allMatches(combined).length;

      expect(definerMatches, equals(totalDefiner));
      expect(totalDefiner, greaterThanOrEqualTo(9));
    });

    test('removes profiles_delete_own and protects privileged columns', () {
      expect(schemaSql.contains('create policy "profiles_delete_own"'), isFalse);
      expect(schemaSql.contains('drop policy if exists "profiles_delete_own"'), isTrue);
      expect(schemaSql.contains('protect_profile_privileged_columns'), isTrue);
    });

    test('enforces exclusive active couple membership & single pending invite', () {
      expect(schemaSql.contains('ensure_exclusive_active_couple'), isTrue);
      expect(schemaSql.contains('idx_invitations_sender_pending_unique'), isTrue);
    });

    test('implements invitation_attempts rate-limiting with cooldown reset', () {
      expect(schemaSql.contains('create table if not exists public.invitation_attempts'), isTrue);
      expect(schemaSql.contains('alter table public.invitation_attempts enable row level security'), isTrue);
      expect(rpcSql.contains('rate_limited'), isTrue);
      expect(rpcSql.contains('v_next_count >= 5'), isTrue);
      expect(
        rpcSql.contains('v_attempt.locked_until <= now()'),
        isTrue,
        reason: 'Expired cooldown must reset failed_count and locked_until before next attempt',
      );
      expect(rpcSql.contains('v_attempt.failed_count := 0;'), isTrue);
    });

    test('expired status updates in submit & accept return without rollback exception', () {
      // Ensure neither submit_invitation_code nor accept_partner_invitation
      // updates status = 'expired' immediately before raising an exception.
      final badPattern = RegExp(
        r"update public\.partner_invitations set status = 'expired'[^;]*;\s*raise exception",
        caseSensitive: false,
      );
      expect(badPattern.hasMatch(rpcSql), isFalse);
      expect(rpcSql.contains("'code', 'expired'"), isTrue);
    });
  });
}
