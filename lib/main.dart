import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'data/app_database.dart';
import 'data/client_repository.dart';
import 'sync/sync_engine.dart';

void main() => runApp(const SmartLawyerApp());

class SmartLawyerApp extends StatelessWidget {
  const SmartLawyerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Lawyer',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1F2A44),
        useMaterial3: true,
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const ClientsScreen(),
    );
  }
}

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  ClientRepository? repo;
  SyncEngine? engine;
  String deviceId = '';
  String? error;
  List<Map<String, Object?>> clients = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      deviceId = await AppDatabase.deviceId();

      // على Android بنستخدم المساحة الخارجية، وعلى الديسك توب مجلد المستندات
      final Directory base;
      if (Platform.isAndroid) {
        base = await getExternalStorageDirectory() ??
            await getApplicationDocumentsDirectory();
      } else {
        base = await getApplicationDocumentsDirectory();
      }

      engine = SyncEngine(p.join(base.path, 'sync'));
      repo = ClientRepository(engine!, deviceId);
      await _reload();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() {});
  }

  Future<void> _reload() async {
    if (repo == null) return;
    final list = await repo!.list();
    if (mounted) setState(() => clients = list);
  }

  Future<void> _sync() async {
    if (engine == null) return;
    final n = await engine!.pullAndApply(deviceId);
    await _reload();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تطبيق $n تعديل جديد')),
      );
    }
  }

  Future<void> _openForm({Map<String, Object?>? client}) async {
    final name = TextEditingController(text: client?['name'] as String? ?? '');
    final phone =
        TextEditingController(text: client?['phone'] as String? ?? '');
    final address =
        TextEditingController(text: client?['address'] as String? ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(client == null ? 'عميل جديد' : 'تعديل العميل'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'الاسم'),
            ),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الهاتف'),
            ),
            TextField(
              controller: address,
              decoration: const InputDecoration(labelText: 'العنوان'),
            ),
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

    if (saved == true && name.text.trim().isNotEmpty) {
      await repo!.save(
        id: client?['id'] as String?,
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

  Future<void> _confirmDelete(Map<String, Object?> c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text('حذف العميل ${c['name']}؟'),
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
      await repo!.delete(c['id'] as String);
      await _reload();
    }
  }

  Widget _buildBody() {
    if (repo == null) {
      if (error != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              'حدث خطأ أثناء التشغيل:\n$error',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    if (clients.isEmpty) {
      return const Center(child: Text('لا يوجد عملاء بعد'));
    }

    return ListView.builder(
      itemCount: clients.length,
      itemBuilder: (ctx, i) {
        final c = clients[i];
        return ListTile(
          title: Text(c['name'] as String),
          subtitle: Text((c['phone'] as String?) ?? ''),
          onTap: () => _openForm(client: c),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(c),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Lawyer - العملاء'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'مزامنة',
            onPressed: repo == null ? null : _sync,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: repo == null ? null : () => _openForm(),
        child: const Icon(Icons.person_add),
      ),
      body: _buildBody(),
    );
  }
}