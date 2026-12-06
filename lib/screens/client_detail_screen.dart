import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../data/case_repository.dart';
import '../data/client_repository.dart';
import '../services/whatsapp.dart';
import '../sync/sync_engine.dart';
import '../widgets/forms.dart';
import 'case_detail_screen.dart';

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
  late final ClientRepository _clientRepo =
      ClientRepository(widget.engine, widget.deviceId);
  late final CaseRepository _caseRepo =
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
    final cases = await _caseRepo.listForClient(_id);
    if (!mounted) return;
    setState(() {
      if (rows.isNotEmpty) _client = rows.first;
      _caseList = cases;
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _editClient() async {
    final r = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => ClientFormDialog(client: _client),
    );
    if (r == null) return;
    await _clientRepo.save(
      id: _id,
      name: r['name']!,
      phone: r['phone'],
      address: r['address'],
    );
    await _reload();
  }

  Future<void> _addCase() async {
    final r = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const CaseFormDialog(),
    );
    if (r == null) return;
    await _caseRepo.save(clientId: _id, values: r);
    await _reload();
  }

  Future<void> _deleteCase(Map<String, Object?> item) async {
    final ok = await confirmDialog(
      context,
      'حذف القضية رقم ${item['case_number']}؟',
    );
    if (!ok) return;
    await _caseRepo.delete(item['id'] as String);
    await _reload();
  }

  void _openCase(Map<String, Object?> item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CaseDetailScreen(
          caseRow: item,
          clientName: (_client['name'] as String?) ?? '',
          clientPhone: (_client['phone'] as String?) ?? '',
          engine: widget.engine,
          deviceId: widget.deviceId,
        ),
      ),
    ).then((_) => _reload());
  }

  Widget _caseCard(Map<String, Object?> item) {
    final year = (item['case_year'] as String?) ?? '';
    final details = [
      item['case_type'],
      item['court'],
      item['degree'],
      item['filing_date'],
    ]
        .map((e) => (e ?? '').toString())
        .where((s) => s.isNotEmpty)
        .join(' - ');

    return Card(
      child: ListTile(
        leading: const Icon(Icons.gavel),
        title: Text(
          'قضية رقم ${item['case_number']}${year.isEmpty ? '' : ' لسنة $year'}',
        ),
        subtitle: Text('$details\nالحالة: ${item['status'] ?? ''}'),
        isThreeLine: true,
        onTap: () => _openCase(item),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _deleteCase(item),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _client;
    final phone = (c['phone'] as String?) ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(c['name'] as String? ?? ''),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat),
            tooltip: 'واتساب',
            onPressed: phone.isEmpty
                ? null
                : () async {
                    final ok = await openWhatsAppChat(phone);
                    if (!ok) _snack('تعذر فتح واتساب');
                  },
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'تعديل بيانات العميل',
            onPressed: _editClient,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCase,
        icon: const Icon(Icons.gavel),
        label: const Text('قضية جديدة'),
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
                  Text('الاسم: ${c['name'] ?? ''}'),
                  const SizedBox(height: 6),
                  Text('الهاتف: $phone'),
                  const SizedBox(height: 6),
                  Text('العنوان: ${c['address'] ?? ''}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'القضايا (${_caseList.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_caseList.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('لا توجد قضايا لهذا العميل')),
            ),
          for (final item in _caseList) _caseCard(item),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
