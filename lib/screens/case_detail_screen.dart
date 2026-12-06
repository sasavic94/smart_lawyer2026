import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../data/app_database.dart';
import '../data/case_repository.dart';
import '../data/document_repository.dart';
import '../data/reminder_repository.dart';
import '../services/file_store.dart';
import '../services/whatsapp.dart';
import '../sync/sync_engine.dart';
import '../widgets/forms.dart';

const _templates = {
  'تذكير بالجلسة':
      'السلام عليكم أ/{name}، نذكرك بموعد الجلسة الخاصة بالقضية رقم {case} لسنة {year}، وموعدها القادم {date}. مع تحيات مكتب المحاماة.',
  'تحديث عن القضية':
      'السلام عليكم أ/{name}، نحيطك علماً بمستجدات القضية رقم {case} لسنة {year}. مع تحيات مكتب المحاماة.',
  'رسالة عامة': 'السلام عليكم أ/{name}، ',
};

class CaseDetailScreen extends StatefulWidget {
  final Map<String, Object?> caseRow;
  final String clientName;
  final String clientPhone;
  final SyncEngine engine;
  final String deviceId;

  const CaseDetailScreen({
    super.key,
    required this.caseRow,
    required this.clientName,
    required this.clientPhone,
    required this.engine,
    required this.deviceId,
  });

  @override
  State<CaseDetailScreen> createState() => _CaseDetailScreenState();
}

class _CaseDetailScreenState extends State<CaseDetailScreen> {
  late final CaseRepository _caseRepo =
      CaseRepository(widget.engine, widget.deviceId);
  late final DocumentRepository _docRepo =
      DocumentRepository(widget.engine, widget.deviceId);
  late final ReminderRepository _remRepo =
      ReminderRepository(widget.engine, widget.deviceId);

  late Map<String, Object?> _case = widget.caseRow;
  List<Map<String, Object?>> _docs = [];
  List<Map<String, Object?>> _rems = [];

  String get _caseId => _case['id'] as String;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final db = await AppDatabase.db;
    final rows = await db.query(
      'cases',
      where: 'id = ?',
      whereArgs: [_caseId],
      limit: 1,
    );
    final docs = await _docRepo.listForCase(_caseId);
    final rems = await _remRepo.listForCase(_caseId);
    if (!mounted) return;
    setState(() {
      if (rows.isNotEmpty) _case = rows.first;
      _docs = docs;
      _rems = rems;
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String get _caseLabel {
    final year = (_case['case_year'] as String?) ?? '';
    return '${_case['case_number']}${year.isEmpty ? '' : ' لسنة $year'}';
  }

  // ---------- القضية ----------

  Future<void> _editCase() async {
    final r = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => CaseFormDialog(item: _case),
    );
    if (r == null) return;
    await _caseRepo.save(
      id: _caseId,
      clientId: _case['client_id'] as String,
      values: r,
    );
    await _reload();
  }

  // ---------- المستندات ----------

  Future<void> _addDocument({required bool fromCamera}) async {
    String source;
    String displayName;

    if (fromCamera) {
      final shot = await ImagePicker().pickImage(source: ImageSource.camera);
      if (shot == null) return;
      source = shot.path;
      displayName = p.basename(shot.path);
    } else {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png'],
      );
      final f = res?.files.single;
      if (f == null || f.path == null) return;
      source = f.path!;
      displayName = f.name;
    }

    final info = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => DocumentInfoDialog(defaultTitle: displayName),
    );
    if (info == null) return;

    final stored = await FileStore.importFile(_caseId, source);
    await _docRepo.add(
      caseId: _caseId,
      title: info['title']!,
      docType: info['doc_type']!,
      fileName: displayName,
      storedName: stored,
    );
    await _reload();
  }

  Future<File?> _fileOf(Map<String, Object?> d) async {
    final f = await FileStore.fileFor(_caseId, d['stored_name'] as String);
    if (!await f.exists()) {
      _snack('الملف غير موجود على هذا الجهاز');
      return null;
    }
    return f;
  }

  Future<void> _openDoc(Map<String, Object?> d) async {
    final f = await _fileOf(d);
    if (f != null) await FileStore.open(f);
  }

  /// أندرويد: مشاركة مباشرة للملف (واتساب يظهر في القائمة)
  /// ويندوز: فتح مكان الملف + فتح محادثة واتساب عشان تسحبه
  Future<void> _sendDoc(Map<String, Object?> d) async {
    final f = await _fileOf(d);
    if (f == null) return;
    if (Platform.isAndroid) {
      await Share.shareXFiles([XFile(f.path)], text: d['title'] as String?);
    } else {
      await FileStore.revealInFolder(f);
      final ok = await openWhatsAppChat(
        widget.clientPhone,
        message: 'مرفق مستند: ${d['title']}',
      );
      _snack(ok
          ? 'اسحب الملف من المجلد المفتوح إلى محادثة واتساب'
          : 'تعذر فتح واتساب، تأكد من رقم العميل');
    }
  }

  Future<void> _deleteDoc(Map<String, Object?> d) async {
    final ok = await confirmDialog(context, 'حذف المستند ${d['title']}؟');
    if (!ok) return;
    await _docRepo.delete(d['id'] as String);
    await _reload();
  }

  // ---------- التنبيهات ----------

  Future<void> _addReminder([Map<String, Object?>? item]) async {
    final r = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => ReminderFormDialog(item: item),
    );
    if (r == null) return;
    await _remRepo.save(
      id: item?['id'] as String?,
      caseId: _caseId,
      title: r['title']!,
      dueAt: r['due_at']!,
      notes: r['notes'] ?? '',
    );
    await _reload();
  }

  Future<void> _toggleReminder(Map<String, Object?> item) async {
    await _remRepo.setDone(item['id'] as String, item['done'] != 1);
    await _reload();
  }

  Future<void> _deleteReminder(Map<String, Object?> item) async {
    final ok = await confirmDialog(context, 'حذف التنبيه ${item['title']}؟');
    if (!ok) return;
    await _remRepo.delete(item['id'] as String);
    await _reload();
  }

  // ---------- واتساب ----------

  Future<void> _whatsapp() async {
    final pending = _rems.where((r) => r['done'] != 1).toList();
    final nextDate = pending.isEmpty
        ? 'سيتم تحديده لاحقاً'
        : pending.first['due_at'] as String;

    final key = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'اختر قالب الرسالة',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final k in _templates.keys)
              ListTile(
                title: Text(k),
                onTap: () => Navigator.pop(ctx, k),
              ),
          ],
        ),
      ),
    );
    if (key == null) return;

    final msg = _templates[key]!
        .replaceAll('{name}', widget.clientName)
        .replaceAll('{case}', '${_case['case_number']}')
        .replaceAll('{year}', (_case['case_year'] as String?) ?? '')
        .replaceAll('{date}', nextDate);

    final ok = await openWhatsAppChat(widget.clientPhone, message: msg);
    _snack(ok
        ? 'راجع الرسالة واضغط إرسال داخل واتساب'
        : 'تعذر فتح واتساب، تأكد من رقم العميل');
  }

  // ---------- الواجهة ----------

  Widget _infoRow(String label, Object? value) {
    final text = (value ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text('$label: ${text.isEmpty ? '-' : text}'),
    );
  }

  Widget _sectionHeader(String title, List<Widget> actions) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ...actions,
        ],
      ),
    );
  }

  Widget _docCard(Map<String, Object?> d) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.description),
        title: Text('${d['title']}'),
        subtitle: Text('${d['doc_type'] ?? ''}  -  ${d['file_name'] ?? ''}'),
        onTap: () => _openDoc(d),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(Platform.isAndroid ? Icons.share : Icons.send),
              tooltip: Platform.isAndroid ? 'مشاركة' : 'إرسال عبر واتساب',
              onPressed: () => _sendDoc(d),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteDoc(d),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reminderCard(Map<String, Object?> r) {
    final done = r['done'] == 1;
    final notes = (r['notes'] as String?) ?? '';
    return Card(
      child: ListTile(
        leading: Checkbox(
          value: done,
          onChanged: (_) => _toggleReminder(r),
        ),
        title: Text(
          '${r['title']}',
          style: TextStyle(
            decoration: done ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${r['due_at']}${notes.isEmpty ? '' : '\n$notes'}',
        ),
        isThreeLine: notes.isNotEmpty,
        onTap: () => _addReminder(r),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _deleteReminder(r),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _case;
    return Scaffold(
      appBar: AppBar(
        title: Text('قضية $_caseLabel'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat),
            tooltip: 'واتساب',
            onPressed: widget.clientPhone.isEmpty ? null : _whatsapp,
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'تعديل القضية',
            onPressed: _editCase,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoRow('الموكل', widget.clientName),
                  _infoRow('الخصم', c['opponent']),
                  _infoRow('نوع القضية', c['case_type']),
                  _infoRow('المحكمة', c['court']),
                  _infoRow('درجة التقاضي', c['degree']),
                  _infoRow('الحالة', c['status']),
                  _infoRow('تاريخ الرفع', c['filing_date']),
                  _infoRow('ملاحظات', c['notes']),
                ],
              ),
            ),
          ),
          _sectionHeader('المستندات (${_docs.length})', [
            IconButton(
              icon: const Icon(Icons.upload_file),
              tooltip: 'رفع ملف',
              onPressed: () => _addDocument(fromCamera: false),
            ),
            if (Platform.isAndroid)
              IconButton(
                icon: const Icon(Icons.photo_camera),
                tooltip: 'تصوير مستند',
                onPressed: () => _addDocument(fromCamera: true),
              ),
          ]),
          if (_docs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('لا توجد مستندات لهذه القضية'),
            ),
          for (final d in _docs) _docCard(d),
          _sectionHeader('التنبيهات والجلسات (${_rems.length})', [
            IconButton(
              icon: const Icon(Icons.add_alarm),
              tooltip: 'تنبيه جديد',
              onPressed: () => _addReminder(),
            ),
          ]),
          if (_rems.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('لا توجد تنبيهات لهذه القضية'),
            ),
          for (final r in _rems) _reminderCard(r),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
