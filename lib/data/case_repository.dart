import 'package:uuid/uuid.dart';

import '../sync/op.dart';
import '../sync/sync_engine.dart';
import 'app_database.dart';

class CaseRepository {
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
      orderBy: 'filing_date DESC, case_year DESC',
    );
  }

  Future<void> save({
    String? id,
    required String clientId,
    required String caseNumber,
    required String caseYear,
    required String caseType,
    required String court,
    required String degree,
    required String opponent,
    required String status,
    required String filingDate,
    required String notes,
  }) async {
    await _write(id ?? _uuid.v4(), {
      'client_id': clientId,
      'case_number': caseNumber,
      'case_year': caseYear,
      'case_type': caseType,
      'court': court,
      'degree': degree,
      'opponent': opponent,
      'status': status,
      'filing_date': filingDate,
      'notes': notes,
      'deleted': 0,
    });
  }

  /// حذف ناعم، والصف يفضل عشان المزامنة تعرف إنه اتحذف
  Future<void> delete(String id) async {
    final db = await AppDatabase.db;
    final rows = await db.query(
      'cases',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final data = Map<String, Object?>.from(rows.first)
      ..removeWhere((k, _) => k == 'id' || k == 'updated_at' || k == 'updated_by');
    await _write(id, {...data, 'deleted': 1});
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