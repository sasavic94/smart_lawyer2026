import 'package:uuid/uuid.dart';

import '../sync/op.dart';
import '../sync/sync_engine.dart';
import 'app_database.dart';

class CaseRepository {
  static const fields = [
    'case_number',
    'case_year',
    'case_type',
    'court',
    'degree',
    'opponent',
    'status',
    'filing_date',
    'notes',
  ];

  final SyncEngine engine;
  final String deviceId;
  final _uuid = const Uuid();

  CaseRepository(this.engine, this.deviceId);

  Future<List<Map<String, Object?>>> listForClient(String clientId) async {
    final db = await AppDatabase.db;
    return db.query(
      'cases',
      where: 'client_id = ? AND deleted = 0',
      whereArgs: [clientId],
      orderBy: 'filing_date DESC, updated_at DESC',
    );
  }

  Future<void> save({
    String? id,
    required String clientId,
    required Map<String, String> values,
  }) async {
    final data = <String, Object?>{'client_id': clientId, 'deleted': 0};
    for (final f in fields) {
      data[f] = values[f] ?? '';
    }
    await _write(id ?? _uuid.v4(), data);
  }

  /// حذف ناعم، الصف يفضل عشان المزامنة تعرف إنه اتحذف
  Future<void> delete(String id) async {
    final db = await AppDatabase.db;
    final rows = await db.query(
      'cases',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final r = rows.first;
    final data = <String, Object?>{'client_id': r['client_id'], 'deleted': 1};
    for (final f in fields) {
      data[f] = r[f];
    }
    await _write(id, data);
  }

  Future<void> _write(String rowId, Map<String, Object?> data) async {
    final op = Op(
      opId: _uuid.v4(),
      deviceId: deviceId,
      ts: DateTime.now().millisecondsSinceEpoch,
      table: 'cases',
      rowId: rowId,
      data: data,
    );
    await engine.appendOp(op);
    await engine.applyOp(op);
  }
}
