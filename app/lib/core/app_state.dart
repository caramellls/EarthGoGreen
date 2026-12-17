import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'google_auth.dart';
import 'models.dart';
import 'offline_content.dart';
import 'offline_queue.dart';

class AppState extends ChangeNotifier {
  AppState({ApiClient? api}) : api = api ?? ApiClient() {
    this.api.onTokensRefreshed = _persistTokens;
    this.api.onSessionExpired = handleSessionExpired;
  }

  final ApiClient api;

  /// Token akses & refresh disimpan di Android Keystore / iOS Keychain,
  /// bukan di SharedPreferences biasa.
  static const _secure = FlutterSecureStorage();
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  SharedPreferences? _prefs;
  UserModel? user;
  bool booting = true;
  String language = 'id';
  ThemeMode themeMode = ThemeMode.system;
  bool? online;
  int dataVersion = 0;

  bool get isLoggedIn => user != null && api.accessToken != null;
  bool get isDark => themeMode == ThemeMode.dark;

  /// Called by the connectivity watcher; kept public so widgets never have to
  /// call [notifyListeners] themselves.
  void setOnline(bool? value) {
    if (online == value) return;
    online = value;
    notifyListeners();
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final savedLanguage = _prefs?.getString('language');
    language =
        savedLanguage ??
        (PlatformDispatcher.instance.locale.languageCode == 'en' ? 'en' : 'id');
    api.language = language;
    themeMode = switch (_prefs?.getString('theme_mode')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final access = await _readSecure(_accessKey);
    final refresh = await _readSecure(_refreshKey);
    if (access != null && refresh != null) {
      api.setTokens(access, refresh);
      final cached = _cachedUser();
      try {
        final payload = await api.getJson('/api/v1/auth/me');
        user = UserModel.fromJson(payload);
        await _persistUser(user);
      } on ApiException catch (error) {
        if (error.isNetwork && cached != null) {
          user = cached;
        } else {
          await _clearSession(keepPreferences: true);
        }
      } catch (_) {
        if (cached != null) {
          user = cached;
        } else {
          await _clearSession(keepPreferences: true);
        }
      }
    }

    unawaited(OfflineContent.instance.ensureLoaded().catchError((_) {}));
    unawaited(OfflineScanQueue.instance.load());
    booting = false;
    notifyListeners();
  }

  UserModel? _cachedUser() {
    final raw = _prefs?.getString('user');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return UserModel.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  Future<void> login(String email, String password) async {
    final payload = await api.postJson(
      '/api/v1/auth/login',
      body: {'email': email.trim(), 'password': password},
      auth: false,
    );
    await _acceptAuth(payload);
  }

  Future<void> register(String name, String email, String password) async {
    final payload = await api.postJson(
      '/api/v1/auth/register',
      body: {'name': name.trim(), 'email': email.trim(), 'password': password},
      auth: false,
    );
    await _acceptAuth(payload);
  }

  /// Signs in with a Google ID token. Returns a prompt when the Google account
  /// has no user yet; the caller then collects a password and calls
  /// [completeGoogleSignUp]. Returns null when the session is already active.
  Future<GoogleSignUpPrompt?> signInWithGoogle(String idToken) async {
    final payload = await api.postJson(
      '/api/v1/auth/google',
      body: {'id_token': idToken},
      auth: false,
    );
    if (payload['status'] == 'signup_required') {
      final token = payload['signup_token']?.toString() ?? '';
      final email = payload['email']?.toString() ?? '';
      if (token.isEmpty || email.isEmpty) {
        throw const ApiException(
          500,
          'GOOGLE_SIGNUP',
          'Respons pendaftaran Google tidak valid.',
        );
      }
      return GoogleSignUpPrompt(
        signupToken: token,
        email: email,
        name: payload['name']?.toString() ?? '',
      );
    }
    await _acceptAuth(payload);
    return null;
  }

  Future<void> completeGoogleSignUp({
    required String signupToken,
    required String name,
    required String password,
  }) async {
    final payload = await api.postJson(
      '/api/v1/auth/google/complete',
      body: {
        'signup_token': signupToken,
        'name': name.trim(),
        'password': password,
      },
      auth: false,
    );
    await _acceptAuth(payload);
  }

  Future<void> _acceptAuth(Map<String, dynamic> payload) async {
    final access = payload['access_token']?.toString();
    final refresh = payload['refresh_token']?.toString();
    final userJson = payload['user'];
    if (access == null || refresh == null || userJson is! Map) {
      throw const ApiException(
        500,
        'AUTH_RESPONSE',
        'Respons autentikasi tidak valid.',
      );
    }
    api.setTokens(access, refresh);
    user = UserModel.fromJson(Map<String, dynamic>.from(userJson));
    await _persistTokens(access, refresh);
    await _persistUser(user);
    dataVersion++;
    notifyListeners();
  }

  Future<String?> _readSecure(String key) async {
    try {
      final stored = await _secure.read(key: key);
      if (stored != null) return stored;
    } catch (_) {
      // Keystore tidak tersedia (mis. test/desktop); lanjut ke migrasi lama.
    }
    // Migrasi sekali dari SharedPreferences versi lama, lalu hapus salinan lama.
    final legacy = _prefs?.getString(key);
    if (legacy != null) {
      await _writeSecure(key, legacy);
      await _prefs?.remove(key);
    }
    return legacy;
  }

  Future<void> _writeSecure(String key, String? value) async {
    try {
      if (value == null) {
        await _secure.delete(key: key);
      } else {
        await _secure.write(key: key, value: value);
      }
    } catch (_) {
      // Biarkan sesi berjalan di memori; jangan pernah menulis token ke prefs biasa.
    }
  }

  Future<void> _persistTokens(String access, String refresh) async {
    await _writeSecure(_accessKey, access);
    await _writeSecure(_refreshKey, refresh);
    await _prefs?.remove('access_token');
    await _prefs?.remove('refresh_token');
  }

  Future<void> _persistUser(UserModel? value) async {
    if (value == null) {
      await _prefs?.remove('user');
      return;
    }
    await _prefs?.setString('user', jsonEncode(value.toJson()));
  }

  Future<void> logout() async {
    final refresh = api.refreshToken;
    try {
      if (refresh != null) {
        await api.postJson(
          '/api/v1/auth/logout',
          body: {'refresh_token': refresh},
          auth: false,
        );
      }
    } catch (_) {
      // Signing out locally must always work, even if the server is offline.
    }
    await _clearSession();
    await _signOutGoogleQuietly();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await api.deleteJson('/api/v1/users/me');
    await _clearSession();
    await _signOutGoogleQuietly();
    notifyListeners();
  }

  Future<void> _signOutGoogleQuietly() async {
    try {
      await GoogleAuth.signOut();
    } catch (_) {
      // Desktop/web have no Google Sign-In plugin; the API session is gone.
    }
  }

  Future<void> handleSessionExpired() async {
    if (user == null) return;
    await _clearSession(keepPreferences: true);
    notifyListeners();
  }

  Future<void> _clearSession({bool keepPreferences = false}) async {
    api.clearTokens();
    user = null;
    await _writeSecure(_accessKey, null);
    await _writeSecure(_refreshKey, null);
    await _prefs?.remove('access_token');
    await _prefs?.remove('refresh_token');
    await _prefs?.remove('user');
  }

  Future<void> refreshUser({bool silent = false}) async {
    if (api.accessToken == null) return;
    try {
      final payload = await api.getJson('/api/v1/auth/me');
      user = UserModel.fromJson(payload);
      await _persistUser(user);
      if (!silent) notifyListeners();
    } catch (_) {
      if (!silent) rethrow;
    }
  }

  void setUser(UserModel value) {
    user = value;
    unawaited(_persistUser(value));
    notifyListeners();
  }

  void setPoints(int balance) {
    final current = user;
    if (current == null) return;
    user = current.copyWith(pointsBalance: balance);
    unawaited(_persistUser(user));
    notifyListeners();
  }

  void recordActivity({int pointsDelta = 0}) {
    final current = user;
    if (current != null && pointsDelta != 0) {
      user = current.copyWith(
        pointsBalance: current.pointsBalance + pointsDelta,
      );
      unawaited(_persistUser(user));
    }
    dataVersion++;
    notifyListeners();
    unawaited(refreshUser(silent: true));
  }

  /// Sends scans saved while offline. Returns how many were accepted.
  Future<OfflineFlushResult> syncOfflineScans() async {
    if (!isLoggedIn) {
      return OfflineFlushResult(
        uploaded: 0,
        points: 0,
        remaining: OfflineScanQueue.instance.count,
        results: const [],
      );
    }
    final result = await OfflineScanQueue.instance.flush(api);
    if (result.uploaded > 0) {
      recordActivity(pointsDelta: result.points);
    }
    return result;
  }

  Future<void> updateName(String name) async {
    final payload = await api.patchJson(
      '/api/v1/users/me',
      body: {'name': name.trim()},
    );
    user = UserModel.fromJson(payload);
    await _persistUser(user);
    dataVersion++;
    notifyListeners();
  }

  Future<void> uploadAvatar(Uint8List bytes) async {
    final payload = await api.uploadBytes(
      '/api/v1/users/me/avatar',
      bytes,
      filename: 'avatar.jpg',
    );
    user = UserModel.fromJson(payload);
    await _persistUser(user);
    dataVersion++;
    notifyListeners();
  }

  Future<void> removeAvatar() async {
    await api.deleteJson('/api/v1/users/me/avatar');
    final current = user;
    if (current != null) {
      user = current.copyWith(clearAvatar: true);
      await _persistUser(user);
      dataVersion++;
      notifyListeners();
    }
  }

  Future<void> changeLanguage(String code) async {
    if (code == language) return;
    language = code;
    api.language = code;
    await _prefs?.setString('language', code);
    notifyListeners();
    if (isLoggedIn) {
      try {
        final payload = await api.patchJson(
          '/api/v1/users/me',
          body: {'locale': code},
        );
        user = UserModel.fromJson(payload);
        await _persistUser(user);
      } catch (_) {
        // The local language preference still applies offline.
      }
    }
  }

  Future<void> changeTheme(ThemeMode mode) async {
    themeMode = mode;
    await _prefs?.setString('theme_mode', switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    notifyListeners();
  }
}
