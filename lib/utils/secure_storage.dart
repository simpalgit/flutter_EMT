import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecureStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static SharedPreferences? _prefs;

  static Map<String, String?> _cache = {};
  static bool _cacheLoaded = false;

  static Future<void> _initPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  static Future<void> loadAll() async {
    await _initPrefs();
    try {
      final all = await _storage.readAll();
      _cache = Map<String, String?>.from(all);
    } catch (e) {
      print('⚠️ SecureStorage Load Error: $e');
      // Fallback to shared preferences
      final keys = _prefs?.getKeys() ?? {};
      for (final key in keys) {
        _cache[key] = _prefs?.getString(key);
      }
    }
    _cacheLoaded = true;
    print(
      '⚡ SecureStorage: Data synchronized from Disk (${_cache.length} keys)',
    );
  }

  static String? _get(String key) => _cache[key];

  static Future<void> _write(String key, String value) async {
    _cache[key] = value;
    await _initPrefs();
    try {
      await _storage.write(key: key, value: value);
    } catch (e) {
      print('⚠️ SecureStorage Write Error: $e');
    }
    // Always write to shared preferences as backup
    await _prefs?.setString(key, value);
  }

  static Future<void> _delete(String key) async {
    _cache.remove(key);
    await _initPrefs();
    try {
      await _storage.delete(key: key);
    } catch (e) {
      print('⚠️ SecureStorage Delete Error: $e');
    }
    // Always delete from shared preferences too
    await _prefs?.remove(key);
  }

  // ─── USER-SPECIFIC LOCATION ───
  static Future<void> saveLocationForUser({
    required String username,
    required String id,
    required String name,
  }) async {
    await Future.wait([
      _write('location_id_$username', id),
      _write('location_name_$username', name),
    ]);
  }

  static Future<String?> getLocationIdForUser(String username) async =>
      _get('location_id_$username');

  static Future<String?> getLocationNameForUser(String username) async =>
      _get('location_name_$username');

  // ─── USER-SPECIFIC PARENT ACCOUNT ───  ✅ NEW
  static Future<void> saveParentAccountForUser({
    required String username,
    required String id,
    required String name,
  }) async {
    await Future.wait([
      _write('parent_account_id_$username', id),
      _write('parent_account_name_$username', name),
    ]);
  }

  static Future<String?> getParentAccountIdForUser(String username) async =>
      _get('parent_account_id_$username');

  static Future<String?> getParentAccountNameForUser(String username) async =>
      _get('parent_account_name_$username');

  // ─── TOKEN ───
  static const _tokenKey = 'auth_token';
  static const _cookieKey = 'auth_cookie';
  static const _accountTypeKey = 'account_type';

  static Future<void> saveToken(String token) => _write(_tokenKey, token);
  static Future<String?> getToken() async => _get(_tokenKey);
  static Future<void> clearToken() => _delete(_tokenKey);

  // ─── COOKIE ───
  static Future<void> saveCookie(String cookie) => _write(_cookieKey, cookie);
  static Future<String?> getCookie() async => _get(_cookieKey);
  static Future<void> clearCookie() => _delete(_cookieKey);

  // ─── XSRF TOKEN ───
  static Future<void> saveXsrfToken(String token) =>
      _write('xsrf_token', token);
  static Future<String?> getXsrfToken() async => _get('xsrf_token');
  static Future<void> clearXsrfToken() => _delete('xsrf_token');

  // ─── USERNAME ───
  static Future<void> saveUserName(String username) =>
      _write('username', username);
  static Future<String?> getUserName() async => _get('username');
  static Future<void> clearUserName() => _delete('username');

  // ─── PASSWORD ───
  static const _passwordKey = 'auth_password';

  static Future<void> savePassword(String password) =>
      _write(_passwordKey, password);
  static Future<String?> getPassword() async => _get(_passwordKey);
  static Future<void> clearPassword() => _delete(_passwordKey);

  // ─── USER PROFILE ───
  static Future<void> saveUserProfileName(String username) =>
      _write('userprofilename', username);
  static Future<String?> getUserProfileName() async => _get('userprofilename');

  static Future<void> saveUserProfileRole(String userRole) =>
      _write('userprofilerole', userRole);
  static Future<String?> getUserProfileRole() async => _get('userprofilerole');

  // ─── LAST INSPECTION ───
  static Future<void> saveLastInspectionDate(String date) =>
      _write('last_inspection_date', date);
  static Future<String?> getLastInspectionDate() async =>
      _get('last_inspection_date');

  // ─── ACCOUNT TYPE ───
  static Future<void> saveAccountType(String type) =>
      _write(_accountTypeKey, type);
  static Future<String> getAccountType() async =>
      _get(_accountTypeKey) ?? 'own';
  static Future<void> clearAccountType() => _delete(_accountTypeKey);

  // ─── PARENT ACCOUNT (global — current session) ───
  static Future<void> saveParentAccount({
    required String id,
    required String name,
  }) async {
    await Future.wait([
      _write('parent_account_id', id),
      _write('parent_account_name', name),
    ]);
  }

  static Future<String?> getParentAccountName() async =>
      _get('parent_account_name');
  static Future<String?> getParentAccountId() async =>
      _get('parent_account_id');

  // ─── LOCATION (global — current session) ───
  static Future<void> saveLocation({
    required String id,
    required String name,
  }) async {
    await Future.wait([
      _write('location_id', id),
      _write('location_name', name),
    ]);
  }

  static Future<String?> getLocationName() async => _get('location_name');
  static Future<String?> getLocationId() async => _get('location_id');

  // ─── CLEAR LOCATION ───
  static Future<void> clearLocation() async {
    await Future.wait([_delete('location_id'), _delete('location_name')]);
  }

  // ─── CLEAR PARENT ACCOUNT ───  ✅ NEW
  static Future<void> clearParentAccount() async {
    await Future.wait([
      _delete('parent_account_id'),
      _delete('parent_account_name'),
    ]);
  }

  // ─── BOOL ───
  static Future<void> saveBool(String key, bool value) =>
      _write(key, value.toString());

  static Future<bool?> getBool(String key) async {
    final v = _get(key);
    if (v == null) return null;
    return v.toLowerCase() == 'true';
  }

  static Future<void> delete(String key) => _delete(key);

  // ─── AUTH HEADERS ───
  static Future<Map<String, String>> authHeaders() async {
    final cookie = await getCookie();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
    };
  }

  // ─── SEARCH VEHICLE / TYRE ───
  static Future<void> saveVehicle(String value) =>
      _write('recent_vehicles', value);
  static Future<String?> getVehicle() async => _get('recent_vehicles');
  static Future<void> clearVehicle() => _delete('recent_vehicles');

  static Future<void> saveTyre(String value) => _write('recent_tyres', value);
  static Future<String?> getTyre() async => _get('recent_tyres');
  static Future<void> clearTyre() => _delete('recent_tyres');

  // ─── LAST VEHICLE / TYRE ───
  static Future<void> saveLastVehicle(String v) => _write('last_vehicle', v);
  static Future<String?> getLastVehicle() async => _get('last_vehicle');
  static Future<void> clearLastVehicle() => _delete('last_vehicle');

  static Future<void> saveLastTyre(String t) => _write('last_tyre', t);
  static Future<String?> getLastTyre() async => _get('last_tyre');
  static Future<void> clearLastTyre() => _delete('last_tyre');

  // ─── CURRENCY ───
  static Future<void> saveCurrency(String currency) =>
      _write('pref_currency', currency);

  static String getCurrency() => _get('pref_currency') ?? '₹';

  // ─── PREFERENCES ───
  static Future<void> savePreference(String key, String value) =>
      _write('pref_$key', value);

  static Future<String?> getPreference(String key) async => _get('pref_$key');

  static Future<void> clearPreferences() async {
    await Future.wait([
      _delete('pref_language_display'),
      _delete('pref_language_code'),
      _delete('pref_measurement'),
      _delete('pref_pressure'),
      _delete('pref_currency'),
    ]);
  }

  static Future<void> saveDashboardCounts({
    required int vehicleCount,
    required int tyreCount,
  }) async {
    await Future.wait([
      _write('dashboard_vehicle_count', vehicleCount.toString()),
      _write('dashboard_tyre_count', tyreCount.toString()),
    ]);
  }

  static Future<int?> getLastVehicleCount() async {
    final v = _get('dashboard_vehicle_count');
    return v != null ? int.tryParse(v) : null;
  }

  static Future<int?> getLastTyreCount() async {
    final v = _get('dashboard_tyre_count');
    return v != null ? int.tryParse(v) : null;
  }

  // ─── CLEAR ALL ───
  static Future<void> clearAll() async {
    _cache.clear();
    _cacheLoaded = false;
    await _initPrefs();
    try {
      await _storage.deleteAll();
    } catch (e) {
      print('⚠️ SecureStorage Clear All Error: $e');
    }
    // Also clear shared preferences
    await _prefs?.clear();
  }
}
