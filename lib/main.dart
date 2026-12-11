import 'package:flutter/material.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FormReadyApp());
}

class FormReadyApp extends StatelessWidget {
  const FormReadyApp({super.key});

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
      ),
      home: const FormReadyShell(),
    );
  }
}

class FormReadyShell extends StatefulWidget {
  const FormReadyShell({super.key});

  @override
  State<FormReadyShell> createState() => _FormReadyShellState();
}

class _FormReadyShellState extends State<FormReadyShell> {
  int _selectedTab = 0;
  String _searchText = '';

  final List> _tools = [
    {
      'title': 'Image Compressor',
      'subtitle': 'Reduce image size to your desired KB',
      'icon': Icons.photo_size_select_large_rounded,
      'color': const Color(0xFF1D63ED),
      'bg': const Color(0xFFEBF3FF),
    },
    {
      'title': 'Passport Photo Studio',
      'subtitle': 'Crop, resize & prepare photos',
      'icon': Icons.portrait_rounded,
      'color': const Color(0xFF4F46E5),
      'bg': const Color(0xFFEEF2FF),
    },
    {
      'title': 'Image to PDF',
      'subtitle': 'Convert images to PDF document',
      'icon': Icons.picture_as_pdf_rounded,
      'color': const Color(0xFF16A34A),
      'bg': const Color(0xFFECFDF5),
    },
    {
      'title': 'PDF Compressor',
      'subtitle': 'Reduce PDF size efficiently',
      'icon': Icons.compress_rounded,
      'color': const Color(0xFFEA580C),
      'bg': const Color(0xFFFFF7ED),
    },
    {
      'title': 'Signature Editor',
      'subtitle': 'Resize & enhance your signature',
      'icon': Icons.draw_rounded,
      'color': const Color(0xFF7C3AED),
      'bg': const Color(0xFFF5F3FF),
    },
    {
      'title': 'PDF Manager',
      'subtitle': 'Merge, split & manage PDFs',
      'icon': Icons.folder_copy_rounded,
      'color': const Color(0xFF0284C7),
      'bg': const Color(0xFFF0F9FF),
    },
  ];

  @override
  Widget build(BuildContext context) {
    final filteredTools = _tools.where((tool) {
      final q = _searchText.toLowerCase().trim();
      if (q.isEmpty) return true;
      return tool['title'].toString().toLowerCase().contains(q) ||
          tool['subtitle'].toString().toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      body: _selectedTab == 0
          ? CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFF0B2545),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(28),
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(
                      20,
                      MediaQuery.paddingOf(context).top + 16,
                      20,
                      24,
                    ),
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
                          style: TextStyle(
                            color: Color(0xFFE2E8F0),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          onChanged: (val) => setState(() => _searchText = val),
                          decoration: InputDecoration(
                            hintText: 'Search tools...',
                            filled: true,
                            fillColor: Colors.white,
                            prefixIcon: const Icon(Icons.search_rounded),
                            border: OutlineInputBorder(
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
                  padding: const EdgeInsets.all(16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.08,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final tool = filteredTools[index];
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${tool['title']} — coming in the next step!',
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: tool['bg'] as Color,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  tool['icon'] as IconData,
                                  color: tool['color'] as Color,
                                  size: 28,
                                ),
                                const Spacer(),
                                Text(
                                  tool['title'] as String,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tool['subtitle'] as String,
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
                      childCount: filteredTools.length,
                    ),
                  ),
                ),
              ],
            )
          : Center(
              child: Text(
                ['Home', 'All Tools', 'History', 'Settings'][_selectedTab],
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
      bottomNavigationBar: NavigationBar(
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
    );
  }
}
