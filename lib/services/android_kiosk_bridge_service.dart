import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AndroidKioskCapabilitySnapshot {
  const AndroidKioskCapabilitySnapshot({
    required this.platform,
    required this.sdkInt,
    required this.isAndroid,
    required this.isDeviceOwnerApp,
    required this.isProfileOwnerApp,
    required this.isAdminActive,
    required this.isDefaultHomeApp,
    required this.isLockTaskPermitted,
    required this.isInLockTaskMode,
    required this.canOpenManagedProvisioning,
    required this.supportsPackageSuspension,
  });

  factory AndroidKioskCapabilitySnapshot.unsupported() {
    return const AndroidKioskCapabilitySnapshot(
      platform: 'unsupported',
      sdkInt: 0,
      isAndroid: false,
      isDeviceOwnerApp: false,
      isProfileOwnerApp: false,
      isAdminActive: false,
      isDefaultHomeApp: false,
      isLockTaskPermitted: false,
      isInLockTaskMode: false,
      canOpenManagedProvisioning: false,
      supportsPackageSuspension: false,
    );
  }

  factory AndroidKioskCapabilitySnapshot.fromMap(Map<Object?, Object?> raw) {
    return AndroidKioskCapabilitySnapshot(
      platform: raw['platform'] as String? ?? 'android',
      sdkInt: raw['sdkInt'] as int? ?? 0,
      isAndroid: raw['isAndroid'] as bool? ?? true,
      isDeviceOwnerApp: raw['isDeviceOwnerApp'] as bool? ?? false,
      isProfileOwnerApp: raw['isProfileOwnerApp'] as bool? ?? false,
      isAdminActive: raw['isAdminActive'] as bool? ?? false,
      isDefaultHomeApp: raw['isDefaultHomeApp'] as bool? ?? false,
      isLockTaskPermitted: raw['isLockTaskPermitted'] as bool? ?? false,
      isInLockTaskMode: raw['isInLockTaskMode'] as bool? ?? false,
      canOpenManagedProvisioning:
          raw['canOpenManagedProvisioning'] as bool? ?? false,
      supportsPackageSuspension:
          raw['supportsPackageSuspension'] as bool? ?? false,
    );
  }

  final String platform;
  final int sdkInt;
  final bool isAndroid;
  final bool isDeviceOwnerApp;
  final bool isProfileOwnerApp;
  final bool isAdminActive;
  final bool isDefaultHomeApp;
  final bool isLockTaskPermitted;
  final bool isInLockTaskMode;
  final bool canOpenManagedProvisioning;
  final bool supportsPackageSuspension;
}

class AndroidKioskPolicyApplyResult {
  const AndroidKioskPolicyApplyResult({
    required this.applied,
    required this.reason,
    required this.allowedPackages,
    required this.blockedPackages,
    required this.rejectedPackages,
    required this.lockTaskPackagesApplied,
  });

  factory AndroidKioskPolicyApplyResult.unsupported() {
    return const AndroidKioskPolicyApplyResult(
      applied: false,
      reason: 'android_only',
      allowedPackages: <String>[],
      blockedPackages: <String>[],
      rejectedPackages: <String>[],
      lockTaskPackagesApplied: false,
    );
  }

  factory AndroidKioskPolicyApplyResult.fromMap(Map<Object?, Object?> raw) {
    return AndroidKioskPolicyApplyResult(
      applied: raw['applied'] as bool? ?? false,
      reason: raw['reason'] as String? ?? 'unknown',
      allowedPackages: (raw['allowedPackages'] as List<Object?>? ?? const [])
          .map((value) => value?.toString() ?? '')
          .where((value) => value.isNotEmpty)
          .toList(growable: false),
      blockedPackages: (raw['blockedPackages'] as List<Object?>? ?? const [])
          .map((value) => value?.toString() ?? '')
          .where((value) => value.isNotEmpty)
          .toList(growable: false),
      rejectedPackages: (raw['rejectedPackages'] as List<Object?>? ?? const [])
          .map((value) => value?.toString() ?? '')
          .where((value) => value.isNotEmpty)
          .toList(growable: false),
      lockTaskPackagesApplied: raw['lockTaskPackagesApplied'] as bool? ?? false,
    );
  }

  final bool applied;
  final String reason;
  final List<String> allowedPackages;
  final List<String> blockedPackages;
  final List<String> rejectedPackages;
  final bool lockTaskPackagesApplied;
}

class AndroidKioskBridgeService {
  static const MethodChannel _channel = MethodChannel(
    'house_of_hope/kiosk_bridge',
  );

  static bool get _isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<AndroidKioskCapabilitySnapshot> getCapabilities() async {
    if (!_isSupportedPlatform) {
      return AndroidKioskCapabilitySnapshot.unsupported();
    }

    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'getCapabilities',
    );
    return AndroidKioskCapabilitySnapshot.fromMap(raw ?? const {});
  }

  static Future<bool> openDeviceAdminEnrollment() {
    return _invokeBool('openDeviceAdminEnrollment');
  }

  static Future<bool> openManagedProvisioning() {
    return _invokeBool('openManagedProvisioning');
  }

  static Future<bool> openSecuritySettings() {
    return _invokeBool('openSecuritySettings');
  }

  static Future<bool> startLockTaskMode() {
    return _invokeBool('startLockTaskMode');
  }

  static Future<bool> stopLockTaskMode() {
    return _invokeBool('stopLockTaskMode');
  }

  static Future<bool> setAutoLock(bool enabled) {
    return _invokeBool('setAutoLock', <String, Object?>{'enabled': enabled});
  }

  static Future<bool> launchCompanionApp({required String packageName}) {
    return _invokeBool('launchCompanionApp', <String, Object?>{
      'packageName': packageName,
    });
  }

  static Future<bool> openManagedUrl(String url) {
    return _invokeBool('openManagedUrl', <String, Object?>{'url': url});
  }

  static Future<AndroidKioskPolicyApplyResult> applyManagedKioskPolicy({
    required List<String> allowedPackages,
    required bool blockAppStore,
    required bool blockSocialMedia,
  }) async {
    if (!_isSupportedPlatform) {
      return AndroidKioskPolicyApplyResult.unsupported();
    }

    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'applyManagedKioskPolicy',
      <String, Object?>{
        'allowedPackages': allowedPackages,
        'blockAppStore': blockAppStore,
        'blockSocialMedia': blockSocialMedia,
      },
    );
    return AndroidKioskPolicyApplyResult.fromMap(raw ?? const {});
  }

  // ─── Quick Settings Bridge Methods ─────────────────────────────────────

  static Future<bool> setWifiEnabled(bool enabled) {
    return _invokeBool('setWifiEnabled', <String, Object?>{'enabled': enabled});
  }

  static Future<bool> getWifiEnabled() {
    return _invokeBool('getWifiEnabled');
  }

  static Future<int> getBatteryLevel() {
    return _invokeInt('getBatteryLevel');
  }

  static Future<bool> setBrightness(int level) {
    return _invokeBool('setBrightness', <String, Object?>{'level': level});
  }

  static Future<int> getBrightness() {
    return _invokeInt('getBrightness');
  }

  static Future<bool> setVolume(int streamType, int level) {
    return _invokeBool('setVolume', <String, Object?>{
      'streamType': streamType,
      'level': level,
    });
  }

  static Future<int> getVolume(int streamType) {
    return _invokeInt('getVolume', <String, Object?>{'streamType': streamType});
  }

  static Future<bool> setRingerMode(int mode) {
    return _invokeBool('setRingerMode', <String, Object?>{'mode': mode});
  }

  static Future<int> getRingerMode() {
    return _invokeInt('getRingerMode');
  }

  static Future<bool> setScreenTimeout(int millis) {
    return _invokeBool('setScreenTimeout', <String, Object?>{'millis': millis});
  }

  static Future<bool> setBluetoothEnabled(bool enabled) {
    return _invokeBool('setBluetoothEnabled', <String, Object?>{
      'enabled': enabled,
    });
  }

  static Future<bool> getBluetoothEnabled() {
    return _invokeBool('getBluetoothEnabled');
  }

  static Future<bool> enableImmersiveMode() {
    return _invokeBool('enableImmersiveMode');
  }

  static Future<Set<String>> scanInstalledPackages(
    List<String> packageNames,
  ) async {
    if (!_isSupportedPlatform) {
      return <String>{};
    }
    final result = await _channel.invokeMethod<List<Object?>>(
      'scanInstalledPackages',
      <String, Object?>{'packageNames': packageNames},
    );
    return (result ?? const <String>[]).map((e) => e.toString()).toSet();
  }

  // ─── DNS Enforcement ────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> enforcePrivateDns({
    String hostname = 'family.cloudflare-dns.com',
  }) async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'enforced': false, 'method': 'unsupported'};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'enforcePrivateDns',
      <String, Object?>{'hostname': hostname},
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<int> getSignalStrength() {
    return _invokeInt('getSignalStrength');
  }

  static Future<bool> getMobileDataEnabled() {
    return _invokeBool('getMobileDataEnabled');
  }

  static Future<bool> setMobileDataEnabled(bool enabled) {
    return _invokeBool('setMobileDataEnabled', <String, Object?>{
      'enabled': enabled,
    });
  }

  static Future<Map<String, dynamic>> getPrivateDnsStatus() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'mode': 'unsupported'};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'getPrivateDnsStatus',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<bool> openPrivateDnsSettings() {
    return _invokeBool('openPrivateDnsSettings');
  }

  // ─── Full Kiosk Lockdown ────────────────────────────────────────────────

  static Future<Map<String, dynamic>> lockKioskFull() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'locked': false};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'lockKioskFull',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<bool> disableKioskLockdown() {
    return _invokeBool('disableKioskLockdown');
  }

  // ─── Expanded Quick Settings ─────────────────────────────────────────────

  static Future<bool> setAirplaneMode(bool enabled) {
    return _invokeBool('setAirplaneMode', <String, Object?>{
      'enabled': enabled,
    });
  }

  static Future<bool> getAirplaneMode() {
    return _invokeBool('getAirplaneMode');
  }

  static Future<bool> setDoNotDisturb(bool enabled) {
    return _invokeBool('setDoNotDisturb', <String, Object?>{
      'enabled': enabled,
    });
  }

  static Future<bool> getDoNotDisturb() {
    return _invokeBool('getDoNotDisturb');
  }

  static Future<double> getFontScale() async {
    if (!_isSupportedPlatform) return 1.0;
    final result = await _channel.invokeMethod<double>('getFontScale');
    return result ?? 1.0;
  }

  static Future<bool> setFontScale(double scale) {
    return _invokeBool('setFontScale', <String, Object?>{'scale': scale});
  }

  static Future<bool> getColorInversion() {
    return _invokeBool('getColorInversion');
  }

  static Future<bool> setColorInversion(bool enabled) {
    return _invokeBool('setColorInversion', <String, Object?>{
      'enabled': enabled,
    });
  }

  static Future<bool> openWifiSettings() {
    return _invokeBool('openWifiSettings');
  }

  static Future<bool> openBluetoothSettings() {
    return _invokeBool('openBluetoothSettings');
  }

  // ─── Power & Lock Screen ──────────────────────────────────────────────

  static Future<Map<String, dynamic>> reboot() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'reboot': false, 'method': 'unsupported'};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>('reboot');
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<Map<String, dynamic>> lockScreen() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'locked': false};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'lockScreen',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<Map<String, dynamic>> powerOff() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'powerOff': false, 'method': 'unsupported'};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'powerOff',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<Map<String, String>> resolveNativeAppPackages() async {
    if (!_isSupportedPlatform) return <String, String>{};
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'resolveNativeAppPackages',
    );
    final map = <String, String>{};
    result?.forEach((k, v) => map[k.toString()] = v.toString());
    return map;
  }

  static Future<bool> openDisplaySettings() {
    return _invokeBool('openDisplaySettings');
  }

  static Future<bool> openSoundSettings() {
    return _invokeBool('openSoundSettings');
  }

  static Future<bool> openAppSettings() {
    return _invokeBool('openAppSettings');
  }

  // ─── Escape-Proof Lockdown ───────────────────────────────────────────────

  static Future<Map<String, dynamic>> escapeProofLockdown() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'applied': false};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'escapeProofLockdown',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<Map<String, dynamic>> getDeviceAdminStatus() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'isAdminActive': false};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'getDeviceAdminStatus',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<bool> openInstallIntent(String packageName) {
    return _invokeBool('openInstallIntent', <String, Object?>{
      'packageName': packageName,
    });
  }

  static Future<Map<String, String>> scanByIntent(List<String> actions) async {
    if (!_isSupportedPlatform) return <String, String>{};
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'scanByIntent',
      <String, Object?>{'actions': actions},
    );
    final map = <String, String>{};
    result?.forEach((k, v) => map[k.toString()] = v.toString());
    return map;
  }

  static Future<void> updateLockTaskPackages(List<String> packages) async {
    if (!_isSupportedPlatform) return;
    await _channel.invokeMethod('updateLockTaskPackages', <String, Object?>{
      'packages': packages,
    });
  }

  // ─── Device Owner Management ─────────────────────────────────────────────

  static Future<Map<String, dynamic>> clearDeviceOwner() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'cleared': false};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'clearDeviceOwner',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  static Future<bool> isDeviceOwnerActive() async {
    if (!_isSupportedPlatform) return false;
    final result = await _channel.invokeMethod<bool>('isDeviceOwnerActive');
    return result ?? false;
  }

  static Future<List<String>> getProvisionedPackages() async {
    if (!_isSupportedPlatform) return <String>[];
    final result = await _channel.invokeMethod<List<Object?>>(
      'getProvisionedPackages',
    );
    return (result ?? <String>[]).map((e) => e.toString()).toList();
  }

  static Future<Map<String, dynamic>> lockdownFullDeviceOwner() async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'applied': false};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'lockdownFullDeviceOwner',
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  // ─── Silent APK Install ──────────────────────────────────────────────────

  static Future<Map<String, dynamic>> silentInstallApk(
    String url, {
    String packageName = '',
  }) async {
    if (!_isSupportedPlatform) {
      return <String, dynamic>{'success': false, 'error': 'unsupported'};
    }
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'silentInstallApk',
      <String, Object?>{'url': url, 'packageName': packageName},
    );
    return Map<String, dynamic>.from(result ?? const {});
  }

  // ─── Internal ──────────────────────────────────────────────────────────

  static Future<bool> _invokeBool(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    if (!_isSupportedPlatform) {
      return false;
    }

    final result = await _channel.invokeMethod<bool>(method, arguments);
    return result ?? false;
  }

  static Future<int> _invokeInt(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    if (!_isSupportedPlatform) {
      return 0;
    }
    final result = await _channel.invokeMethod<int>(method, arguments);
    return result ?? 0;
  }
}
