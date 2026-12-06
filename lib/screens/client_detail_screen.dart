import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../data/case_repository.dart';
import '../data/client_repository.dart';
import '../sync/sync_engine.dart';

class ClientDetailScreen extends StatefulWidget {
  final Map<String, Object?> client;
  final SyncEngine engine;
  final String deviceId;

  const ClientDetailScreen({
    super.key,
    required this.client,
    required this.engine,
    required this.deviceId,
  });

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  late final ClientRepository _clients =
      ClientRepository(widget.engine, widget.deviceId);
  late final CaseRepository _cases =
      CaseRepository(widget.engine, widget.deviceId);

  late Map<String, Object?> _client = widget.client;
  List<Map<String, Object?>> _caseList = [];

  String get _id => _client['id'] as String;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final db = await AppDatabase.db;
    final rows = await db.query(
      'clients',
      where: 'id = ?',
      whereArgs: [_id],
      limit: 1,
    );
    final cases = await _cases.listForClient(_id);
    if (!mounted) return;
    setState(() {
      if (rows.isNotEmpty) _client = rows.first;
      _caseList = cases;
    });
  }

  Widget _field(TextEditingController c, String label, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Future<void> _editClient() async {
    final name = TextEditingController(text: _client['name'] as String? ?? '');
    final phone =
        TextEditingController(text: _client['phone'] as String? ?? '');
    final address =
        TextEditingController(text: _client['address'] as String? ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل بيانات العميل'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(name, 'الاسم'),
            _field(phone, 'رقم الهاتف'),
            _field(address, 'العنوان'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    if (ok == true && name.text.trim().isNotEmpty) {
      await _clients.save(
        id: _id,
        name: name.text.trim(),
        phone: phone.text.trim(),
        address: address.text.trim(),
      );
      await _reload();
    }

    name.dispose();
    phone.dispose();
    address.dispose();
  }

  Future<void> _openCaseForm({Map<String, Object?>? item}) async {
    String t(String k) => item?[k] as String? ?? '';

    final number = TextEditingController(text: t('case_number'));
    final year = TextEditingController(text: t('case_year'));
    final type = TextEditingController(text: t('case_type'));
    final court = TextEditingController(text: t('court'));
    final degree = TextEditingController(text: t('degree'));
    final opponent = TextEditingController(text: t('opponent'));
    final filing = TextEditingController(text: t('filing_date'));
    final notes = TextEditingController(text: t('notes'));
    String status = t('status').isEmpty ? 'مفتوحة' : t('status');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(item == null ? 'قضية جديدة' : 'تعديل القضية'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(number, 'رقم القضية'),
                  _field(year, 'السنة'),
                  _field(type, 'نوع القضية'),
                  _field(court, 'المحكمة'),
                  _field(degree, 'درجة التقاضي'),
                  _field(opponent, 'الخصم'),
                  _field(filing, 'تاريخ الرفع (yyyy-mm-dd)'),
                  DropdownButtonFormField<String>(
                    value: status,
                    decoration: const InputDecoration(labelText: 'الحالة'),
                    items: const [
                      DropdownMenuItem(value: 'مفتوحة', child: Text('مفتوحة')),
                      DropdownMenuItem(value: 'مؤجلة', child: Text('مؤجلة')),
                      DropdownMenuItem(value: 'مغلقة', child: Text('مغلقة')),
                    ],
                    onChanged: (v) => setD(() => status = v ?? status),
                  ),
                  const SizedBox(height: 8),
                  _field(notes, 'ملاحظات', maxLines: 3),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && number.text.trim().isNotEmpty) {
      await _cases.save(
        id: item?['id'] as String?,
        clientId: _id,
        caseNumber: number.text.trim(),
        caseYear: year.text.trim(),
        caseType: type.text.trim(),
        court: court.text.trim(),
        degree: degree.text.trim(),
        opponent: opponent.text.trim(),
        status: status,
        filingDate: filing.text.trim(),
        notes: notes.text.trim(),
      );
      await _reload();
    }

    for (final c in [
      number, year, type, court, degree, opponent, filing, notes
    ]) {
      c.dispose();
    }
  }

  Future<void> _deleteCase(Map<String, Object?> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text('حذف القضية رقم ${item['case_number']}؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _cases.delete(item['id'] as String);
      await _reload();
    }
  }

  Widget _caseTile(Map<String, Object?> item) {
    final year = (item['case_year'] as String?) ?? '';
    final number = item['case_number'] as String;
    final status = (item['status'] as String?) ?? '';
    final type = (item['case_type'] as String?) ?? '';
    final court = (item['court'] as String?) ?? '';

    return Card(
      child: ListTile(
        title: Text('قضية رقم $number${year.isEmpty ? '' : ' لسنة $year'}'),
        subtitle: Text('$type - $court - $status'),
        onTap: () => _openCaseForm(item: item),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _deleteCase(item),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_client['name'] as String? ?? ''),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'تعديل العميل',
            onPressed: _editClient,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCaseForm(),
        icon: const Icon(Icons.gavel),
        label: const Text('قضية جديدة'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('الهاتف: ${_client['phone'] ?? ''}'),
                  const SizedBox(height: 4),
                  Text('العنوان: ${_client['address'] ?? ''}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'القضايا (${_caseList.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_caseList.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: Text('لا توجد قضايا لهذا العميل')),
            ),
          ..._caseList.map(_caseTile),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}