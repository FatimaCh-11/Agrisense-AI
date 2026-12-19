import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import '../offline/local_cache.dart';

final authRepositoryProvider =
    Provider<AuthRepository>((ref) => AuthRepository());
final currentUserProvider = StreamProvider<AppUser?>(
    (ref) => ref.watch(authRepositoryProvider).userChanges());

class AuthRepository {
  AuthRepository({this.isConfigured = true});
  final bool isConfigured;
  SupabaseClient? get _client => isConfigured ? Supabase.instance.client : null;
  AppUser? _profileCache;
  AppUser? get rawUser =>
      _profileCache ?? _fromSession(_client?.auth.currentUser);

  AppUser? _fromSession(User? user) {
    if (user == null) return null;
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    return AppUser(
      id: user.id,
      email: user.email ?? '',
      name: metadata['full_name'] as String? ??
          user.email?.split('@').first ??
          'Farmer',
      // Roles are loaded from the protected profiles table, never trusted from user-editable metadata.
      role: UserRole.farmer,
    );
  }

  Future<AppUser?> _loadProfile(User? user) async {
    if (user == null) {
      _profileCache = null;
      return null;
    }
    var appUser = _fromSession(user);
    final client = _client;
    if (client != null) {
      try {
        final profile = await client
            .from('profiles')
            .select('full_name, role')
            .eq('id', user.id)
            .maybeSingle();
        if (profile != null) {
          appUser = AppUser(
            id: user.id,
            email: user.email ?? '',
            name: (profile['full_name'] as String?)?.trim().isNotEmpty == true
                ? profile['full_name'] as String
                : appUser!.name,
            role: UserRoleLabel.parse(profile['role']),
          );
        }
      } catch (_) {
        // The router keeps the user in the farmer area if the profile cannot be read.
      }
    }
    _profileCache = appUser;
    return appUser;
  }

  Stream<AppUser?> userChanges() async* {
    yield await _loadProfile(_client?.auth.currentUser);
    final client = _client;
    if (client != null) {
      await for (final event in client.auth.onAuthStateChange) {
        yield await _loadProfile(event.session?.user);
      }
    }
  }

  Future<void> signIn(String email, String password) async {
    final client = _client;
    if (client == null) {
      throw const AuthException(
          'Add SUPABASE_URL and SUPABASE_ANON_KEY to connect your project.');
    }
    final response = await client.auth
        .signInWithPassword(email: email.trim(), password: password);
    await _loadProfile(response.user);
    try {
      await client.rpc('record_login');
    } catch (_) {
      /* Login succeeds even if audit telemetry is briefly unavailable. */
    }
  }

  Future<bool> signUp({
    required String fullName,
    required String email,
    required String password,
    required String languageCode,
  }) async {
    final client = _client;
    if (client == null) {
      throw const AuthException(
          'Add SUPABASE_URL and SUPABASE_ANON_KEY to connect your project.');
    }
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'preferred_language': languageCode == 'ur' ? 'ur' : 'en',
      },
    );
    if (response.session != null) await _loadProfile(response.user);
    return response.session != null;
  }

  Future<void> signOut() async {
    final userId = _client?.auth.currentUser?.id;
    if (userId != null) await LocalCache.instance.clearUser(userId);
    await _client?.auth.signOut();
    _profileCache = null;
  }
}

Future<void> savePreferredLanguage(String languageCode) async {
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || (languageCode != 'en' && languageCode != 'ur')) return;
    await client
        .from('profiles')
        .update({'preferred_language': languageCode}).eq('id', user.id);
  } catch (_) {
    // Language remains available locally if the profile update cannot be reached.
  }
}
