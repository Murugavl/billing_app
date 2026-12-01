// Local JSON backup export and restore.
import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/app_database.dart';
import 'backup_repository.dart';

class BackupService {
  static const String _keyLastBackup = 'last_backup_timestamp';

  static Future<String> generateBackupJson(AppDatabase db) {
    return BackupRepository(db).exportDatabaseToJson();
  }

  static Future<void> exportAndShareBackup(AppDatabase db) async {
    final jsonStr = await generateBackupJson(db);
    final filename =
        'rasidhu_backup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json';

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$filename');
    await file.writeAsString(jsonStr);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Rasidhu Data Backup ($filename)',
      ),
    );

    await recordBackupDone();
  }

  static Future<bool> restoreFromBackupJson(
    AppDatabase db,
    String jsonStr,
  ) async {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup payload file');
    }
    await BackupRepository(db).restoreDatabaseFromJson(jsonStr);
    return true;
  }

  static Future<void> recordBackupDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLastBackup, DateTime.now().toIso8601String());
  }

  static Future<DateTime?> getLastBackupDate() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_keyLastBackup);
    if (str == null) return null;
    return DateTime.tryParse(str);
  }
}
