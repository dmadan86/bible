import 'package:shared_preferences/shared_preferences.dart';

/// Small on-device key-value store.
abstract interface class PreferenceStore {
  String? read(String key);
  void write(String key, String value);
}

class DevicePreferenceStore implements PreferenceStore {
  DevicePreferenceStore._(this._preferences);

  static Future<DevicePreferenceStore> open() async => DevicePreferenceStore._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  final SharedPreferencesWithCache _preferences;

  @override
  String? read(String key) {
    final value = _preferences.get(key);
    return value is String ? value : null;
  }

  @override
  void write(String key, String value) {
    // The cache changes at once; losing a write to disk only loses a setting.
    _preferences.setString(key, value).ignore();
  }
}

class MemoryPreferenceStore implements PreferenceStore {
  MemoryPreferenceStore([Map<String, String>? values]) : values = {...?values};

  final Map<String, String> values;

  @override
  String? read(String key) => values[key];

  @override
  void write(String key, String value) => values[key] = value;
}
