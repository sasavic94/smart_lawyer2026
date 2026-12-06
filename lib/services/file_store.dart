import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// تخزين ملفات المستندات داخل مجلد التطبيق، في مجلد لكل قضية
class FileStore {
  static Future<Directory> _caseDir(String caseId) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'documents', caseId));
    await dir.create(recursive: true);
    return dir;
  }

  /// ينسخ الملف للتطبيق ويرجع اسم الملف المخزّن
  static Future<String> importFile(String caseId, String sourcePath) async {
    final stored = '${const Uuid().v4()}${p.extension(sourcePath)}';
    final dir = await _caseDir(caseId);
    await File(sourcePath).copy(p.join(dir.path, stored));
    return stored;
  }

  static Future<File> fileFor(String caseId, String storedName) async {
    final dir = await _caseDir(caseId);
    return File(p.join(dir.path, storedName));
  }

  static Future<void> open(File file) => OpenFilex.open(file.path);

  /// يفتح مكان الملف عشان تسحبه لواتساب على الكمبيوتر
  static Future<void> revealInFolder(File file) async {
    if (Platform.isWindows) {
      await Process.run('explorer.exe', ['/select,${file.path}']);
    } else {
      await OpenFilex.open(file.parent.path);
    }
  }
}
