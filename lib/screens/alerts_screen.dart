import 'package:flutter/material.dart';

import '../data/reminder_repository.dart';
import '../sync/sync_engine.dart';

class AlertsScreen extends StatefulWidget {
  final SyncEngine engine;
  final String deviceId;

  const AlertsScreen({super.key, required this.engine, required this.deviceId});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late final ReminderRepository _repo =
      ReminderRepository(widget.engine, widget.deviceId);
  List<Map<String, Object?>> _rows = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final rows = await _repo.listPending();
    if (!mounted) return;
    setState(() => _rows = rows);
  }

  Future<void> _done(String id) async {
    await _repo.setDone(id, true);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final now = fmtDateTime(DateTime.now());
    final today = now.substring(0, 10);

    return Scaffold(
      appBar: AppBar(title: const Text('التنبيهات')),
      body: _rows.isEmpty
          ? const Center(child: Text('لا توجد تنبيهات معلقة'))
          : ListView.builder(
              itemCount: _rows.length,
              itemBuilder: (_, i) {
                final r = _rows[i];
                final due = r['due_at'] as String;
                final overdue = due.compareTo(now) < 0;
                final isToday = due.startsWith(today);
                final Color color = overdue
                    ? Colors.red
                    : (isToday ? Colors.orange : Colors.green);
                final label = overdue ? 'متأخر' : (isToday ? 'اليوم' : 'قادم');

                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ListTile(
                    leading: Icon(Icons.notifications_active, color: color),
                    title: Text('${r['title']}'),
                    subtitle: Text(
                      '$label - $due\nقضية ${r['case_number']} - ${r['client_name']}',
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.check_circle_outline),
                      tooltip: 'تم',
                      onPressed: () => _done(r['id'] as String),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
