/// عملية تعديل واحدة، بتتكتب في ملف الجهاز وتتنقل للأجهزة التانية
class Op {
  final String opId;
  final String deviceId;
  final int ts;
  final String table;
  final String rowId;
  final Map<String, Object?> data;

  const Op({
    required this.opId,
    required this.deviceId,
    required this.ts,
    required this.table,
    required this.rowId,
    required this.data,
  });

  Map<String, Object?> toJson() => {
        'op_id': opId,
        'device_id': deviceId,
        'ts': ts,
        'table': table,
        'row_id': rowId,
        'data': data,
      };

  factory Op.fromJson(Map<String, dynamic> j) => Op(
        opId: j['op_id'] as String,
        deviceId: j['device_id'] as String,
        ts: j['ts'] as int,
        table: j['table'] as String,
        rowId: j['row_id'] as String,
        data: Map<String, Object?>.from(j['data'] as Map),
      );
}
