import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the session, which works like a password, where other apps cannot
/// read it.
abstract interface class SessionStore {
  Future<String?> read();

  /// Null removes it.
  Future<void> write(String? session);
}

class SecureSessionStore implements SessionStore {
  const SecureSessionStore();

  static const _key = 'waves_session';
  static const _storage = FlutterSecureStorage(
    // A copy of the phone on another one has to sign in again.
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    // The other keychain of a Mac needs an app signed for a team.
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on PlatformException {
      // A new phone that was filled from a backup has the text but not the key.
      await _storage.delete(key: _key);
      return null;
    }
  }

  @override
  Future<void> write(String? session) => session == null
      ? _storage.delete(key: _key)
      : _storage.write(key: _key, value: session);
}
