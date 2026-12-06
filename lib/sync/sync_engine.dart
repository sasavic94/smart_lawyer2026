import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../data/app_database.dart';
import 'merge_rule.dart';
import 'op.dart';

const _allowedTables = {'clients', 'cases', 'documents', 'reminders'};

class SyncEngine {
  final String syncDir;

  SyncEngine(this.syncDir);

  Future<void> appendOp(Op op) async {
    final dir = Directory(syncDir);
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'ops_${op.deviceId}.jsonl'));
    await file.writeAsString(
      '${jsonEncode(op.toJson())}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  Future<int> pullAndApply(String myDeviceId) async {
    final dir = Directory(syncDir);
    if (!await dir.exists()) return 0;

    final db = await AppDatabase.db;
    int applied = 0;

    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.startsWith('ops_') || !name.endsWith('.jsonl')) continue;
      if (name == 'ops_$myDeviceId.jsonl') continue;

      final lines = await entity.readAsLines();
      for (final line in lines) {
        if (line.trim().isEmpty) continue;

        final Op op;
        try {
          op = Op.fromJson(jsonDecode(line) as Map<String, dynamic>);
        } catch (_) {
          continue;
        }

        final seen = await db.query(
          'applied_ops',
          where: 'op_id = ?',
          whereArgs: [op.opId],
          limit: 1,
        );
        if (seen.isNotEmpty) continue;

        await applyOp(op);
        applied++;
      }
    }
    return applied;
  }

  Future<void> applyOp(Op op) async {
    if (!_allowedTables.contains(op.table)) return;
    final db = await AppDatabase.db;

    await db.transaction((txn) async {
      final rows = await txn.query(
        op.table,
        where: 'id = ?',
        whereArgs: [op.rowId],
        limit: 1,
      );
      final local = rows.isEmpty ? null : rows.first;

      final ok = shouldApply(
        localTs: local?['updated_at'] as int?,
        localDevice: local?['updated_by'] as String?,
        incomingTs: op.ts,
        incomingDevice: op.deviceId,
      );

      if (ok) {
        await txn.insert(
          op.table,
          {
            ...op.data,
            'id': op.rowId,
            'updated_at': op.ts,
            'updated_by': op.deviceId,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.insert(
        'applied_ops',
        {'op_id': op.opId},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    });
  }
}
