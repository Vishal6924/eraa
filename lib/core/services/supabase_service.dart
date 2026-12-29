import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Initializes the Supabase Flutter SDK with PKCE auth flow.
abstract final class SupabaseService {
  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static Future<SupabaseClient> initialize({SupabaseConfig? config}) async {
    if (_initialized) {
      return Supabase.instance.client;
    }

    final resolved = config ?? SupabaseConfig.fromEnvironment();
    await Supabase.initialize(
      url: resolved.url,
      publishableKey: resolved.publishableKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
    return Supabase.instance.client;
  }

  static SupabaseClient get client => Supabase.instance.client;
}
