import 'package:uuid/uuid.dart';

import '../sync/sync_engine.dart';
import 'app_database.dart';
import 'sync_writer.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// تنسيق التاريخ والوقت بالشكل اللي بنخزنه: yyyy-MM-dd HH:mm
String fmtDateTime(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

class ReminderRepository {
  final SyncEngine engine;
  final String deviceId;
  final _uuid = const Uuid();

  ReminderRepository(this.engine, this.deviceId);

  Future<List<Map<String, Object?>>> listForCase(String caseId) async {
    final db = await AppDatabase.db;
    return db.query(
      'reminders',
      where: 'case_id = ? AND deleted = 0',
      whereArgs: [caseId],
      orderBy: 'due_at ASC',
    );
  }

  /// كل التنبيهات المعلقة من كل القضايا، مع بيانات القضية والعميل
  Future<List<Map<String, Object?>>> listPending() async {
    final db = await AppDatabase.db;
    return db.rawQuery('''
      SELECT r.*, c.case_number, c.case_year,
             cl.name AS client_name, cl.phone AS client_phone
      FROM reminders r
      JOIN cases c ON c.id = r.case_id
      JOIN clients cl ON cl.id = c.client_id
      WHERE r.deleted = 0 AND r.done = 0 AND c.deleted = 0 AND cl.deleted = 0
      ORDER BY r.due_at ASC
    ''');
  }

  /// عدد التنبيهات المستحقة اليوم أو المتأخرة
  Future<int> countDue() async {
    final now = DateTime.now();
    final endToday =
        fmtDateTime(DateTime(now.year, now.month, now.day, 23, 59));
    final rows = await listPending();
    return rows
        .where((r) => (r['due_at'] as String).compareTo(endToday) <= 0)
        .length;
  }

  Future<Map<String, Object?>?> _fetch(String id) async {
    final db = await AppDatabase.db;
    final rows = await db.query(
      'reminders',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> save({
    String? id,
    required String caseId,
    required String title,
    required String dueAt,
    required String notes,
  }) async {
    final existing = id == null ? null : await _fetch(id);
    await writeRow(
      engine: engine,
      deviceId: deviceId,
      table: 'reminders',
      rowId: id ?? _uuid.v4(),
      data: {
        'case_id': caseId,
        'title': title,
        'due_at': dueAt,
        'notes': notes,
        'done': existing?['done'] ?? 0,
        'deleted': 0,
      },
    );
  }

  Future<void> setDone(String id, bool done) async {
    final r = await _fetch(id);
    if (r == null) return;
    await writeRow(
      engine: engine,
      deviceId: deviceId,
      table: 'reminders',
      rowId: id,
      data: {
        'case_id': r['case_id'],
        'title': r['title'],
        'due_at': r['due_at'],
        'notes': r['notes'],
        'done': done ? 1 : 0,
        'deleted': 0,
      },
    );
  }

  Future<void> delete(String id) async {
    final r = await _fetch(id);
    if (r == null) return;
    await writeRow(
      engine: engine,
      deviceId: deviceId,
      table: 'reminders',
      rowId: id,
      data: {
        'case_id': r['case_id'],
        'title': r['title'],
        'due_at': r['due_at'],
        'notes': r['notes'],
        'done': r['done'],
        'deleted': 1,
      },
    );
  }
}
