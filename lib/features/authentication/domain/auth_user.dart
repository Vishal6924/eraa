import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Backend-agnostic authenticated user representation.
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.emailVerified,
    this.displayName,
    this.photoUrl,
    this.providerIds = const [],
  });

  final String uid;
  final String? email;
  final bool emailVerified;
  final String? displayName;
  final String? photoUrl;
  final List<String> providerIds;

  bool get hasPasswordProvider =>
      providerIds.isEmpty || providerIds.contains('email');

  factory AuthUser.fromSupabaseUser(sb.User user) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final name =
        (metadata['display_name'] as String?) ??
        (metadata['full_name'] as String?) ??
        (metadata['name'] as String?);
    final avatar = metadata['avatar_url'] as String?;

    final providers = <String>[];
    final appProvider = user.appMetadata['provider'];
    if (appProvider is String && appProvider.isNotEmpty) {
      providers.add(appProvider);
    }
    final appProviders = user.appMetadata['providers'];
    if (appProviders is List) {
      for (final item in appProviders) {
        if (item is String && item.isNotEmpty && !providers.contains(item)) {
          providers.add(item);
        }
      }
    }

    return AuthUser(
      uid: user.id,
      email: user.email,
      emailVerified: user.emailConfirmedAt != null,
      displayName: name,
      photoUrl: avatar,
      providerIds: providers,
    );
  }
}
