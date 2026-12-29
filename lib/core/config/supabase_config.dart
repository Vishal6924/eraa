import '../errors/app_exception.dart';

/// Environment-driven Supabase configuration.
/// Credentials are supplied at build/run time via `--dart-define` or
/// `--dart-define-from-file`, never hardcoded in source control.
class SupabaseConfig {
  const SupabaseConfig({required this.url, required this.publishableKey});

  final String url;
  final String publishableKey;

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envPublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Loads and validates [SupabaseConfig] from compile-time environment defines.
  factory SupabaseConfig.fromEnvironment({
    String? overrideUrl,
    String? overridePublishableKey,
  }) {
    final resolvedUrl = (overrideUrl ?? _envUrl).trim();
    final resolvedKey = (overridePublishableKey ?? _envPublishableKey).trim();

    if (resolvedUrl.isEmpty) {
      throw const ValidationException(
        'Missing SUPABASE_URL. Pass --dart-define=SUPABASE_URL=... or --dart-define-from-file=.env.json.',
        code: 'missing-supabase-url',
      );
    }

    final parsed = Uri.tryParse(resolvedUrl);
    if (parsed == null ||
        !parsed.hasScheme ||
        (parsed.scheme != 'https' && parsed.scheme != 'http') ||
        parsed.host.isEmpty) {
      throw const ValidationException(
        'Invalid SUPABASE_URL format.',
        code: 'invalid-supabase-url',
      );
    }

    if (resolvedKey.isEmpty) {
      throw const ValidationException(
        'Missing SUPABASE_PUBLISHABLE_KEY. Pass --dart-define=SUPABASE_PUBLISHABLE_KEY=... or --dart-define-from-file=.env.json.',
        code: 'missing-supabase-publishable-key',
      );
    }

    return SupabaseConfig(url: resolvedUrl, publishableKey: resolvedKey);
  }
}
