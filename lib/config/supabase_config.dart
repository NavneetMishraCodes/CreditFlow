import 'package:supabase_flutter/supabase_flutter.dart';

/// Build-time Supabase configuration.
///
/// Nothing here is committed: the project URL and the publishable (anon) key are
/// injected at build time with `--dart-define` or
/// `--dart-define-from-file=supabase.env.json`. The Google client secret and the
/// Supabase service-role key never belong in the app — the client secret is only
/// used by Supabase to talk to Google, server-side.
class SupabaseConfig {
  SupabaseConfig._();

  /// `https://<project-ref>.supabase.co`
  static const String url = String.fromEnvironment('SUPABASE_URL');

  /// Newer name for the public anon key. `SUPABASE_ANON_KEY` is accepted as a
  /// fallback so either spelling works in a build script.
  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: String.fromEnvironment('SUPABASE_ANON_KEY'),
  );

  /// Deep link the browser is sent back to after Google sign-in.
  ///
  /// The custom scheme is `creditflow`: a URI scheme may only contain letters,
  /// digits, `+`, `-` and `.`, so the Android application id
  /// (`com.navecorp.creditflow`) or the Dart package name can never be used
  /// here directly.
  static const String redirectUrl = 'creditflow://login-callback';

  /// The custom scheme on its own, for platform registration.
  static const String redirectScheme = 'creditflow';

  /// True when a build was given both values.
  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  /// Initialises the Supabase client once. A build without configuration is
  /// still a valid build: the app starts, the welcome screen explains what is
  /// missing, and nothing pretends to be signed in.
  static Future<void> initialize() async {
    if (_initialized || !isConfigured) return;
    await Supabase.initialize(
      url: url,
      publishableKey: publishableKey,
      authOptions: const FlutterAuthClientOptions(
        // PKCE keeps the code verifier on this device, so an intercepted
        // redirect cannot be exchanged for a session by anyone else.
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
  }

  /// The shared client. Only call this when [isConfigured] and
  /// [initialize] have run.
  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'Supabase is not configured. Build with '
        '--dart-define=SUPABASE_URL=... and '
        '--dart-define=SUPABASE_PUBLISHABLE_KEY=...',
      );
    }
    return Supabase.instance.client;
  }
}
