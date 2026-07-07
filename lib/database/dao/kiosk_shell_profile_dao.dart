import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../sqlite_service.dart';

bool _readProfileBool(Object? value, bool defaultValue) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') {
      return true;
    }
    if (normalized == 'false' || normalized == '0') {
      return false;
    }
  }
  return defaultValue;
}

List<String> _readStringList(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) {
    return const <String>[];
  }

  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    return const <String>[];
  }

  return decoded
      .map((value) => value?.toString().trim() ?? '')
      .where((value) => value.isNotEmpty)
      .toList(growable: false);
}

class KioskShellProfile {
  const KioskShellProfile({
    required this.userId,
    this.syncId,
    this.shellLabel,
    this.activationStatus = 'draft',
    this.enrollmentMode = 'managed_enrollment_required',
    this.managedEnrollmentCompleted = false,
    this.launcherLocked = false,
    this.lockTaskEnabled = false,
    this.appStoreBlocked = true,
    this.socialMediaBlocked = true,
    this.communicationMode = 'managed',
    this.gpsMode = 'managed',
    this.safeBrowserEnabled = true,
    this.safeBrowserHomeUrl,
    this.companionApps = const <String>[],
    this.safeBrowserAllowlist = const <String>[],
    this.quickActions = const <String>[],
    this.supportContacts = const <String>[],
    this.policyNotes,
    this.activatedBy,
    this.activatedAt,
    required this.updatedAt,
  });

  factory KioskShellProfile.fromMap(Map<String, Object?> map) {
    return KioskShellProfile(
      userId: map['user_id'] as String,
      syncId: map['sync_id'] as String?,
      shellLabel: map['shell_label'] as String?,
      activationStatus: map['activation_status'] as String? ?? 'draft',
      enrollmentMode:
          map['enrollment_mode'] as String? ?? 'managed_enrollment_required',
      managedEnrollmentCompleted: _readProfileBool(
        map['managed_enrollment_completed'],
        false,
      ),
      launcherLocked: _readProfileBool(map['launcher_locked'], false),
      lockTaskEnabled: _readProfileBool(map['lock_task_enabled'], false),
      appStoreBlocked: _readProfileBool(map['app_store_blocked'], true),
      socialMediaBlocked: _readProfileBool(map['social_media_blocked'], true),
      communicationMode: map['communication_mode'] as String? ?? 'managed',
      gpsMode: map['gps_mode'] as String? ?? 'managed',
      safeBrowserEnabled: _readProfileBool(map['safe_browser_enabled'], true),
      safeBrowserHomeUrl: map['safe_browser_home_url'] as String?,
      companionApps: _readStringList(map['companion_apps_json']),
      safeBrowserAllowlist: _readStringList(map['safe_browser_allowlist_json']),
      quickActions: _readStringList(map['quick_actions_json']),
      supportContacts: _readStringList(map['support_contacts_json']),
      policyNotes: map['policy_notes'] as String?,
      activatedBy: map['activated_by'] as String?,
      activatedAt: map['activated_at'] as int?,
      updatedAt: map['updated_at'] as int? ?? 0,
    );
  }

  final String userId;
  final String? syncId;
  final String? shellLabel;
  final String activationStatus;
  final String enrollmentMode;
  final bool managedEnrollmentCompleted;
  final bool launcherLocked;
  final bool lockTaskEnabled;
  final bool appStoreBlocked;
  final bool socialMediaBlocked;
  final String communicationMode;
  final String gpsMode;
  final bool safeBrowserEnabled;
  final String? safeBrowserHomeUrl;
  final List<String> companionApps;
  final List<String> safeBrowserAllowlist;
  final List<String> quickActions;
  final List<String> supportContacts;
  final String? policyNotes;
  final String? activatedBy;
  final int? activatedAt;
  final int updatedAt;

  KioskShellProfile copyWith({
    String? syncId,
    String? shellLabel,
    String? activationStatus,
    String? enrollmentMode,
    bool? managedEnrollmentCompleted,
    bool? launcherLocked,
    bool? lockTaskEnabled,
    bool? appStoreBlocked,
    bool? socialMediaBlocked,
    String? communicationMode,
    String? gpsMode,
    bool? safeBrowserEnabled,
    String? safeBrowserHomeUrl,
    List<String>? companionApps,
    List<String>? safeBrowserAllowlist,
    List<String>? quickActions,
    List<String>? supportContacts,
    String? policyNotes,
    String? activatedBy,
    int? activatedAt,
    int? updatedAt,
  }) {
    return KioskShellProfile(
      userId: userId,
      syncId: syncId ?? this.syncId,
      shellLabel: shellLabel ?? this.shellLabel,
      activationStatus: activationStatus ?? this.activationStatus,
      enrollmentMode: enrollmentMode ?? this.enrollmentMode,
      managedEnrollmentCompleted:
          managedEnrollmentCompleted ?? this.managedEnrollmentCompleted,
      launcherLocked: launcherLocked ?? this.launcherLocked,
      lockTaskEnabled: lockTaskEnabled ?? this.lockTaskEnabled,
      appStoreBlocked: appStoreBlocked ?? this.appStoreBlocked,
      socialMediaBlocked: socialMediaBlocked ?? this.socialMediaBlocked,
      communicationMode: communicationMode ?? this.communicationMode,
      gpsMode: gpsMode ?? this.gpsMode,
      safeBrowserEnabled: safeBrowserEnabled ?? this.safeBrowserEnabled,
      safeBrowserHomeUrl: safeBrowserHomeUrl ?? this.safeBrowserHomeUrl,
      companionApps: companionApps ?? this.companionApps,
      safeBrowserAllowlist: safeBrowserAllowlist ?? this.safeBrowserAllowlist,
      quickActions: quickActions ?? this.quickActions,
      supportContacts: supportContacts ?? this.supportContacts,
      policyNotes: policyNotes ?? this.policyNotes,
      activatedBy: activatedBy ?? this.activatedBy,
      activatedAt: activatedAt ?? this.activatedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'user_id': userId,
      'sync_id': syncId,
      'shell_label': shellLabel,
      'activation_status': activationStatus,
      'enrollment_mode': enrollmentMode,
      'managed_enrollment_completed': managedEnrollmentCompleted ? 1 : 0,
      'launcher_locked': launcherLocked ? 1 : 0,
      'lock_task_enabled': lockTaskEnabled ? 1 : 0,
      'app_store_blocked': appStoreBlocked ? 1 : 0,
      'social_media_blocked': socialMediaBlocked ? 1 : 0,
      'communication_mode': communicationMode,
      'gps_mode': gpsMode,
      'safe_browser_enabled': safeBrowserEnabled ? 1 : 0,
      'safe_browser_home_url': safeBrowserHomeUrl,
      'companion_apps_json': jsonEncode(companionApps),
      'safe_browser_allowlist_json': jsonEncode(safeBrowserAllowlist),
      'quick_actions_json': jsonEncode(quickActions),
      'support_contacts_json': jsonEncode(supportContacts),
      'policy_notes': policyNotes,
      'activated_by': activatedBy,
      'activated_at': activatedAt,
      'updated_at': updatedAt,
    };
  }
}

class KioskShellProfileDao {
  static Future<KioskShellProfile?> getProfile(String userId) async {
    final db = await SQLiteService.database;
    final results = await db.query(
      'kiosk_shell_profiles',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (results.isEmpty) {
      return null;
    }
    return KioskShellProfile.fromMap(results.first);
  }

  static Future<KioskShellProfile> ensureProfile(
    String userId, {
    String? shellLabel,
  }) async {
    final existing = await getProfile(userId);
    if (existing != null) {
      return existing;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final created = KioskShellProfile(
      userId: userId,
      shellLabel: shellLabel,
      updatedAt: now,
    );
    await upsert(created);
    return created;
  }

  static Future<void> upsert(KioskShellProfile profile) async {
    final db = await SQLiteService.database;
    final merged = profile.copyWith(
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.insert(
      'kiosk_shell_profiles',
      merged.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
