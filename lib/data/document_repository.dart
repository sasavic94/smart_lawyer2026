import 'package:uuid/uuid.dart';

import '../sync/sync_engine.dart';
import 'app_database.dart';
import 'sync_writer.dart';

class DocumentRepository {
  final SyncEngine engine;
  final String deviceId;
  final _uuid = const Uuid();

  DocumentRepository(this.engine, this.deviceId);

  Future<List<Map<String, Object?>>> listForCase(String caseId) async {
    final db = await AppDatabase.db;
    return db.query(
      'documents',
      where: 'case_id = ? AND deleted = 0',
      whereArgs: [caseId],
      orderBy: 'updated_at DESC',
    );
  }

  Future<void> add({
    required String caseId,
    required String title,
    required String docType,
    required String fileName,
    required String storedName,
  }) {
    return writeRow(
      engine: engine,
      deviceId: deviceId,
      table: 'documents',
      rowId: _uuid.v4(),
      data: {
        'case_id': caseId,
        'title': title,
        'doc_type': docType,
        'file_name': fileName,
        'stored_name': storedName,
        'deleted': 0,
      },
    );
  }

  Future<void> delete(String id) async {
    final db = await AppDatabase.db;
    final rows = await db.query(
      'documents',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final r = rows.first;
    await writeRow(
      engine: engine,
      deviceId: deviceId,
      table: 'documents',
      rowId: id,
      data: {
        'case_id': r['case_id'],
        'title': r['title'],
        'doc_type': r['doc_type'],
        'file_name': r['file_name'],
        'stored_name': r['stored_name'],
        'deleted': 1,
      },
    );
  }
}
