import 'package:uuid/uuid.dart';

import '../sync/op.dart';
import '../sync/sync_engine.dart';
import 'app_database.dart';

class ClientRepository {
  final SyncEngine engine;
  final String deviceId;
  final _uuid = const Uuid();

  ClientRepository(this.engine, this.deviceId);

  Future<List<Map<String, Object?>>> list() async {
    final db = await AppDatabase.db;
    return db.query('clients', where: 'deleted = 0', orderBy: 'name ASC');
  }

  Future<void> save({
    String? id,
    required String name,
    String? phone,
    String? address,
  }) async {
    await _write(id ?? _uuid.v4(), {
      'name': name,
      'phone': phone,
      'address': address,
      'deleted': 0,
    });
  }

  /// حذف ناعم: الصف يفضل موجود عشان المزامنة تعرف إنه اتحذف
  Future<void> delete(String id) async {
    final db = await AppDatabase.db;
    final rows = await db.query(
      'clients',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final r = rows.first;
    await _write(id, {
      'name': r['name'],
      'phone': r['phone'],
      'address': r['address'],
      'deleted': 1,
    });
  }

  Future<void> _write(String rowId, Map<String, Object?> data) async {
    final op = Op(
      opId: _uuid.v4(),
      deviceId: deviceId,
      ts: DateTime.now().millisecondsSinceEpoch,
      table: 'clients',
      rowId: rowId,
      data: data,
    );
    await engine.appendOp(op);
    await engine.applyOp(op);
  }
}
