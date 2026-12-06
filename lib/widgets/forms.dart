import 'package:flutter/material.dart';

import '../data/reminder_repository.dart';

Widget appField(
  TextEditingController c,
  String label, {
  int maxLines = 1,
  TextInputType? keyboard,
  String? error,
  Widget? suffix,
  bool readOnly = false,
  VoidCallback? onTap,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      maxLines: maxLines,
      keyboardType: keyboard,
      readOnly: readOnly,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        suffixIcon: suffix,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

Future<bool> confirmDialog(BuildContext context, String message) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('تأكيد'),
        ),
      ],
    ),
  );
  return ok == true;
}

class ClientFormDialog extends StatefulWidget {
  final Map<String, Object?>? client;

  const ClientFormDialog({super.key, this.client});

  @override
  State<ClientFormDialog> createState() => _ClientFormDialogState();
}

class _ClientFormDialogState extends State<ClientFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final c = widget.client;
    _name = TextEditingController(text: c?['name'] as String? ?? '');
    _phone = TextEditingController(text: c?['phone'] as String? ?? '');
    _address = TextEditingController(text: c?['address'] as String? ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = 'الاسم مطلوب');
      return;
    }
    Navigator.pop(context, <String, String>{
      'name': _name.text.trim(),
      'phone': _phone.text.trim(),
      'address': _address.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.client == null ? 'عميل جديد' : 'تعديل بيانات العميل'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              appField(_name, 'الاسم', error: _nameError),
              appField(_phone, 'رقم الهاتف', keyboard: TextInputType.phone),
              appField(_address, 'العنوان'),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _save, child: const Text('حفظ')),
      ],
    );
  }
}

class CaseFormDialog extends StatefulWidget {
  final Map<String, Object?>? item;

  const CaseFormDialog({super.key, this.item});

  @override
  State<CaseFormDialog> createState() => _CaseFormDialogState();
}

class _CaseFormDialogState extends State<CaseFormDialog> {
  static const _statuses = ['مفتوحة', 'مؤجلة', 'مغلقة'];
  static const _keys = [
    'case_number',
    'case_year',
    'case_type',
    'court',
    'degree',
    'opponent',
    'filing_date',
    'notes',
  ];

  final Map<String, TextEditingController> _c = {};
  late String _status;
  String? _numberError;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    for (final k in _keys) {
      _c[k] = TextEditingController(text: item?[k] as String? ?? '');
    }
    final s = item?['status'] as String? ?? '';
    _status = _statuses.contains(s) ? s : _statuses.first;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_c['filing_date']!.text) ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    final m = picked.month.toString().padLeft(2, '0');
    final d = picked.day.toString().padLeft(2, '0');
    _c['filing_date']!.text = '${picked.year}-$m-$d';
  }

  void _save() {
    if (_c['case_number']!.text.trim().isEmpty) {
      setState(() => _numberError = 'رقم القضية مطلوب');
      return;
    }
    final result = <String, String>{'status': _status};
    for (final k in _keys) {
      result[k] = _c[k]!.text.trim();
    }
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item == null ? 'قضية جديدة' : 'تعديل القضية'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              appField(_c['case_number']!, 'رقم القضية', error: _numberError),
              appField(_c['case_year']!, 'السنة',
                  keyboard: TextInputType.number),
              appField(_c['case_type']!, 'نوع القضية'),
              appField(_c['court']!, 'المحكمة'),
              appField(_c['degree']!, 'درجة التقاضي'),
              appField(_c['opponent']!, 'الخصم'),
              appField(
                _c['filing_date']!,
                'تاريخ الرفع',
                readOnly: true,
                onTap: _pickDate,
                suffix: const Icon(Icons.calendar_today),
              ),
              DropdownButtonFormField<String>(
                value: _status,
                decoration: const InputDecoration(
                  labelText: 'الحالة',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final s in _statuses)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
              const SizedBox(height: 10),
              appField(_c['notes']!, 'ملاحظات', maxLines: 3),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _save, child: const Text('حفظ')),
      ],
    );
  }
}

/// بيانات المستند بعد اختيار الملف: الاسم والنوع
class DocumentInfoDialog extends StatefulWidget {
  final String defaultTitle;

  const DocumentInfoDialog({super.key, required this.defaultTitle});

  @override
  State<DocumentInfoDialog> createState() => _DocumentInfoDialogState();
}

class _DocumentInfoDialogState extends State<DocumentInfoDialog> {
  static const docTypes = [
    'عقد',
    'توكيل',
    'مذكرة',
    'حكم',
    'إعلان',
    'إيصال',
    'أخرى',
  ];

  late final TextEditingController _title;
  String _type = docTypes.first;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.defaultTitle);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('بيانات المستند'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            appField(_title, 'اسم المستند'),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(
                labelText: 'نوع المستند',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final t in docTypes)
                  DropdownMenuItem(value: t, child: Text(t)),
              ],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, <String, String>{
            'title': _title.text.trim().isEmpty
                ? widget.defaultTitle
                : _title.text.trim(),
            'doc_type': _type,
          }),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

/// تنبيه أو موعد جلسة: عنوان وتاريخ ووقت وملاحظات
class ReminderFormDialog extends StatefulWidget {
  final Map<String, Object?>? item;

  const ReminderFormDialog({super.key, this.item});

  @override
  State<ReminderFormDialog> createState() => _ReminderFormDialogState();
}

class _ReminderFormDialogState extends State<ReminderFormDialog> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  late DateTime _date;
  late TimeOfDay _time;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    final due = DateTime.tryParse((item?['due_at'] as String?) ?? '') ??
        DateTime.now().add(const Duration(days: 1));
    _date = DateTime(due.year, due.month, due.day);
    _time = TimeOfDay(hour: due.hour, minute: due.minute);
    _title = TextEditingController(text: item?['title'] as String? ?? '');
    _notes = TextEditingController(text: item?['notes'] as String? ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  void _save() {
    if (_title.text.trim().isEmpty) {
      setState(() => _titleError = 'العنوان مطلوب');
      return;
    }
    final dt = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );
    Navigator.pop(context, <String, String>{
      'title': _title.text.trim(),
      'due_at': fmtDateTime(dt),
      'notes': _notes.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item == null ? 'تنبيه جديد' : 'تعديل التنبيه'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              appField(_title, 'العنوان (مثال: جلسة مرافعة)',
                  error: _titleError),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                          '${_date.year}-${_two(_date.month)}-${_two(_date.day)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time),
                      label: Text(_time.format(context)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              appField(_notes, 'ملاحظات', maxLines: 2),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _save, child: const Text('حفظ')),
      ],
    );
  }
}
