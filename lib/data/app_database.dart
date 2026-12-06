import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class AppDatabase {
  static Database? _db;

  static Future<Database> get db async {
    if (_db != null) return _db!;

    if (!Platform.isAndroid && !Platform.isIOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dir = await getApplicationDocumentsDirectory();
    _db = await openDatabase(
      p.join(dir.path, 'smart_lawyer.db'),
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE clients(
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT,
            address TEXT,
            updated_at INTEGER NOT NULL,
            updated_by TEXT NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('CREATE TABLE applied_ops(op_id TEXT PRIMARY KEY)');
        await db.execute(
            'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        await _createCases(db);
        await _createDocuments(db);
        await _createReminders(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createCases(db);
        if (oldVersion < 3) {
          await _createDocuments(db);
          await _createReminders(db);
        }
      },
    );
    return _db!;
  }

  static Future<void> _createCases(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cases(
        id TEXT PRIMARY KEY,
        client_id TEXT NOT NULL,
        case_number TEXT NOT NULL,
        case_year TEXT,
        case_type TEXT,
        court TEXT,
        degree TEXT,
        opponent TEXT,
        status TEXT,
        filing_date TEXT,
        notes TEXT,
        updated_at INTEGER NOT NULL,
        updated_by TEXT NOT NULL,
        deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _createDocuments(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS documents(
        id TEXT PRIMARY KEY,
        case_id TEXT NOT NULL,
        title TEXT NOT NULL,
        doc_type TEXT,
        file_name TEXT,
        stored_name TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        updated_by TEXT NOT NULL,
        deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  static Future<void> _createReminders(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reminders(
        id TEXT PRIMARY KEY,
        case_id TEXT NOT NULL,
        title TEXT NOT NULL,
        due_at TEXT NOT NULL,
        notes TEXT,
        done INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        updated_by TEXT NOT NULL,
        deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  /// معرف ثابت للجهاز، يتولد مرة واحدة ويفضل محفوظ
  static Future<String> deviceId() async {
    final database = await db;
    final rows = await database.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['device_id'],
      limit: 1,
    );
    if (rows.isNotEmpty) return rows.first['value'] as String;
    final id = const Uuid().v4();
    await database.insert('meta', {'key': 'device_id', 'value': id});
    return id;
  }
}
