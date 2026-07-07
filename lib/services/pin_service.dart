import 'dart:convert';

import 'package:crypto/crypto.dart';

class PinService {
  // Default admin PIN — stored as unsalted SHA-256 for reliable cross-platform matching
  static const String _defaultPin = '591789';
  static const String _defaultPinHash =
      '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92'; // sha256("123456") — old default fallback

  static String? _currentPinHash;

  /// Verify a PIN. On first call with no stored PIN, accepts either the
  /// system default or sha256("123456") as a fallback, then locks to that value.
  static Future<bool> verifyPin(String pin) async {
    // Generate the correct SHA-256 hash for this pin
    final pinHash = sha256.convert(utf8.encode(pin)).toString();

    // No PIN ever set — accept the default or old fallback
    if (_currentPinHash == null) {
      // Accept 591789 (new default) as SHA-256
      final newDefaultHash = sha256
          .convert(utf8.encode(_defaultPin))
          .toString();
      if (pinHash == newDefaultHash) {
        _currentPinHash = pinHash;
        return true;
      }
      // Fallback: accept 123456 (old default) to ease migration
      if (pinHash == _defaultPinHash) {
        _currentPinHash = pinHash;
        return true;
      }
      return false;
    }

    return pinHash == _currentPinHash;
  }

  static Future<void> setPin(String newPin) async {
    _currentPinHash = sha256.convert(utf8.encode(newPin)).toString();
  }

  static Future<bool> hasCustomPin() async {
    if (_currentPinHash == null) return false;
    final defaultHash = sha256.convert(utf8.encode(_defaultPin)).toString();
    return _currentPinHash != defaultHash && _currentPinHash != _defaultPinHash;
  }

  static bool isDefaultPin() {
    if (_currentPinHash == null) return true;
    final defaultHash = sha256.convert(utf8.encode(_defaultPin)).toString();
    return _currentPinHash == defaultHash || _currentPinHash == _defaultPinHash;
  }

  static void clearCache() {
    _currentPinHash = null;
  }
}
