import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the resident lock screen PIN — completely separate from the admin PIN.
/// PINs are stored as SHA-256 hashes in SharedPreferences.
class LockPinService {
  static const String _prefsKey = 'lock_screen_pin_hash';

  /// Returns true if a resident lock PIN has been set.
  static Future<bool> hasPin() async {
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString(_prefsKey);
    return hash != null && hash.isNotEmpty;
  }

  /// Verify a PIN against the stored hash.
  static Future<bool> verifyPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final storedHash = prefs.getString(_prefsKey);
    if (storedHash == null || storedHash.isEmpty) return false;
    final inputHash = sha256.convert(utf8.encode(pin)).toString();
    return inputHash == storedHash;
  }

  /// Set a new resident lock PIN (stores SHA-256 hash).
  static Future<void> setPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final hash = sha256.convert(utf8.encode(pin)).toString();
    await prefs.setString(_prefsKey, hash);
  }

  /// Clear the resident lock PIN.
  static Future<void> clearPin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }
}
