import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:formready/services/formready_engine.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

Future<void> _downloadPdfFile(
  BuildContext context, {
  required File pdfFile,
  required String baseName,
}) async {
  if (!await pdfFile.exists()) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PDF file was not found on device.')),
    );
    return;
  }

  final fileName = '$baseName.pdf';
  try {
    final bytes = await pdfFile.readAsBytes();
    final savedPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Download PDF',
      fileName: fileName,
      bytes: bytes,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (savedPath != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Downloaded: $fileName')),
      );
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Download failed: $e')),
    );
  }
}

Future<void> _sharePdfFile(
  BuildContext context, {
  required File pdfFile,
  required String text,
}) async {
  if (!await pdfFile.exists()) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PDF file was not found on device.')),
    );
    return;
  }

  await Share.shareXFiles(
    [XFile(pdfFile.path)],
    text: text,
  );
}

Future<void> _printPdfFile(
  BuildContext context, {
  required String title,
  required File pdfFile,
}) async {
  if (!await pdfFile.exists()) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PDF file was not found on device.')),
    );
    return;
  }

  final bytes = await pdfFile.readAsBytes();
  await Printing.layoutPdf(
    name: '$title.pdf',
    onLayout: (_) async => bytes,
  );
}

Future<void> _openPdfReader(
  BuildContext context, {
  required String title,
  required File pdfFile,
}) async {
  if (!await pdfFile.exists()) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PDF file was not found on device.')),
    );
    return;
  }

  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => _PdfDocumentReaderPage(title: title, pdfFile: pdfFile),
    ),
  );
}

class _ZoomablePdfPageTile extends StatefulWidget {
  const _ZoomablePdfPageTile({
    required this.pageNumber,
    required this.totalPages,
    required this.bytes,
  });

  final int pageNumber;
  final int totalPages;
  final Uint8List bytes;

  @override
  State<_ZoomablePdfPageTile> createState() => _ZoomablePdfPageTileState();
}

class _ZoomablePdfPageTileState extends State<_ZoomablePdfPageTile> {
  final TransformationController _controller = TransformationController();
  TapDownDetails? _tapDetails;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_controller.value != Matrix4.identity()) {
      _controller.value = Matrix4.identity();
      return;
    }
    final pt = _tapDetails?.localPosition ?? Offset.zero;
    const scale = 2.2;
    _controller.value = Matrix4.identity()
      ..translate(-pt.dx * (scale - 1), -pt.dy * (scale - 1))
      ..scale(scale);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Page ${widget.pageNumber} • Pinch or double-tap to zoom',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 4),
        Material(
          elevation: 1.5,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          color: Colors.white,
          child: GestureDetector(
            onTapDown: (d) => _tapDetails = d,
            onDoubleTap: _toggleZoom,
            child: InteractiveViewer(
              transformationController: _controller,
              panEnabled: true,
              scaleEnabled: true,
              minScale: 1.0,
              maxScale: 5.0,
              child: Image.memory(
                widget.bytes,
                width: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PdfDocumentReaderPage extends StatefulWidget {
  const _PdfDocumentReaderPage({
    required this.title,
    required this.pdfFile,
  });

  final String title;
  final File pdfFile;

  @override
  State<_PdfDocumentReaderPage> createState() => _PdfDocumentReaderPageState();
}

class _PdfDocumentReaderPageState extends State<_PdfDocumentReaderPage> {
  final List<Uint8List> _pages = [];
  bool _loading = true;
  bool _renderingMore = false;
  int _percent = 0;
  int _renderToken = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _renderPages();
  }

  @override
  void dispose() {
    _renderToken++;
    super.dispose();
  }

  Future<void> _renderPages() async {
    final int token = ++_renderToken;
    try {
      final int fileLen = await widget.pdfFile.length();
      if (!mounted || token != _renderToken) return;
      setState(() => _percent = 15);

      final bytes = await widget.pdfFile.readAsBytes();
      if (!mounted || token != _renderToken) return;
      setState(() => _percent = 25);

      final double dpi = fileLen > 15 * 1024 * 1024
          ? 90.0
          : (fileLen > 5 * 1024 * 1024 ? 105.0 : 130.0);
      final int estimated = (fileLen / 180000).round().clamp(1, 300);

      bool firstShown = false;
      int count = 0;

      await for (final page in Printing.raster(bytes, dpi: dpi)) {
        if (!mounted || token != _renderToken) return;
        final png = await page.toPng();
        if (!mounted || token != _renderToken) return;
        count++;
        final denom = count > estimated ? count + 1 : estimated;
        final pct = (25 + ((count / denom) * 70)).round().clamp(25, 99);

        setState(() {
          _pages.add(png);
          _percent = pct;
          if (!firstShown) {
            firstShown = true;
            _loading = false;
            _renderingMore = true;
          }
        });
      }

      if (!mounted || token != _renderToken) return;
      setState(() {
        _percent = 100;
        _loading = false;
        _renderingMore = false;
      });
    } catch (e) {
      if (!mounted || token != _renderToken) return;
      setState(() {
        _error = 'Unable to render PDF: $e';
        _loading = false;
        _renderingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Print',
            icon: const Icon(Icons.print_rounded),
            onPressed: () => _printPdfFile(
              context,
              title: widget.title,
              pdfFile: widget.pdfFile,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(
                      'Opening PDF... $_percent%',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFFDC2626)),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : _pages.isEmpty
                    ? const Center(child: Text('No pages found in PDF.'))
                    : Column(
                        children: [
                          if (_renderingMore)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              color: const Color(0xFFF1F5F9),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: LinearProgressIndicator(
                                      value: _percent / 100.0,
                                      minHeight: 4,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$_percent% (${_pages.length}p)',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                24,
                              ),
                              itemCount: _pages.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 14),
                              itemBuilder: (context, index) {
                                return _ZoomablePdfPageTile(
                                  pageNumber: index + 1,
                                  totalPages: _pages.length,
                                  bytes: _pages[index],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
      ),
    );
  }
}

class _PdfBottomBar extends StatelessWidget {
  const _PdfBottomBar({
    required this.onDownload,
    required this.onShare,
    required this.onRead,
    this.onPrint,
  });

  final VoidCallback onDownload;
  final VoidCallback onShare;
  final VoidCallback onRead;
  final VoidCallback? onPrint;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onDownload,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('Download'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onRead,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0B2545),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.menu_book_rounded, size: 17),
                label: const Text('Read'),
              ),
            ),
            if (onPrint != null) ...[
              const SizedBox(width: 6),
              IconButton.outlined(
                tooltip: 'Print',
                onPressed: onPrint,
                style: IconButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  minimumSize: const Size(42, 42),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.print_rounded, size: 18),
              ),
            ],
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onShare,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1D63ED),
                  side: const BorderSide(color: Color(0xFF93C5FD)),
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.share_rounded, size: 17),
                label: const Text('Share'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ImageToPdfScreen extends StatefulWidget {
  const ImageToPdfScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<ImageToPdfScreen> createState() => _ImageToPdfScreenState();
}

class _ImageToPdfScreenState extends State<ImageToPdfScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<File> _selectedImages = [];

  bool _useLetter = false;
  bool _landscape = false;
  bool _isBuilding = false;
  File? _generatedPdf;
  String? _errorText;

  Future<void> _addImages() async {
    setState(() => _errorText = null);
    try {
      final picked = await _picker.pickMultiImage();
      if (picked.isEmpty) return;
      setState(() {
        for (final x in picked) {
          _selectedImages.add(File(x.path));
        }
        _generatedPdf = null;
      });
    } catch (e) {
      setState(() => _errorText = 'Could not pick images: $e');
    }
  }

  void _moveImage(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _selectedImages.length) return;
    setState(() {
      final item = _selectedImages.removeAt(index);
      _selectedImages.insert(target, item);
      _generatedPdf = null;
    });
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
      _generatedPdf = null;
    });
  }

  Future<void> _createPdf() async {
    if (_selectedImages.isEmpty) {
      setState(() => _errorText = 'Add at least one image first.');
      return;
    }

    setState(() {
      _isBuilding = true;
      _errorText = null;
      _generatedPdf = null;
    });

    try {
      final pdfFile = await FormReadyEngine.createPdfFromImages(
        imageFiles: _selectedImages,
        pageFormat: _useLetter ? PdfPageFormat.letter : PdfPageFormat.a4,
        landscape: _landscape,
        fitToPage: true,
      );
      if (!mounted) return;
      setState(() {
        _generatedPdf = pdfFile;
        _isBuilding = false;
      });
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBuilding = false;
        _errorText = 'PDF creation failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Image to PDF')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            FilledButton.icon(
              onPressed: _isBuilding ? null : _addImages,
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: Text(
                _selectedImages.isEmpty
                    ? 'Select Images'
                    : 'Add More Images (${_selectedImages.length} selected)',
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: const TextStyle(color: Color(0xFFDC2626)),
              ),
            ],
            if (_selectedImages.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Page Size & Orientation',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('A4'),
                    selected: !_useLetter,
                    onSelected: (_) => setState(() => _useLetter = false),
                  ),
                  ChoiceChip(
                    label: const Text('Letter'),
                    selected: _useLetter,
                    onSelected: (_) => setState(() => _useLetter = true),
                  ),
                  ChoiceChip(
                    label: const Text('Portrait'),
                    selected: !_landscape,
                    onSelected: (_) => setState(() => _landscape = false),
                  ),
                  ChoiceChip(
                    label: const Text('Landscape'),
                    selected: _landscape,
                    onSelected: (_) => setState(() => _landscape = true),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Selected Pages (Order Preserved)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              ...List.generate(_selectedImages.length, (i) {
                final f = _selectedImages[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F6FA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          f,
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Page ${i + 1}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_upward_rounded),
                        onPressed: i == 0 ? null : () => _moveImage(i, -1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_downward_rounded),
                        onPressed: i == _selectedImages.length - 1
                            ? null
                            : () => _moveImage(i, 1),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFDC2626),
                        ),
                        onPressed: () => _removeImage(i),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _isBuilding ? null : _createPdf,
                icon: _isBuilding
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded),
                label: Text(
                  _isBuilding ? 'Generating PDF...' : 'Generate PDF',
                ),
              ),
            ],
            if (_generatedPdf != null) ...[
              const SizedBox(height: 16),
              FutureBuilder<int>(
                future: _generatedPdf!.length(),
                builder: (context, snap) {
                  final sizeText =
                      snap.hasData ? FormReadyEngine.formatBytes(snap.data!) : '';
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PDF Ready ($sizeText)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF15803D),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _generatedPdf!.path.split('/').last,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: _generatedPdf == null
          ? null
          : _PdfBottomBar(
              onDownload: () => _downloadPdfFile(
                context,
                pdfFile: _generatedPdf!,
                baseName:
                    'FormReady_Document_${DateTime.now().millisecondsSinceEpoch}',
              ),
              onRead: () => _openPdfReader(
                context,
                title: 'Generated PDF Reader',
                pdfFile: _generatedPdf!,
              ),
              onPrint: () => _printPdfFile(
                context,
                title: 'Generated PDF',
                pdfFile: _generatedPdf!,
              ),
              onShare: () => _sharePdfFile(
                context,
                pdfFile: _generatedPdf!,
                text: 'PDF created with FormReady',
              ),
            ),
    );
  }
}

class PdfCompressorScreen extends StatefulWidget {
  const PdfCompressorScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<PdfCompressorScreen> createState() => _PdfCompressorScreenState();
}

class _PdfCompressorScreenState extends State<PdfCompressorScreen> {
  File? _pdfFile;
  int _originalBytes = 0;
  int _levelIndex = 1;
  bool _isCompressing = false;
  Map<String, dynamic>? _result;
  String? _errorText;

  static const _levels = [
    {'label': 'High Quality (150 DPI)', 'dpi': 150.0, 'q': 80},
    {'label': 'Balanced (120 DPI)', 'dpi': 120.0, 'q': 62},
    {'label': 'Smaller Size (96 DPI)', 'dpi': 96.0, 'q': 45},
  ];

  Future<void> _pickPdf() async {
    setState(() => _errorText = null);
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (picked == null || picked.files.single.path == null) return;
    final file = File(picked.files.single.path!);
    final bytes = await file.length();
    setState(() {
      _pdfFile = file;
      _originalBytes = bytes;
      _result = null;
    });
  }

  Future<void> _compressPdf() async {
    if (_pdfFile == null) {
      setState(() => _errorText = 'Select a PDF document first.');
      return;
    }

    final level = _levels[_levelIndex];
    setState(() {
      _isCompressing = true;
      _errorText = null;
      _result = null;
    });

    try {
      final res = await FormReadyEngine.compressPdf(
        sourcePdf: _pdfFile!,
        dpi: level['dpi'] as double,
        jpegQuality: level['q'] as int,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _isCompressing = false;
      });
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCompressing = false;
        _errorText = 'PDF compression failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final File? outFile = _result?['file'] as File?;

    return Scaffold(
      appBar: AppBar(title: const Text('PDF Compressor')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            FilledButton.icon(
              onPressed: _isCompressing ? null : _pickPdf,
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label:
                  Text(_pdfFile == null ? 'Select PDF File' : 'Change PDF File'),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: const TextStyle(color: Color(0xFFDC2626)),
              ),
            ],
            if (_pdfFile != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FA),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _pdfFile!.path.split('/').last,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Original size: ${FormReadyEngine.formatBytes(_originalBytes)}',
                      style: const TextStyle(color: Color(0xFF475569)),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => _openPdfReader(
                        context,
                        title: 'Original PDF Preview',
                        pdfFile: _pdfFile!,
                      ),
                      icon: const Icon(Icons.visibility_rounded),
                      label: const Text('Read Original PDF'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Compression Level',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(_levels.length, (i) {
                  return ChoiceChip(
                    label: Text(_levels[i]['label'] as String),
                    selected: _levelIndex == i,
                    onSelected: (_) => setState(() => _levelIndex = i),
                  );
                }),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isCompressing ? null : _compressPdf,
                icon: _isCompressing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.compress_rounded),
                label: Text(
                  _isCompressing ? 'Compressing PDF...' : 'Compress PDF',
                ),
              ),
            ],
            if (_result != null && outFile != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FA),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (_result!['shrank'] as bool)
                          ? 'Compressed & Validated (${_result!['pageCount']} pages)'
                          : 'Output Validated — Already compact or text-heavy PDF',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Before: ${FormReadyEngine.formatBytes(_result!['originalBytes'] as int)}  ->  '
                      'After: ${FormReadyEngine.formatBytes(_result!['outputBytes'] as int)}',
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: outFile == null
          ? null
          : _PdfBottomBar(
              onDownload: () => _downloadPdfFile(
                context,
                pdfFile: outFile,
                baseName:
                    'FormReady_Compressed_${DateTime.now().millisecondsSinceEpoch}',
              ),
              onRead: () => _openPdfReader(
                context,
                title: 'Compressed PDF Reader',
                pdfFile: outFile,
              ),
              onPrint: () => _printPdfFile(
                context,
                title: 'Compressed PDF',
                pdfFile: outFile,
              ),
              onShare: () => _sharePdfFile(
                context,
                pdfFile: outFile,
                text: 'Compressed PDF from FormReady',
              ),
            ),
    );
  }
}

class PdfManagerScreen extends StatefulWidget {
  const PdfManagerScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<PdfManagerScreen> createState() => _PdfManagerScreenState();
}

class _PdfManagerScreenState extends State<PdfManagerScreen> {
  final List<File> _pdfs = [];
  final TextEditingController _pagesController = TextEditingController();
  bool _extractMode = false;
  bool _isWorking = false;
  File? _outputPdf;
  String? _errorText;

  @override
  void dispose() {
    _pagesController.dispose();
    super.dispose();
  }

  Future<void> _pickPdfs() async {
    setState(() => _errorText = null);
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    setState(() {
      for (final f in picked.files) {
        if (f.path != null) _pdfs.add(File(f.path!));
      }
      _outputPdf = null;
    });
  }

  Set<int>? _parsePageNumbers() {
    if (!_extractMode) return null;
    final pages = <int>{};
    for (final rawToken in _pagesController.text.split(',')) {
      final token = rawToken.trim();
      if (token.isEmpty) continue;
      if (token.contains('-')) {
        final bounds = token.split('-');
        if (bounds.length == 2) {
          final start = int.tryParse(bounds[0].trim());
          final end = int.tryParse(bounds[1].trim());
          if (start != null && end != null && start > 0 && end >= start) {
            for (int p = start; p <= end; p++) {
              pages.add(p);
            }
          }
        }
      } else {
        final n = int.tryParse(token);
        if (n != null && n > 0) pages.add(n);
      }
    }
    return pages;
  }

  Future<void> _runAction() async {
    if (_pdfs.isEmpty) {
      setState(() => _errorText = 'Select at least one PDF file first.');
      return;
    }

    final pages = _parsePageNumbers();
    if (_extractMode && (pages == null || pages.isEmpty)) {
      setState(() => _errorText = 'Enter valid pages or ranges like 1, 2-4, 6.');
      return;
    }

    setState(() {
      _isWorking = true;
      _errorText = null;
      _outputPdf = null;
    });

    try {
      final out = await FormReadyEngine.mergeOrExtractPdfs(
        pdfFiles: _pdfs,
        oneBasedPagesToKeep: pages,
        actionLabel: _extractMode ? 'Extracted' : 'Merged',
      );
      if (!mounted) return;
      setState(() {
        _outputPdf = out;
        _isWorking = false;
      });
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isWorking = false;
        _errorText = 'Operation failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PDF Manager')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            FilledButton.icon(
              onPressed: _isWorking ? null : _pickPdfs,
              icon: const Icon(Icons.folder_open_rounded),
              label: Text(
                _pdfs.isEmpty
                    ? 'Select PDF Document(s)'
                    : 'Add More PDFs (${_pdfs.length} selected)',
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: const TextStyle(color: Color(0xFFDC2626)),
              ),
            ],
            if (_pdfs.isNotEmpty) ...[
              const SizedBox(height: 14),
              ...List.generate(_pdfs.length, (i) {
                return ListTile(
                  dense: true,
                  tileColor: const Color(0xFFF3F6FA),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: const Icon(Icons.picture_as_pdf_rounded),
                  title: Text(_pdfs[i].path.split('/').last),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _pdfs.removeAt(i)),
                  ),
                );
              }),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Extract specific pages (Split / Select)'),
                subtitle: const Text(
                  'Turn off to merge all selected PDFs in order.',
                ),
                value: _extractMode,
                onChanged: (v) => setState(() => _extractMode = v),
              ),
              if (_extractMode) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _pagesController,
                  keyboardType: TextInputType.text,
                  decoration: const InputDecoration(
                    labelText: 'Pages or ranges to keep (e.g. 1, 2-4, 6)',
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isWorking ? null : _runAction,
                icon: _isWorking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.done_all_rounded),
                label: Text(
                  _isWorking
                      ? 'Processing PDF...'
                      : (_extractMode ? 'Extract Selected Pages' : 'Merge PDFs'),
                ),
              ),
            ],
            if (_outputPdf != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF16A34A).withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'Result Ready: ${_outputPdf!.path.split('/').last}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: _outputPdf == null
          ? null
          : _PdfBottomBar(
              onDownload: () => _downloadPdfFile(
                context,
                pdfFile: _outputPdf!,
                baseName:
                    'FormReady_${_extractMode ? 'Extracted' : 'Merged'}_${DateTime.now().millisecondsSinceEpoch}',
              ),
              onRead: () => _openPdfReader(
                context,
                title: 'Processed PDF Reader',
                pdfFile: _outputPdf!,
              ),
              onPrint: () => _printPdfFile(
                context,
                title: 'Processed PDF',
                pdfFile: _outputPdf!,
              ),
              onShare: () => _sharePdfFile(
                context,
                pdfFile: _outputPdf!,
                text: 'Processed PDF from FormReady',
              ),
            ),
    );
  }
}
