import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Downloads PDFs from OSS and caches them locally by MD5 hash.
class PdfCacheService {
  static const _cacheDir = 'classweave_pdfs';

  /// Get the local file path for a cached PDF, downloading if needed.
  /// Returns null if download fails.
  Future<String?> getPdfPath({
    required String ossUrl,
    required String md5,
  }) async {
    final dir = await _getCacheDirectory();
    final file = File('${dir.path}/$md5.pdf');

    if (await file.exists()) {
      debugPrint('[PdfCache] Hit cache: ${file.path}');
      return file.path;
    }

    debugPrint('[PdfCache] Downloading: $ossUrl');
    try {
      final response = await http.get(Uri.parse(ossUrl));
      if (response.statusCode == 200) {
        await file.writeAsBytes(response.bodyBytes);
        debugPrint('[PdfCache] Saved ${response.bodyBytes.length} bytes -> ${file.path}');
        return file.path;
      }
      debugPrint('[PdfCache] HTTP ${response.statusCode} for $ossUrl');
    } catch (e, st) {
      debugPrint('[PdfCache] Download failed: $e\n$st');
    }

    return null;
  }

  /// Check if a PDF is already cached.
  Future<bool> isCached(String md5) async {
    final dir = await _getCacheDirectory();
    return File('${dir.path}/$md5.pdf').exists();
  }

  Future<Directory> _getCacheDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${appDir.path}/$_cacheDir');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    return cacheDir;
  }
}

final pdfCacheService = PdfCacheService();
