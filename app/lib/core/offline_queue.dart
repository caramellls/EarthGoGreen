import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';
import 'models.dart';

/// A scan photo that could not reach the server yet.
class PendingScan {
  const PendingScan({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.createdAt,
  });

  final String id;
  final String fileName;
  final String filePath;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'file_name': fileName,
    'file_path': filePath,
    'created_at': createdAt.toIso8601String(),
  };

  factory PendingScan.fromJson(Map<String, dynamic> json) {
    return PendingScan(
      id: (json['id'] ?? '').toString(),
      fileName: (json['file_name'] ?? 'scan.jpg').toString(),
      filePath: (json['file_path'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class OfflineFlushResult {
  const OfflineFlushResult({
    required this.uploaded,
    required this.points,
    required this.remaining,
    required this.results,
  });

  final int uploaded;
  final int points;
  final int remaining;
  final List<ScanResultModel> results;
}

/// Stores scan photos on the device and replays them when the API is reachable.
class OfflineScanQueue extends ChangeNotifier {
  OfflineScanQueue._();

  static final OfflineScanQueue instance = OfflineScanQueue._();

  final List<PendingScan> _items = [];
  bool _loaded = false;
  bool _flushing = false;

  List<PendingScan> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool get isFlushing => _flushing;

  Future<Directory> _directory() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}scan_queue');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _indexFile() async {
    final dir = await _directory();
    return File('${dir.path}${Platform.pathSeparator}queue.json');
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    if (kIsWeb) return;
    try {
      final file = await _indexFile();
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! List) return;
      _items
        ..clear()
        ..addAll(
          raw
              .whereType<Map>()
              .map(
                (item) => PendingScan.fromJson(Map<String, dynamic>.from(item)),
              )
              .where((item) => File(item.filePath).existsSync()),
        );
      notifyListeners();
    } catch (_) {
      // A corrupted index should never block scanning.
    }
  }

  Future<void> _persist() async {
    final file = await _indexFile();
    await file.writeAsString(
      jsonEncode(_items.map((item) => item.toJson()).toList()),
    );
  }

  Future<PendingScan> add(Uint8List bytes, {required String fileName}) async {
    await load();
    final dir = await _directory();
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final safeName = fileName.contains('.') ? fileName : 'scan.jpg';
    final file = File('${dir.path}${Platform.pathSeparator}$id-$safeName');
    await file.writeAsBytes(bytes, flush: true);
    final item = PendingScan(
      id: id,
      fileName: safeName,
      filePath: file.path,
      createdAt: DateTime.now(),
    );
    _items.add(item);
    await _persist();
    notifyListeners();
    return item;
  }

  Future<void> remove(PendingScan item) async {
    _items.removeWhere((entry) => entry.id == item.id);
    try {
      final file = File(item.filePath);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Ignore cleanup failures.
    }
    await _persist();
    notifyListeners();
  }

  /// Uploads queued scans in order. Stops on the first connectivity error so
  /// items are never lost, and returns how many were accepted.
  Future<OfflineFlushResult> flush(ApiClient api) async {
    if (_flushing) {
      return OfflineFlushResult(
        uploaded: 0,
        points: 0,
        remaining: count,
        results: const [],
      );
    }
    await load();
    _flushing = true;
    notifyListeners();
    var uploaded = 0;
    var points = 0;
    final results = <ScanResultModel>[];
    try {
      final snapshot = List<PendingScan>.from(_items);
      for (final item in snapshot) {
        try {
          final bytes = await File(item.filePath).readAsBytes();
          final payload = await api.uploadBytes(
            '/api/v1/scans/analyze',
            bytes,
            filename: item.fileName,
          );
          final result = ScanResultModel.fromJson(payload);
          results.add(result);
          uploaded++;
          points += result.pointsAwarded;
          await remove(item);
        } on ApiException catch (error) {
          if (error.isNetwork ||
              error.statusCode >= 500 ||
              error.isUnauthorized) {
            break;
          }
          // The server rejected this image permanently; drop it so it does
          // not block the rest of the queue.
          await remove(item);
        } on FileSystemException {
          await remove(item);
        }
      }
    } finally {
      _flushing = false;
      notifyListeners();
    }
    return OfflineFlushResult(
      uploaded: uploaded,
      points: points,
      remaining: count,
      results: results,
    );
  }
}
