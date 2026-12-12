import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:formready/screens/image_tools_screens.dart';
import 'package:formready/screens/pdf_tools_screens.dart';
import 'package:formready/services/formready_engine.dart';
import 'package:share_plus/share_plus.dart';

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
    _splashTimer = Timer(const Duration(milliseconds: 1200), () {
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
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF1D63ED),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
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
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D63ED),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.fact_check_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'FormReady',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Prepare. Compress. Convert. Submit.',
                style: TextStyle(
                  color: Color(0xFFBFDBFE),
                  fontSize: 13.5,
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
  int _selectedTab = 0;
  String _searchText = '';
  List<ProcessedRecord> _history = [];

  static const _tools = [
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
    _ToolMeta(
      id: 'doc_reader',
      title: 'PDF & Doc Reader',
      subtitle: 'Read PDF & Word files cleanly',
      icon: Icons.menu_book_rounded,
      color: Color(0xFF0F766E),
      bg: Color(0xFFF0FDFA),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _refreshHistory();
  }

  Future<void> _refreshHistory() async {
    final items = await FormReadyEngine.loadHistory() as List<ProcessedRecord>;
    if (!mounted) return;
    setState(() => _history = items);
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
      case 'doc_reader':
        target = const _QuickDocumentReaderScreen();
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
                  'Get your documents ready in seconds.',
                  style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 14),
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (v) => setState(() => _searchText = v),
                  decoration: InputDecoration(
                    hintText: 'Search tools...',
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
                      'No processed files yet. Choose a tool above to get started.',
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

class _QuickDocumentReaderScreen extends StatefulWidget {
  const _QuickDocumentReaderScreen();

  @override
  State<_QuickDocumentReaderScreen> createState() =>
      _QuickDocumentReaderScreenState();
}

class _QuickDocumentReaderScreenState
    extends State<_QuickDocumentReaderScreen> {
  String? _fileName;
  String? _filePath;
  int? _fileBytes;
  String? _textPreview;

  Future<void> _pickDocument() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'txt'],
    );
    if (result == null || result.files.isEmpty) return;

    final picked = result.files.single;
    final path = picked.path;
    String? preview;

    if (path != null) {
      final lower = picked.name.toLowerCase();
      if (lower.endsWith('.txt')) {
        preview = await File(path).readAsString();
      } else {
        preview =
            'Selected: ${picked.name}\nSize: ${((picked.size) / 1024).toStringAsFixed(1)} KB\n\nReady to inspect, download, or share. Full multi-page PDF/DOCX rendering is being added in the next step.';
      }
    }

    if (!mounted) return;
    setState(() {
      _fileName = picked.name;
      _filePath = path;
      _fileBytes = picked.size;
      _textPreview = preview;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PDF & Doc Reader')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: _pickDocument,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Open PDF or Word Document'),
              ),
              const SizedBox(height: 16),
              if (_fileName != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F6FA),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _fileName!,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (_fileBytes != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${(_fileBytes! / 1024).toStringAsFixed(1)} KB',
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      if (_textPreview != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _textPreview!,
                          style: const TextStyle(fontSize: 13.5, height: 1.4),
                        ),
                      ],
                    ],
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: Text(
                    'Pick a PDF, DOC, DOCX, or TXT file from your phone to inspect or share it.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF475569)),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _filePath == null
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: OutlinedButton.icon(
                onPressed: () => Share.shareXFiles([XFile(_filePath!)]),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share File'),
              ),
            ),
    );
  }
}
