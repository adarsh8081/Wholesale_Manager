import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';

class StorageStats {
  const StorageStats({
    required this.totalBytes,
    required this.billBytes,
    required this.productBytes,
    required this.profileBytes,
    required this.backupBytes,
    required this.itemCount,
  });

  final int totalBytes;
  final int billBytes;
  final int productBytes;
  final int profileBytes;
  final int backupBytes;
  final int itemCount;

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// WhatsApp-style app-private local storage manager.
/// Keeps private copies of every bill photo, product photo, profile avatar,
/// generated PDF, and local backup snapshot inside `WholesaleMedia/`.
class LocalVaultService {
  LocalVaultService(this._db);

  final AppDatabase _db;

  Future<Directory> _folderFor(String entityType) async {
    final docs = await getApplicationDocumentsDirectory();
    final sub = switch (entityType) {
      'bill' || 'purchase' => 'bills',
      'product' => 'products',
      'profile' => 'profiles',
      'backup' => 'backups',
      _ => 'scans',
    };
    final dir = Directory(p.join(docs.path, 'WholesaleMedia', sub));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Copies an image/file into the app-private vault and logs it in `media_attachments`.
  Future<MediaAttachment> saveFile({
    required File source,
    required String entityType,
    required String kind,
    int? entityId,
    String? title,
    String? extractedText,
  }) async {
    final dir = await _folderFor(entityType);
    final ext = p.extension(source.path).isEmpty
        ? '.jpg'
        : p.extension(source.path);
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final destPath = p.join(dir.path, '${entityType}_$stamp$ext');
    final copied = await source.copy(destPath);
    final bytes = await copied.length();

    final id = await _db
        .into(_db.mediaAttachments)
        .insert(
          MediaAttachmentsCompanion.insert(
            entityType: entityType,
            entityId: Value(entityId),
            filePath: copied.path,
            kind: kind,
            title: Value(title),
            extractedText: Value(extractedText),
            sizeBytes: Value(bytes),
            createdAt: stamp,
          ),
        );
    return (_db.select(
      _db.mediaAttachments,
    )..where((m) => m.id.equals(id))).getSingle();
  }

  /// Saves generated PDF bytes directly into `WholesaleMedia/bills/`.
  Future<MediaAttachment> savePdf({
    required Uint8List bytes,
    required String filename,
    required String entityType,
    int? entityId,
  }) async {
    final dir = await _folderFor(entityType);
    final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final file = File(p.join(dir.path, '${stamp}_$safeName'));
    await file.writeAsBytes(bytes, flush: true);

    final id = await _db
        .into(_db.mediaAttachments)
        .insert(
          MediaAttachmentsCompanion.insert(
            entityType: entityType,
            entityId: Value(entityId),
            filePath: file.path,
            kind: 'pdf',
            title: Value(filename),
            sizeBytes: Value(bytes.length),
            createdAt: stamp,
          ),
        );
    return (_db.select(
      _db.mediaAttachments,
    )..where((m) => m.id.equals(id))).getSingle();
  }

  /// Saves a timestamped `.db` snapshot inside the app's own `backups/` folder.
  Future<MediaAttachment> saveInternalBackup() async {
    await _db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    final dbFile = await AppDatabase.databaseFile();
    final dir = await _folderFor('backup');
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final target = File(p.join(dir.path, 'backup_$stamp.db'));
    await dbFile.copy(target.path);
    final size = await target.length();

    final id = await _db
        .into(_db.mediaAttachments)
        .insert(
          MediaAttachmentsCompanion.insert(
            entityType: 'backup',
            filePath: target.path,
            kind: 'backup',
            title: Value(
              'Local Snapshot ${DateTime.now().toLocal().toString().substring(0, 16)}',
            ),
            sizeBytes: Value(size),
            createdAt: stamp,
          ),
        );
    return (_db.select(
      _db.mediaAttachments,
    )..where((m) => m.id.equals(id))).getSingle();
  }

  Stream<List<MediaAttachment>> watchMedia({String? entityType}) {
    final q = _db.select(_db.mediaAttachments)
      ..orderBy([(m) => OrderingTerm.desc(m.createdAt)]);
    if (entityType != null) {
      q.where((m) => m.entityType.equals(entityType));
    }
    return q.watch();
  }

  Future<void> deleteAttachment(MediaAttachment item) async {
    final f = File(item.filePath);
    if (await f.exists()) {
      await f.delete();
    }
    await (_db.delete(
      _db.mediaAttachments,
    )..where((m) => m.id.equals(item.id))).go();
  }

  Future<StorageStats> computeStats() async {
    final rows = await _db.select(_db.mediaAttachments).get();
    var bills = 0;
    var products = 0;
    var profiles = 0;
    var backups = 0;
    var total = 0;

    for (final r in rows) {
      total += r.sizeBytes;
      switch (r.entityType) {
        case 'bill' || 'purchase' || 'scan':
          bills += r.sizeBytes;
        case 'product':
          products += r.sizeBytes;
        case 'profile':
          profiles += r.sizeBytes;
        case 'backup':
          backups += r.sizeBytes;
      }
    }

    return StorageStats(
      totalBytes: total,
      billBytes: bills,
      productBytes: products,
      profileBytes: profiles,
      backupBytes: backups,
      itemCount: rows.length,
    );
  }
}

final localVaultServiceProvider = Provider<LocalVaultService>((ref) {
  return LocalVaultService(ref.watch(appDatabaseProvider));
});

final mediaVaultStreamProvider = StreamProvider<List<MediaAttachment>>((ref) {
  return ref.watch(localVaultServiceProvider).watchMedia();
});
