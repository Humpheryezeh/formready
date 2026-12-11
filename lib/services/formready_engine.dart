import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProcessedRecord {
  ProcessedRecord({
    required this.id,
    required this.toolName,
    required this.fileName,
    required this.filePath,
    required this.originalBytes,
    required this.outputBytes,
    required this.createdAtIso,
    required this.note,
  });

  final String id;
  final String toolName;
  final String fileName;
  final String filePath;
  final int originalBytes;
  final int outputBytes;
  final String createdAtIso;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'toolName': toolName,
        'fileName': fileName,
        'filePath': filePath,
        'originalBytes': originalBytes,
        'outputBytes': outputBytes,
        'createdAtIso': createdAtIso,
        'note': note,
      };

  factory ProcessedRecord.fromJson(Map<String, dynamic> json) {
    return ProcessedRecord(
      id: json['id'] as String? ?? '',
      toolName: json['toolName'] as String? ?? 'Tool',
      fileName: json['fileName'] as String? ?? 'output',
      filePath: json['filePath'] as String? ?? '',
      originalBytes: (json['originalBytes'] as num?)?.toInt() ?? 0,
      outputBytes: (json['outputBytes'] as num?)?.toInt() ?? 0,
      createdAtIso:
          json['createdAtIso'] as String? ?? DateTime.now().toIso8601String(),
      note: json['note'] as String? ?? '',
    );
  }
}

class ImageCompressionResult {
  ImageCompressionResult({
    required this.outputFile,
    required this.originalBytes,
    required this.outputBytes,
    required this.targetBytes,
    required this.targetReached,
    required this.qualityUsed,
    required this.width,
    required this.height,
    required this.message,
  });

  final File outputFile;
  final int originalBytes;
  final int outputBytes;
  final int targetBytes;
  final bool targetReached;
  final int qualityUsed;
  final int width;
  final int height;
  final String message;

  double get reductionPercent {
    if (originalBytes <= 0) return 0;
    final pct = ((originalBytes - outputBytes) / originalBytes) * 100;
    return pct < 0 ? 0 : pct;
  }
}

class FormReadyEngine {
  FormReadyEngine._();

  static const String _historyKey = 'formready_history_v1';

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }

  static Future<Directory> getOutputDirectory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/formready_outputs');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<Directory> getTempWorkDirectory() async {
    final temp = await getTemporaryDirectory();
    final dir = Directory('${temp.path}/formready_work');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<void> clearTempFiles() async {
    final dir = await getTempWorkDirectory();
    if (await dir.exists()) {
      await for (final entity in dir.list()) {
        try {
          await entity.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  static Future<List<ProcessedRecord>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_historyKey) ?? [];
    final records = <ProcessedRecord>[];
    for (final item in raw) {
      try {
        records.add(
          ProcessedRecord.fromJson(jsonDecode(item) as Map<String, dynamic>),
        );
      } catch (_) {}
    }
    return records;
  }

  static Future<void> saveHistoryRecord(ProcessedRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await loadHistory();
    current.insert(0, record);
    final trimmed = current.take(50).map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList(_historyKey, trimmed);
  }

  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }

  /// Compresses an image iteratively toward [targetKb] using quality binary search
  /// and progressive dimension scaling when needed, without falsifying output size.
  static Future<ImageCompressionResult> compressImageToTarget({
    required File sourceFile,
    required int targetKb,
    required bool keepPngIfPossible,
  }) async {
    final rawBytes = await sourceFile.readAsBytes();
    final originalBytes = rawBytes.length;
    final targetBytes = targetKb * 1024;

    final decoded = await compute(_decodeAndOrientImage, rawBytes);
    if (decoded == null) {
      throw Exception('Could not decode the selected image.');
    }

    int currentWidth = decoded.width;
    int currentHeight = decoded.height;
    Uint8List bestBytes = rawBytes;
    int bestQuality = 90;
    bool reached = originalBytes <= targetBytes;

    // Limit extreme initial resolutions (> 2400px) to protect low-RAM phones
    const int maxInitialSide = 2400;
    if (currentWidth > maxInitialSide || currentHeight > maxInitialSide) {
      final ratio = currentWidth > currentHeight
          ? maxInitialSide / currentWidth
          : maxInitialSide / currentHeight;
      currentWidth = (currentWidth * ratio).round().clamp(120, maxInitialSide);
      currentHeight =
          (currentHeight * ratio).round().clamp(120, maxInitialSide);
    }

    final format = keepPngIfPossible ? CompressFormat.png : CompressFormat.jpeg;

    for (int scaleStep = 0; scaleStep < 6; scaleStep++) {
      int low = 12;
      int high = 95;
      Uint8List? stepBest;
      int stepBestQuality = 70;

      while (low <= high) {
        final mid = (low + high) ~/ 2;
        final candidate = await FlutterImageCompress.compressWithList(
          rawBytes,
          minWidth: currentWidth,
          minHeight: currentHeight,
          quality: mid,
          format: format,
          autoCorrectionAngle: true,
        );

        if (candidate.length <= targetBytes) {
          stepBest = candidate;
          stepBestQuality = mid;
          low = mid + 1; // Try higher quality while staying <= targetBytes
        } else {
          if (stepBest == null || candidate.length < bestBytes.length) {
            bestBytes = candidate;
            bestQuality = mid;
          }
          high = mid - 1;
        }
      }

      if (stepBest != null) {
        bestBytes = stepBest;
        bestQuality = stepBestQuality;
        reached = true;
        break;
      }

      // Reduce dimensions by 20% for next pass if still above target
      if (currentWidth <= 180 || currentHeight <= 180) {
        break;
      }
      currentWidth = (currentWidth * 0.8).round().clamp(160, 4000);
      currentHeight = (currentHeight * 0.8).round().clamp(160, 4000);
    }

    final finalDecoded = await compute(_decodeAndOrientImage, bestBytes);
    final finalW = finalDecoded?.width ?? currentWidth;
    final finalH = finalDecoded?.height ?? currentHeight;

    final outDir = await getOutputDirectory();
    final ext = keepPngIfPossible ? 'png' : 'jpg';
    final fileName =
        'FormReady_${targetKb}KB_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final outFile = File('${outDir.path}/$fileName');
    await outFile.writeAsBytes(bestBytes, flush: true);

    final actualBytes = bestBytes.length;
    final actuallyUnderTarget = actualBytes <= targetBytes;

    final message = actuallyUnderTarget
        ? 'Target met: ${formatBytes(actualBytes)} (within ${targetKb} KB limit).'
        : 'Closest readable result is ${formatBytes(actualBytes)}. '
            'The ${targetKb} KB target could not be reached without severe quality loss—try JPG format or a slightly higher KB limit.';

    await saveHistoryRecord(
      ProcessedRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        toolName: 'Image Compressor',
        fileName: fileName,
        filePath: outFile.path,
        originalBytes: originalBytes,
        outputBytes: actualBytes,
        createdAtIso: DateTime.now().toIso8601String(),
        note: 'Target ${targetKb} KB -> ${formatBytes(actualBytes)}',
      ),
    );

    return ImageCompressionResult(
      outputFile: outFile,
      originalBytes: originalBytes,
      outputBytes: actualBytes,
      targetBytes: targetBytes,
      targetReached: actuallyUnderTarget,
      qualityUsed: bestQuality,
      width: finalW,
      height: finalH,
      message: message,
    );
  }

  /// Crops to center/adjusted framing, resizes to exact pixel dimensions, and compresses.
  static Future<ImageCompressionResult> processPassportPhoto({
    required File sourceFile,
    required int targetWidthPx,
    required int targetHeightPx,
    required double zoomFactor,
    required double offsetX,
    required double offsetY,
    required int maxKb,
  }) async {
    final rawBytes = await sourceFile.readAsBytes();
    final originalBytes = rawBytes.length;

    final processedBytes = await compute(
      _cropAndResizePassportIsolate,
      _PassportParams(
        rawBytes: rawBytes,
        targetWidth: targetWidthPx,
        targetHeight: targetHeightPx,
        zoom: zoomFactor,
        offsetX: offsetX,
        offsetY: offsetY,
      ),
    );

    if (processedBytes == null) {
      throw Exception('Failed to crop and resize photograph.');
    }

    final tempDir = await getTempWorkDirectory();
    final tempCropped = File(
      '${tempDir.path}/passport_crop_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await tempCropped.writeAsBytes(processedBytes, flush: true);

    final result = await compressImageToTarget(
      sourceFile: tempCropped,
      targetKb: maxKb,
      keepPngIfPossible: false,
    );

    final outDir = await getOutputDirectory();
    final finalName =
        'Passport_${targetWidthPx}x${targetHeightPx}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final finalFile = await result.outputFile.copy('${outDir.path}/$finalName');

    await saveHistoryRecord(
      ProcessedRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        toolName: 'Passport Photo Studio',
        fileName: finalName,
        filePath: finalFile.path,
        originalBytes: originalBytes,
        outputBytes: await finalFile.length(),
        createdAtIso: DateTime.now().toIso8601String(),
        note: '${targetWidthPx}x${targetHeightPx}px • ${formatBytes(await finalFile.length())}',
      ),
    );

    return ImageCompressionResult(
      outputFile: finalFile,
      originalBytes: originalBytes,
      outputBytes: await finalFile.length(),
      targetBytes: maxKb * 1024,
      targetReached: (await finalFile.length()) <= maxKb * 1024,
      qualityUsed: result.qualityUsed,
      width: targetWidthPx,
      height: targetHeightPx,
      message: result.message,
    );
  }

  /// Enhances signature contrast/brightness, resizes, and exports as JPG or PNG.
  static Future<ImageCompressionResult> processSignature({
    required File sourceFile,
    required int targetWidthPx,
    required double contrast,
    required double brightness,
    required bool highContrastInk,
    required bool exportAsPng,
    required int targetKb,
  }) async {
    final rawBytes = await sourceFile.readAsBytes();
    final originalBytes = rawBytes.length;

    final enhancedBytes = await compute(
      _enhanceSignatureIsolate,
      _SignatureParams(
        rawBytes: rawBytes,
        targetWidth: targetWidthPx,
        contrast: contrast,
        brightness: brightness,
        highContrastInk: highContrastInk,
        exportAsPng: exportAsPng,
      ),
    );

    if (enhancedBytes == null) {
      throw Exception('Could not process signature image.');
    }

    final tempDir = await getTempWorkDirectory();
    final ext = exportAsPng ? 'png' : 'jpg';
    final tempFile = File(
      '${tempDir.path}/sig_work_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    await tempFile.writeAsBytes(enhancedBytes, flush: true);

    final compressed = await compressImageToTarget(
      sourceFile: tempFile,
      targetKb: targetKb,
      keepPngIfPossible: exportAsPng,
    );

    final outDir = await getOutputDirectory();
    final fileName =
        'Signature_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final finalFile = await compressed.outputFile.copy('${outDir.path}/$fileName');
    final finalSize = await finalFile.length();

    await saveHistoryRecord(
      ProcessedRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        toolName: 'Signature Editor',
        fileName: fileName,
        filePath: finalFile.path,
        originalBytes: originalBytes,
        outputBytes: finalSize,
        createdAtIso: DateTime.now().toIso8601String(),
        note: '${ext.toUpperCase()} • ${formatBytes(finalSize)}',
      ),
    );

    return ImageCompressionResult(
      outputFile: finalFile,
      originalBytes: originalBytes,
      outputBytes: finalSize,
      targetBytes: targetKb * 1024,
      targetReached: finalSize <= targetKb * 1024,
      qualityUsed: compressed.qualityUsed,
      width: compressed.width,
      height: compressed.height,
      message: compressed.message,
    );
  }

  /// Generates a multi-page PDF from ordered image files.
  static Future<File> createPdfFromImages({
    required List<File> imageFiles,
    required PdfPageFormat pageFormat,
    required bool landscape,
    required bool fitToPage,
  }) async {
    final doc = pw.Document();
    final effectiveFormat =
        landscape ? pageFormat.landscape : pageFormat.portrait;

    int totalInputBytes = 0;

    for (final file in imageFiles) {
      final bytes = await file.readAsBytes();
      totalInputBytes += bytes.length;
      final normalized = await compute(_normalizeForPdfIsolate, bytes);
      final pdfImage = pw.MemoryImage(normalized ?? bytes);

      doc.addPage(
        pw.Page(
          pageFormat: effectiveFormat,
          margin: const pw.EdgeInsets.all(20),
          build: (pw.Context context) {
            return pw.Center(
              child: pw.Image(
                pdfImage,
                fit: fitToPage ? pw.BoxFit.contain : pw.BoxFit.none,
              ),
            );
          },
        ),
      );
    }

    final pdfBytes = await doc.save();
    final outDir = await getOutputDirectory();
    final fileName =
        'FormReady_Doc_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final outFile = File('${outDir.path}/$fileName');
    await outFile.writeAsBytes(pdfBytes, flush: true);

    await saveHistoryRecord(
      ProcessedRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        toolName: 'Image to PDF',
        fileName: fileName,
        filePath: outFile.path,
        originalBytes: totalInputBytes,
        outputBytes: pdfBytes.length,
        createdAtIso: DateTime.now().toIso8601String(),
        note: '${imageFiles.length} page(s) • ${formatBytes(pdfBytes.length)}',
      ),
    );

    return outFile;
  }

  /// Compresses a PDF by rasterizing pages at controlled DPI & JPEG quality,
  /// then validates that the output PDF renders cleanly.
  static Future> compressPdf({
    required File sourcePdf,
    required double dpi,
    required int jpegQuality,
    int? targetKb,
  }) async {
    final originalBytes = await sourcePdf.readAsBytes();
    final doc = pw.Document();
    int pageCount = 0;

    await for (final page in Printing.raster(originalBytes, dpi: dpi)) {
      pageCount++;
      final rgba = await page.toPng();
      final recompressedJpg = await FlutterImageCompress.compressWithList(
        rgba,
        quality: jpegQuality,
        format: CompressFormat.jpeg,
      );
      final memImg = pw.MemoryImage(recompressedJpg);
      final widthPt = page.width * 72.0 / dpi;
      final heightPt = page.height * 72.0 / dpi;

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(widthPt, heightPt),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(memImg, fit: pw.BoxFit.fill),
        ),
      );
    }

    if (pageCount == 0) {
      throw Exception('No readable pages were found in the selected PDF.');
    }

    final outputBytes = await doc.save();

    // Validate output PDF readability
    int validatedPages = 0;
    await for (final _ in Printing.raster(outputBytes, dpi: 36)) {
      validatedPages++;
      if (validatedPages >= 1) break;
    }
    if (validatedPages == 0) {
      throw Exception('Compressed PDF failed validation check.');
    }

    final outDir = await getOutputDirectory();
    final fileName =
        'FormReady_Compressed_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final outFile = File('${outDir.path}/$fileName');
    await outFile.writeAsBytes(outputBytes, flush: true);

    final bool shrank = outputBytes.length < originalBytes.length;
    final bool targetMet =
        targetKb == null ? shrank : outputBytes.length <= targetKb * 1024;

    await saveHistoryRecord(
      ProcessedRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        toolName: 'PDF Compressor',
        fileName: fileName,
        filePath: outFile.path,
        originalBytes: originalBytes.length,
        outputBytes: outputBytes.length,
        createdAtIso: DateTime.now().toIso8601String(),
        note: '$pageCount page(s) • ${formatBytes(outputBytes.length)}',
      ),
    );

    return {
      'file': outFile,
      'originalBytes': originalBytes.length,
      'outputBytes': outputBytes.length,
      'pageCount': pageCount,
      'shrank': shrank,
      'targetMet': targetMet,
    };
  }

  /// Merges multiple PDFs or extracts specific 1-based page numbers into a new PDF.
  static Future<File> mergeOrExtractPdfs({
    required List<File> pdfFiles,
    Set<int>? oneBasedPagesToKeep,
    required String actionLabel,
  }) async {
    final doc = pw.Document();
    int totalInputBytes = 0;
    int globalPageIndex = 0;
    int addedPages = 0;
    const double renderDpi = 150.0;

    for (final pdfFile in pdfFiles) {
      final bytes = await pdfFile.readAsBytes();
      totalInputBytes += bytes.length;

      await for (final page in Printing.raster(bytes, dpi: renderDpi)) {
        globalPageIndex++;
        if (oneBasedPagesToKeep != null &&
            !oneBasedPagesToKeep.contains(globalPageIndex)) {
          continue;
        }
        final pngBytes = await page.toPng();
        final jpgBytes = await FlutterImageCompress.compressWithList(
          pngBytes,
          quality: 88,
          format: CompressFormat.jpeg,
        );
        final memImg = pw.MemoryImage(jpgBytes);
        final wPt = page.width * 72.0 / renderDpi;
        final hPt = page.height * 72.0 / renderDpi;

        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(wPt, hPt),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Image(memImg, fit: pw.BoxFit.fill),
          ),
        );
        addedPages++;
      }
    }

    if (addedPages == 0) {
      throw Exception('No matching pages were selected.');
    }

    final savedBytes = await doc.save();
    final outDir = await getOutputDirectory();
    final fileName =
        'FormReady_${actionLabel}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final outFile = File('${outDir.path}/$fileName');
    await outFile.writeAsBytes(savedBytes, flush: true);

    await saveHistoryRecord(
      ProcessedRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        toolName: 'PDF Manager',
        fileName: fileName,
        filePath: outFile.path,
        originalBytes: totalInputBytes,
        outputBytes: savedBytes.length,
        createdAtIso: DateTime.now().toIso8601String(),
        note: '$actionLabel ($addedPages pages)',
      ),
    );

    return outFile;
  }
}

class _ImageDimensions {
  _ImageDimensions(this.width, this.height);
  final int width;
  final int height;
}

_ImageDimensions? _decodeAndOrientImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  return _ImageDimensions(oriented.width, oriented.height);
}

Uint8List? _normalizeForPdfIsolate(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  return Uint8List.fromList(img.encodeJpg(oriented, quality: 90));
}

class _PassportParams {
  _PassportParams({
    required this.rawBytes,
    required this.targetWidth,
    required this.targetHeight,
    required this.zoom,
    required this.offsetX,
    required this.offsetY,
  });

  final Uint8List rawBytes;
  final int targetWidth;
  final int targetHeight;
  final double zoom;
  final double offsetX;
  final double offsetY;
}

Uint8List? _cropAndResizePassportIsolate(_PassportParams p) {
  final decoded = img.decodeImage(p.rawBytes);
  if (decoded == null) return null;
  final src = img.bakeOrientation(decoded);

  final targetAspect = p.targetWidth / p.targetHeight;
  final srcAspect = src.width / src.height;

  int baseCropW;
  int baseCropH;
  if (srcAspect > targetAspect) {
    baseCropH = src.height;
    baseCropW = (src.height * targetAspect).round();
  } else {
    baseCropW = src.width;
    baseCropH = (src.width / targetAspect).round();
  }

  final zoom = p.zoom.clamp(1.0, 3.0);
  final cropW = (baseCropW / zoom).round().clamp(40, src.width);
  final cropH = (baseCropH / zoom).round().clamp(40, src.height);

  final maxShiftX = ((src.width - cropW) / 2).round();
  final maxShiftY = ((src.height - cropH) / 2).round();

  final centerX = (src.width ~/ 2) + (p.offsetX.clamp(-1.0, 1.0) * maxShiftX).round();
  final centerY = (src.height ~/ 2) + (p.offsetY.clamp(-1.0, 1.0) * maxShiftY).round();

  final x = (centerX - cropW ~/ 2).clamp(0, src.width - cropW);
  final y = (centerY - cropH ~/ 2).clamp(0, src.height - cropH);

  final cropped = img.copyCrop(src, x: x, y: y, width: cropW, height: cropH);
  final resized = img.copyResize(
    cropped,
    width: p.targetWidth,
    height: p.targetHeight,
    interpolation: img.Interpolation.cubic,
  );
  return Uint8List.fromList(img.encodeJpg(resized, quality: 94));
}

class _SignatureParams {
  _SignatureParams({
    required this.rawBytes,
    required this.targetWidth,
    required this.contrast,
    required this.brightness,
    required this.highContrastInk,
    required this.exportAsPng,
  });

  final Uint8List rawBytes;
  final int targetWidth;
  final double contrast;
  final double brightness;
  final bool highContrastInk;
  final bool exportAsPng;
}

Uint8List? _enhanceSignatureIsolate(_SignatureParams p) {
  final decoded = img.decodeImage(p.rawBytes);
  if (decoded == null) return null;
  var work = img.bakeOrientation(decoded);

  final ratio = p.targetWidth / work.width;
  final newH = (work.height * ratio).round().clamp(40, 2000);
  work = img.copyResize(
    work,
    width: p.targetWidth,
    height: newH,
    interpolation: img.Interpolation.cubic,
  );

  work = img.adjustColor(
    work,
    contrast: p.contrast,
    brightness: p.brightness,
  );

  if (p.highContrastInk) {
    work = img.grayscale(work);
    for (final pixel in work) {
      final lum = pixel.r;
      if (lum > 185) {
        pixel
          ..r = 255
          ..g = 255
          ..b = 255;
      } else {
        final dark = (lum * 0.45).round().clamp(0, 255);
        pixel
          ..r = dark
          ..g = dark
          ..b = dark;
      }
    }
  }

  if (p.exportAsPng) {
    return Uint8List.fromList(img.encodePng(work));
  }
  return Uint8List.fromList(img.encodeJpg(work, quality: 92));
}
