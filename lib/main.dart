import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:formready/screens/image_tools_screens.dart';
import 'package:formready/screens/pdf_tools_screens.dart';
import 'package:formready/services/formready_engine.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:xml/xml.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FormReadyApp());
}

class FormReadyApp extends StatefulWidget {
  const FormReadyApp({super.key});

  @override
  State<FormReadyApp> createState() => _FormReadyAppState();
}

class _FormReadyAppState extends State<FormReadyApp> {
  bool _showSplash = true;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _showSplash = false);
      }
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FormReady',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1D63ED),
          primary: const Color(0xFF1D63ED),
          secondary: const Color(0xFF0B2545),
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0B2545),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF1D63ED),
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            textStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF3F6FA),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
      home: _showSplash ? const _SplashView() : const FormReadyMainShell(),
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B2545),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D63ED),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.fact_check_rounded,
                  color: Colors.white,
                  size: 42,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'FormReady',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Prepare. Compress. Convert. Submit.',
                style: TextStyle(
                  color: Color(0xFFBFDBFE),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolMeta {
  const _ToolMeta({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bg,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bg;
}

class FormReadyMainShell extends StatefulWidget {
  const FormReadyMainShell({super.key});

  @override
  State<FormReadyMainShell> createState() => _FormReadyMainShellState();
}

class _FormReadyMainShellState extends State<FormReadyMainShell> {
  static const MethodChannel _incomingChannel =
      MethodChannel('com.formready.formready/incoming_file');

  int _selectedTab = 0;
  String _searchText = '';
  List<ProcessedRecord> _history = [];
  String? _lastOpenedIncomingPath;

  static const _tools = [
    _ToolMeta(
      id: 'doc_reader',
      title: 'PDF & Doc Reader',
      subtitle: 'Zoom PDFs & read DOCX/TXT files',
      icon: Icons.menu_book_rounded,
      color: Color(0xFF0F766E),
      bg: Color(0xFFF0FDFA),
    ),
    _ToolMeta(
      id: 'image_compressor',
      title: 'Image Compressor',
      subtitle: 'Reduce image size to your desired KB',
      icon: Icons.photo_size_select_large_rounded,
      color: Color(0xFF1D63ED),
      bg: Color(0xFFEBF3FF),
    ),
    _ToolMeta(
      id: 'passport_photo',
      title: 'Passport Photo Studio',
      subtitle: 'Crop, resize & prepare photos',
      icon: Icons.portrait_rounded,
      color: Color(0xFF4F46E5),
      bg: Color(0xFFEEF2FF),
    ),
    _ToolMeta(
      id: 'image_to_pdf',
      title: 'Image to PDF',
      subtitle: 'Convert images to PDF document',
      icon: Icons.picture_as_pdf_rounded,
      color: Color(0xFF16A34A),
      bg: Color(0xFFECFDF5),
    ),
    _ToolMeta(
      id: 'pdf_compressor',
      title: 'PDF Compressor',
      subtitle: 'Reduce PDF size efficiently',
      icon: Icons.compress_rounded,
      color: Color(0xFFEA580C),
      bg: Color(0xFFFFF7ED),
    ),
    _ToolMeta(
      id: 'signature_editor',
      title: 'Signature Editor',
      subtitle: 'Resize & enhance your signature',
      icon: Icons.draw_rounded,
      color: Color(0xFF7C3AED),
      bg: Color(0xFFF5F3FF),
    ),
    _ToolMeta(
      id: 'pdf_manager',
      title: 'PDF Manager',
      subtitle: 'Merge, split & manage PDFs',
      icon: Icons.folder_copy_rounded,
      color: Color(0xFF0284C7),
      bg: Color(0xFFF0F9FF),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _refreshHistory();
    _initIncomingIntentChannel();
  }

  Future<void> _initIncomingIntentChannel() async {
    _incomingChannel.setMethodCallHandler((call) async {
      if (call.method == 'onNewIncomingFile' && call.arguments is Map) {
        final map = Map<String, dynamic>.from(call.arguments as Map);
        await _openIncomingMap(map);
      }
    });

    try {
      final initial =
          await _incomingChannel.invokeMethod<dynamic>('getInitialIncomingFile');
      if (initial is Map) {
        await _openIncomingMap(Map<String, dynamic>.from(initial));
      }
    } catch (_) {}
  }

  Future<void> _openIncomingMap(Map<String, dynamic> map) async {
    final path = map['path'] as String?;
    if (path == null || path.isEmpty) return;
    if (_lastOpenedIncomingPath == path) return;
    final file = File(path);
    if (!await file.exists()) return;
    final name = (map['name'] as String?) ?? path.split('/').last;
    _lastOpenedIncomingPath = path;

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentReaderScreen(
          initialFile: file,
          initialFileName: name,
          openedFromDevice: true,
        ),
      ),
    );
  }

  Future<void> _refreshHistory() async {
    final items = await FormReadyEngine.loadHistory();
    if (!mounted) return;
    setState(() => _history = items);
  }

  Future<void> _openHistoryFile(ProcessedRecord item) async {
    final file = File(item.filePath);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File no longer exists on device.')),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentReaderScreen(
          initialFile: file,
          initialFileName: item.fileName,
          openedFromDevice: true,
        ),
      ),
    );
  }

  Future<void> _downloadRecord(ProcessedRecord item) async {
    final file = File(item.filePath);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File no longer exists on device.')),
      );
      return;
    }

    try {
      final bytes = await file.readAsBytes();
      final parts = item.fileName.split('.');
      final ext = parts.length > 1 ? parts.last.toLowerCase() : null;
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Download File',
        fileName: item.fileName,
        bytes: bytes,
        type: ext != null ? FileType.custom : FileType.any,
        allowedExtensions: ext != null ? [ext] : null,
      );

      if (savedPath != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Downloaded: ${item.fileName}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: $e')),
      );
    }
  }

  Future<void> _shareRecord(ProcessedRecord item) async {
    final file = File(item.filePath);
    if (await file.exists()) {
      await Share.shareXFiles([XFile(file.path)]);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File no longer exists on device.')),
      );
    }
  }

  Future<void> _openTool(_ToolMeta tool) async {
    Widget? target;
    switch (tool.id) {
      case 'doc_reader':
        target = const DocumentReaderScreen();
        break;
      case 'image_compressor':
        target = ImageCompressorScreen(onCompleted: _refreshHistory);
        break;
      case 'passport_photo':
        target = PassportPhotoStudioScreen(onCompleted: _refreshHistory);
        break;
      case 'image_to_pdf':
        target = ImageToPdfScreen(onCompleted: _refreshHistory);
        break;
      case 'pdf_compressor':
        target = PdfCompressorScreen(onCompleted: _refreshHistory);
        break;
      case 'signature_editor':
        target = SignatureEditorScreen(onCompleted: _refreshHistory);
        break;
      case 'pdf_manager':
        target = PdfManagerScreen(onCompleted: _refreshHistory);
        break;
    }
    if (target == null) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => target!));
    await _refreshHistory();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildHomeTab(),
      _buildToolsTab(),
      _buildHistoryTab(),
      _buildSettingsTab(),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: tabs[_selectedTab],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: _selectedTab,
          onDestinationSelected: (i) => setState(() => _selectedTab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Tools',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history_rounded),
              label: 'History',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeTab() {
    final filtered = _tools.where((t) {
      final q = _searchText.toLowerCase().trim();
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.subtitle.toLowerCase().contains(q);
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xFF0B2545),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D63ED),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.fact_check_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FormReady',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Prepare. Compress. Convert. Submit.',
                          style: TextStyle(
                            color: Color(0xFFBFDBFE),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Welcome!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Read, compress, convert & prepare files in one app.',
                  style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 14),
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (v) => setState(() => _searchText = v),
                  decoration: InputDecoration(
                    hintText: 'Search tools or reader...',
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.08,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final tool = filtered[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openTool(tool),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: tool.bg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(tool.icon, color: tool.color, size: 28),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: tool.color,
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          tool.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tool.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              childCount: filtered.length,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Recently Processed',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _selectedTab = 2),
                      child: const Text('See All'),
                    ),
                  ],
                ),
                if (_history.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F6FA),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'No processed files yet. Open PDF & Doc Reader or any tool above.',
                      style: TextStyle(color: Color(0xFF475569)),
                    ),
                  )
                else
                  ..._history.take(3).map(_buildHistoryTile),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToolsTab() {
    return Scaffold(
      appBar: AppBar(title: const Text('All Tools')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: _tools.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final tool = _tools[index];
          return ListTile(
            tileColor: tool.bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: Icon(tool.icon, color: tool.color, size: 28),
            title: Text(
              tool.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(tool.subtitle),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _openTool(tool),
          );
        },
      ),
    );
  }

  Widget _buildHistoryTab() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Processing History'),
        actions: [
          if (_history.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                await FormReadyEngine.clearHistory();
                await _refreshHistory();
              },
            ),
        ],
      ),
      body: _history.isEmpty
          ? const Center(
              child: Text('No processed files saved yet.'),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              itemCount: _history.length,
              itemBuilder: (context, i) => _buildHistoryTile(_history[i]),
            ),
    );
  }

  Widget _buildHistoryTile(ProcessedRecord item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: const Color(0xFFF3F6FA),
      elevation: 0,
      child: ListTile(
        onTap: () => _openHistoryFile(item),
        title: Text(
          item.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
        subtitle: Text('${item.toolName} • ${item.note}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Open',
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: () => _openHistoryFile(item),
            ),
            IconButton(
              tooltip: 'Download',
              icon: const Icon(Icons.download_rounded),
              onPressed: () => _downloadRecord(item),
            ),
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => _shareRecord(item),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTab() {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ListTile(
            tileColor: const Color(0xFFF3F6FA),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Clear Temporary Cache'),
            subtitle: const Text('Free up temporary processing files'),
            onTap: () async {
              await FormReadyEngine.clearTempFiles();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Temporary files cleared.')),
              );
            },
          ),
          const SizedBox(height: 12),
          ListTile(
            tileColor: const Color(0xFFF3F6FA),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: const Icon(Icons.delete_forever_outlined),
            title: const Text('Clear Processing History'),
            onTap: () async {
              await FormReadyEngine.clearHistory();
              await _refreshHistory();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('History cleared.')),
              );
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Offline & Privacy Note: Document and image processing runs locally on your device. Advertising and consent SDKs (when enabled) may process device or ad-related signals.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
          ),
        ],
      ),
    );
  }
}

class _BrowserZoomPage extends StatefulWidget {
  const _BrowserZoomPage({
    required this.pageNumber,
    required this.imageBytes,
  });

  final int pageNumber;
  final Uint8List imageBytes;

  @override
  State<_BrowserZoomPage> createState() => _BrowserZoomPageState();
}

class _BrowserZoomPageState extends State<_BrowserZoomPage> {
  final TransformationController _controller = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    if (_controller.value != Matrix4.identity()) {
      _controller.value = Matrix4.identity();
      return;
    }
    final pos = _doubleTapDetails?.localPosition ?? Offset.zero;
    const scale = 2.2;
    final x = -pos.dx * (scale - 1);
    final y = -pos.dy * (scale - 1);
    _controller.value = Matrix4.identity()
      ..translate(x, y)
      ..scale(scale);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            'Page ${widget.pageNumber} • Pinch or double-tap to zoom',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Material(
          elevation: 1.5,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          color: Colors.white,
          child: GestureDetector(
            onDoubleTapDown: (d) => _doubleTapDetails = d,
            onDoubleTap: _handleDoubleTap,
            child: InteractiveViewer(
              transformationController: _controller,
              panEnabled: true,
              scaleEnabled: true,
              minScale: 1.0,
              maxScale: 5.0,
              child: Image.memory(
                widget.imageBytes,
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

class DocumentReaderScreen extends StatefulWidget {
  const DocumentReaderScreen({
    super.key,
    this.initialFile,
    this.initialFileName,
    this.openedFromDevice = false,
  });

  final File? initialFile;
  final String? initialFileName;
  final bool openedFromDevice;

  @override
  State<DocumentReaderScreen> createState() => _DocumentReaderScreenState();
}

class _DocumentReaderScreenState extends State<DocumentReaderScreen> {
  File? _selectedFile;
  String? _fileName;
  bool _isLocalOpenedFile = false;
  String _mode = 'empty'; // empty | pdf | text
  final List<Uint8List> _pdfPageImages = [];
  int _loadPercent = 0;
  bool _renderingMorePages = false;
  int _renderToken = 0;
  String _readableContent = '';
  double _fontSize = 15.0;
  bool _loading = false;
  String? _statusNote;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialFile != null) {
      final name =
          widget.initialFileName ?? widget.initialFile!.path.split('/').last;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadFile(
          widget.initialFile!,
          fileName: name,
          fromDevice: widget.openedFromDevice,
        );
      });
    }
  }

  @override
  void dispose() {
    _renderToken++;
    super.dispose();
  }

  Future<void> _pickDocumentFromPhone() async {
    setState(() => _error = null);
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'docx', 'doc', 'txt', 'md', 'csv', 'json'],
    );
    if (result == null || result.files.isEmpty) return;

    final picked = result.files.single;
    if (picked.path == null) {
      setState(() => _error = 'Could not access the selected file path.');
      return;
    }

    await _loadFile(
      File(picked.path!),
      fileName: picked.name,
      fromDevice: true,
    );
  }

  Future<void> _loadFile(
    File file, {
    required String fileName,
    required bool fromDevice,
  }) async {
    final int currentToken = ++_renderToken;
    final lower = fileName.toLowerCase();

    setState(() {
      _loading = true;
      _loadPercent = 5;
      _renderingMorePages = false;
      _error = null;
      _statusNote = null;
      _selectedFile = file;
      _fileName = fileName;
      _isLocalOpenedFile = fromDevice;
      _pdfPageImages.clear();
      _readableContent = '';
    });

    try {
      if (lower.endsWith('.pdf')) {
        final int fileLen = await file.length();
        if (!mounted || currentToken != _renderToken) return;
        setState(() => _loadPercent = 15);

        final bytes = await file.readAsBytes();
        if (!mounted || currentToken != _renderToken) return;
        setState(() => _loadPercent = 25);

        final double dpi = fileLen > 15 * 1024 * 1024
            ? 90.0
            : (fileLen > 5 * 1024 * 1024 ? 105.0 : 130.0);

        final int estimatedPages = (fileLen / 180000).round().clamp(1, 300);
        bool firstPageShown = false;
        int count = 0;

        await for (final page in Printing.raster(bytes, dpi: dpi)) {
          if (!mounted || currentToken != _renderToken) return;
          final png = await page.toPng();
          if (!mounted || currentToken != _renderToken) return;
          count++;
          final denom = count > estimatedPages ? count + 1 : estimatedPages;
          final pct = (25 + ((count / denom) * 70)).round().clamp(25, 99);

          setState(() {
            _pdfPageImages.add(png);
            _loadPercent = pct;
            if (!firstPageShown) {
              firstPageShown = true;
              _mode = 'pdf';
              _loading = false;
              _renderingMorePages = true;
            }
          });
        }

        if (!mounted || currentToken != _renderToken) return;
        setState(() {
          _mode = 'pdf';
          _loadPercent = 100;
          _loading = false;
          _renderingMorePages = false;
        });
        return;
      }

      if (lower.endsWith('.docx')) {
        setState(() => _loadPercent = 40);
        final bytes = await file.readAsBytes();
        if (!mounted || currentToken != _renderToken) return;
        setState(() => _loadPercent = 75);
        final extracted = _extractDocxText(bytes);
        if (!mounted || currentToken != _renderToken) return;
        setState(() {
          _mode = 'text';
          _loadPercent = 100;
          _readableContent = extracted.isEmpty
              ? 'This DOCX file contains no readable body text (it may contain only images or tables).'
              : extracted;
          _loading = false;
        });
        return;
      }

      setState(() => _loadPercent = 45);
      final bytes = await file.readAsBytes();
      if (!mounted || currentToken != _renderToken) return;
      setState(() => _loadPercent = 80);

      String text;
      try {
        text = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        text = String.fromCharCodes(bytes);
      }

      if (lower.endsWith('.doc')) {
        final cleaned = text
            .replaceAll(RegExp(r'[^\x20-\x7E\r\n\t]'), ' ')
            .replaceAll(RegExp(r' {3,}'), '\n')
            .trim();
        if (cleaned.isEmpty) {
          text =
              'Legacy binary .doc file opened.\n\nThis older Word format uses binary layout blocks rather than plain text. You can still share this file or convert/save it as .docx or .pdf for full text viewing inside FormReady.';
          _statusNote = 'Legacy .doc format';
        } else {
          text = cleaned;
          _statusNote = 'Extracted text from .doc';
        }
      }

      if (!mounted || currentToken != _renderToken) return;
      setState(() {
        _mode = 'text';
        _loadPercent = 100;
        _readableContent = text;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || currentToken != _renderToken) return;
      setState(() {
        _loading = false;
        _renderingMorePages = false;
        _error = 'Unable to open document: $e';
      });
    }
  }

  String _extractDocxText(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final docEntry = archive.files.firstWhere(
      (f) => f.name == 'word/document.xml',
      orElse: () => ArchiveFile('', 0, <int>[]),
    );
    if (docEntry.name.isEmpty) {
      return 'Invalid or unsupported DOCX archive.';
    }

    final xmlString =
        utf8.decode(docEntry.content as List<int>, allowMalformed: true);
    final document = XmlDocument.parse(xmlString);
    final paragraphs = <String>[];

    for (final p in document.findAllElements('w:p')) {
      final buffer = StringBuffer();
      for (final t in p.findAllElements('w:t')) {
        buffer.write(t.innerText);
      }
      final line = buffer.toString().trim();
      if (line.isNotEmpty) {
        paragraphs.add(line);
      }
    }

    return paragraphs.join('\n\n');
  }

  Future<void> _printCurrentDocument() async {
    if (_selectedFile == null) return;
    if (!await _selectedFile!.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File was not found on device.')),
      );
      return;
    }

    final bytes = await _selectedFile!.readAsBytes();
    final name = _fileName ?? 'FormReady_Document';

    if (name.toLowerCase().endsWith('.pdf')) {
      await Printing.layoutPdf(
        name: name,
        onLayout: (_) async => bytes,
      );
      return;
    }

    final textToPrint = _readableContent.isNotEmpty
        ? _readableContent
        : utf8.decode(bytes, allowMalformed: true);
    await Printing.layoutPdf(
      name: name,
      onLayout: (format) async {
        return Printing.convertHtml(
          format: format,
          html:
              '<pre style="white-space:pre-wrap;font-family:sans-serif;font-size:13px;">${const HtmlEscape().convert(textToPrint)}</pre>',
        );
      },
    );
  }

  Future<void> _downloadGeneratedFile() async {
    if (_selectedFile == null || _fileName == null) return;
    final bytes = await _selectedFile!.readAsBytes();
    final ext =
        _fileName!.contains('.') ? _fileName!.split('.').last.toLowerCase() : null;
    final saved = await FilePicker.platform.saveFile(
      dialogTitle: 'Download File',
      fileName: _fileName!,
      bytes: bytes,
      type: ext != null ? FileType.custom : FileType.any,
      allowedExtensions: ext != null ? [ext] : null,
    );
    if (saved != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Downloaded: $_fileName')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_fileName ?? 'PDF & Doc Reader'),
        actions: [
          if (_selectedFile != null)
            IconButton(
              tooltip: 'Print',
              icon: const Icon(Icons.print_rounded),
              onPressed: _printCurrentDocument,
            ),
          IconButton(
            tooltip: 'Open another file',
            icon: const Icon(Icons.folder_open_rounded),
            onPressed: _loading ? null : _pickDocumentFromPhone,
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
                      'Opening file... $_loadPercent%',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              )
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFFDC2626)),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : _mode == 'empty'
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.menu_book_rounded,
                                size: 54,
                                color: Color(0xFF1D63ED),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Read PDF & Word Documents in FormReady',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Pinch or double-tap any page to zoom in and out smoothly, or open DOCX and TXT files.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Color(0xFF475569)),
                              ),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: _pickDocumentFromPhone,
                                icon: const Icon(Icons.file_open_rounded),
                                label: const Text('Choose Document to Read'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _mode == 'pdf'
                        ? _pdfPageImages.isEmpty
                            ? const Center(child: Text('No pages found in PDF.'))
                            : Column(
                                children: [
                                  if (_renderingMorePages)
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
                                              value: _loadPercent / 100.0,
                                              minHeight: 4,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            '$_loadPercent% (${_pdfPageImages.length}p)',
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
                                      itemCount: _pdfPageImages.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 14),
                                      itemBuilder: (context, index) {
                                        return _BrowserZoomPage(
                                          pageNumber: index + 1,
                                          imageBytes: _pdfPageImages[index],
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              )
                        : Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                color: const Color(0xFFF3F6FA),
                                child: Row(
                                  children: [
                                    const Text(
                                      'Text Size:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Expanded(
                                      child: Slider(
                                        value: _fontSize,
                                        min: 12,
                                        max: 24,
                                        onChanged: (v) =>
                                            setState(() => _fontSize = v),
                                      ),
                                    ),
                                    Text('${_fontSize.round()}pt'),
                                  ],
                                ),
                              ),
                              if (_statusNote != null)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6,
                                  ),
                                  color: const Color(0xFFFEF3C7),
                                  child: Text(
                                    _statusNote!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    16,
                                    16,
                                    24,
                                  ),
                                  child: SelectableText(
                                    _readableContent,
                                    style: TextStyle(
                                      fontSize: _fontSize,
                                      height: 1.55,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
      ),
      bottomNavigationBar: _selectedFile == null
          ? null
          : Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Colors.grey.shade200, width: 1),
                ),
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!_isLocalOpenedFile) ...[
                      OutlinedButton.icon(
                        onPressed: _downloadGeneratedFile,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0B2545),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Download'),
                      ),
                      const SizedBox(width: 10),
                    ],
                    FilledButton.icon(
                      onPressed: () => Share.shareXFiles(
                        [XFile(_selectedFile!.path)],
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Share'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
