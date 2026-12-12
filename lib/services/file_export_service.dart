import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class FileExportService {
  /// Opens Android's native Save dialog (defaults to Downloads) with rename support.
  static Future<String?> downloadFile({
    required BuildContext context,
    required Uint8List bytes,
    required String suggestedFileName,
    List<String>? allowedExtensions,
  }) async {
    try {
      final String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save File',
        fileName: suggestedFileName,
        bytes: bytes,
        type: allowedExtensions != null ? FileType.custom : FileType.any,
        allowedExtensions: allowedExtensions,
      );

      if (outputPath != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved: $suggestedFileName'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF15803D),
          ),
        );
      }
      return outputPath;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Save failed: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
      return null;
    }
  }

  /// Shares an existing file on disk via Android Share Sheet.
  static Future<void> shareFile({
    required BuildContext context,
    required File file,
    String? subject,
  }) async {
    try {
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: subject ?? 'FormReady Document',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Share failed: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }
}
