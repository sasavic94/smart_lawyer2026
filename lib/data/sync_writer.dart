import 'package:uuid/uuid.dart';

import '../sync/op.dart';
import '../sync/sync_engine.dart';

const _uuid = Uuid();

/// يسجل تعديل صف في ملف الجهاز ويطبقه محلياً
Future<void> writeRow({
  required SyncEngine engine,
  required String deviceId,
  required String table,
  required String rowId,
  required Map<String, Object?> data,
}) async {
  final op = Op(
    opId: _uuid.v4(),
    deviceId: deviceId,
    ts: DateTime.now().millisecondsSinceEpoch,
    table: table,
    rowId: rowId,
    data: data,
  );
  await engine.appendOp(op);
  await engine.applyOp(op);
}
