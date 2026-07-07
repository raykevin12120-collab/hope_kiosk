import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

class SQLiteService {
  static SQLiteService? _instance;
  static Database? _db;

  static Future<Database> get database async {
    if (_db != null) {
      return _db!;
    }
    _instance ??= SQLiteService._();
    _db = await _instance!._init();
    return _db!;
  }

  static Database get db {
    throw UnimplementedError(
      'Use SQLiteService.database (async) to access the database.',
    );
  }

  static Future<void> initialize() async {
    await database;
  }

  SQLiteService._();

  Future<Database> _init() async {
    final path = await getDatabasesPath();
    final dbPath = '$path/hope_kiosk.db';
    debugPrint('[KioskDB] Opening database at $dbPath');

    return openDatabase(
      dbPath,
      version: 1,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS kiosk_shell_profiles (
        user_id TEXT PRIMARY KEY,
        sync_id TEXT,
        shell_label TEXT,
        activation_status TEXT DEFAULT 'draft',
        enrollment_mode TEXT DEFAULT 'managed_enrollment_required',
        managed_enrollment_completed INTEGER DEFAULT 0,
        launcher_locked INTEGER DEFAULT 0,
        lock_task_enabled INTEGER DEFAULT 0,
        app_store_blocked INTEGER DEFAULT 1,
        social_media_blocked INTEGER DEFAULT 1,
        communication_mode TEXT DEFAULT 'managed',
        gps_mode TEXT DEFAULT 'managed',
        safe_browser_enabled INTEGER DEFAULT 1,
        safe_browser_home_url TEXT,
        companion_apps_json TEXT DEFAULT '[]',
        safe_browser_allowlist_json TEXT DEFAULT '[]',
        quick_actions_json TEXT DEFAULT '[]',
        support_contacts_json TEXT DEFAULT '[]',
        policy_notes TEXT,
        activated_by TEXT,
        activated_at INTEGER,
        updated_at INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Future migrations go here.
  }
}
