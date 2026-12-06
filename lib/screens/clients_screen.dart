import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/app_database.dart';
import '../data/client_repository.dart';
import '../data/reminder_repository.dart';
import '../services/whatsapp.dart';
import '../sync/sync_engine.dart';
import '../widgets/forms.dart';
import 'alerts_screen.dart';
import 'client_detail_screen.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  ClientRepository? _repo;
  SyncEngine? _engine;
  String _deviceId = '';
  String? _error;
  String _query = '';
  int _alertCount = 0;
  List<Map<String, Object?>> _clients = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _deviceId = await AppDatabase.deviceId();
      final Directory base = Platform.isAndroid
          ? (await getExternalStorageDirectory() ??
              await getApplicationDocumentsDirectory())
          : await getApplicationDocumentsDirectory();
      _engine = SyncEngine(p.join(base.path, 'sync'));
      _repo = ClientRepository(_engine!, _deviceId);
      await _reload();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() {});
  }

  Future<void> _reload() async {
    if (_repo == null) return;
    final list = await _repo!.list();
    final count = await ReminderRepository(_engine!, _deviceId).countDue();
    if (mounted) {
      setState(() {
        _clients = list;
        _alertCount = count;
      });
    }
  }

  List<Map<String, Object?>> get _visible {
    final q = _query.trim();
    if (q.isEmpty) return _clients;
    return _clients.where((c) {
      final name = (c['name'] as String?) ?? '';
      final phone = (c['phone'] as String?) ?? '';
      return name.contains(q) || phone.contains(q);
    }).toList();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _addOrEdit([Map<String, Object?>? client]) async {
    final r = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => ClientFormDialog(client: client),
    );
    if (r == null || _repo == null) return;
    await _repo!.save(
      id: client?['id'] as String?,
      name: r['name']!,
      phone: r['phone'],
      address: r['address'],
    );
    await _reload();
  }

  Future<void> _delete(Map<String, Object?> c) async {
    final ok = await confirmDialog(context, 'حذف العميل ${c['name']}؟');
    if (!ok || _repo == null) return;
    await _repo!.delete(c['id'] as String);
    await _reload();
  }

  Future<void> _sync() async {
    if (_engine == null) return;
    final n = await _engine!.pullAndApply(_deviceId);
    await _reload();
    _snack('تم تطبيق $n تعديل جديد');
  }

  void _open(Map<String, Object?> c) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClientDetailScreen(
          client: c,
          engine: _engine!,
          deviceId: _deviceId,
        ),
      ),
    ).then((_) => _reload());
  }

  void _openAlerts() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AlertsScreen(engine: _engine!, deviceId: _deviceId),
      ),
    ).then((_) => _reload());
  }

  Future<void> _whatsapp(Map<String, Object?> c) async {
    final ok = await openWhatsAppChat((c['phone'] as String?) ?? '');
    if (!ok) _snack('لا يوجد رقم صالح لهذا العميل');
  }

  @override
  Widget build(BuildContext context) {
    final ready = _repo != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Lawyer - العملاء'),
        actions: [
          Badge.count(
            count: _alertCount,
            isLabelVisible: _alertCount > 0,
            child: IconButton(
              icon: const Icon(Icons.notifications),
              tooltip: 'التنبيهات',
              onPressed: ready ? _openAlerts : null,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'مزامنة',
            onPressed: ready ? _sync : null,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: ready ? () => _addOrEdit() : null,
        icon: const Icon(Icons.person_add),
        label: const Text('عميل جديد'),
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_repo == null) {
      if (_error != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              'حدث خطأ أثناء التشغيل:\n$_error',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    final list = _visible;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'بحث بالاسم أو رقم الهاتف',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('لا يوجد عملاء'))
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final c = list[i];
                    final hasPhone =
                        ((c['phone'] as String?) ?? '').isNotEmpty;
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person)),
                        title: Text(c['name'] as String),
                        subtitle: Text(
                          '${c['phone'] ?? ''}  ${c['address'] ?? ''}'.trim(),
                        ),
                        onTap: () => _open(c),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chat),
                              tooltip: 'واتساب',
                              onPressed:
                                  hasPhone ? () => _whatsapp(c) : null,
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () => _addOrEdit(c),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(c),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
