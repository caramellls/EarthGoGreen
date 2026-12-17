import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Server-side (Web application) OAuth client ID. Google only issues an ID
/// token when the app asks for a Web client, not an Android client.
const String googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue: '295525966709-qcfcu0v4h59rass9eptdapl3g9s8ah6g.apps.googleusercontent.com',
);

class GoogleSignInResult {
  const GoogleSignInResult({
    required this.idToken,
    required this.email,
    required this.name,
  });

  final String idToken;
  final String email;
  final String name;
}

/// Returned by the backend when the Google account has no EarthGoGreen user
/// yet. The app must collect a password before the account is created.
class GoogleSignUpPrompt {
  const GoogleSignUpPrompt({
    required this.signupToken,
    required this.email,
    required this.name,
  });

  final String signupToken;
  final String email;
  final String name;
}

class GoogleAuthException implements Exception {
  const GoogleAuthException(this.code, {this.detail});

  /// L10n key describing the failure.
  final String code;
  final String? detail;
}

class GoogleAuth {
  GoogleAuth._();

  static Future<void>? _initialization;

  static Future<void> _ensureInitialized() {
    final existing = _initialization;
    if (existing != null) return existing;
    final future = GoogleSignIn.instance.initialize(
      serverClientId: googleServerClientId,
    );
    _initialization = future;
    // A failed initialization must be retryable; the plugin locks itself to a
    // single successful initialize call.
    future.catchError((Object _) {
      if (identical(_initialization, future)) _initialization = null;
    });
    return future;
  }

  /// Opens the Google account picker. Returns null when the user cancels.
  static Future<GoogleSignInResult?> signIn() async {
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const GoogleAuthException('googleUnsupported');
    }
    try {
      await _ensureInitialized();
    } catch (error) {
      debugPrint('GoogleSignIn.initialize error: $error');
      throw GoogleAuthException('googleClientConfig', detail: '$error');
    }

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (error) {
      debugPrint(
        'GoogleSignIn.authenticate ${error.code}: ${error.description}',
      );
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
          error.code == GoogleSignInExceptionCode.providerConfigurationError ||
          _looksLikeClientConfig(error.description)) {
        throw GoogleAuthException(
          'googleClientConfig',
          detail: error.description,
        );
      }
      throw GoogleAuthException('googleFailed', detail: error.description);
    } catch (error) {
      debugPrint('GoogleSignIn.authenticate error: $error');
      throw GoogleAuthException('googleFailed', detail: '$error');
    }

    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const GoogleAuthException('googleNoToken');
    }
    return GoogleSignInResult(
      idToken: idToken,
      email: account.email,
      name: account.displayName ?? '',
    );
  }

  static Future<void> signOut() async {
    await _ensureInitialized();
    await GoogleSignIn.instance.signOut();
  }

  static bool _looksLikeClientConfig(String? description) {
    if (description == null) return false;
    final text = description.toLowerCase();
    return text.contains('developer console') ||
        text.contains('serverclientid') ||
        text.contains('audience') ||
        text.contains('client id');
  }
}
