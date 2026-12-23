/// Web/non-IO stub: returns null/false so [AppDataRepository] falls back to
/// SharedPreferences storage on platforms without a local filesystem.
class DatasetFileCache {
  DatasetFileCache._();

  static Future<String?> readDataset(String id) async => null;

  static Future<bool> writeDataset(String id, String contents) async => false;

  static Future<void> deleteDataset(String id) async {}
}
