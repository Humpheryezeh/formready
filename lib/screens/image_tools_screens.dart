import 'dart:io';

import 'package:flutter/material.dart';
import 'package:formready/services/formready_engine.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

class ImageCompressorScreen extends StatefulWidget {
  const ImageCompressorScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<ImageCompressorScreen> createState() => _ImageCompressorScreenState();
}

class _ImageCompressorScreenState extends State<ImageCompressorScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _customKbController =
      TextEditingController(text: '50');

  static const _presetsKb = [20, 50, 100, 200, 500, 1024];

  File? _sourceFile;
  int _originalBytes = 0;
  int _selectedTargetKb = 50;
  bool _useCustomKb = false;
  bool _keepPng = false;
  bool _isProcessing = false;
  dynamic _result;
  String? _errorText;

  @override
  void dispose() {
    _customKbController.dispose();
    super.dispose();
  }

  Future _pickImage() async {
    setState(() => _errorText = null);
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final file = File(picked.path);
      final bytes = await file.length();
      setState(() {
        _sourceFile = file;
        _originalBytes = bytes;
        _result = null;
      });
    } catch (e) {
      setState(() => _errorText = 'Could not select image: $e');
    }
  }

  int _resolveTargetKb() {
    if (_useCustomKb) {
      final parsed = int.tryParse(_customKbController.text.trim());
      if (parsed != null && parsed >= 5 && parsed <= 25000) {
        return parsed;
      }
    }
    return _selectedTargetKb;
  }

  Future _runCompression() async {
    if (_sourceFile == null) {
      setState(() => _errorText = 'Please select a photograph first.');
      return;
    }

    final targetKb = _resolveTargetKb();
    setState(() {
      _isProcessing = true;
      _errorText = null;
      _result = null;
    });

    try {
      final res = await FormReadyEngine.compressImageToTarget(
        sourceFile: _sourceFile!,
        targetKb: targetKb,
        keepPngIfPossible: _keepPng,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _isProcessing = false;
      });
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorText = 'Compression failed: $e';
      });
    }
  }

  Future _shareResult() async {
    final file = _result?.outputFile as File?;
    if (file == null || !await file.exists()) return;
    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Prepared with FormReady',
    );
  }

  String _presetLabel(int kb) => kb == 1024 ? '1 MB' : '$kb KB';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Image Compressor')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _isProcessing ? null : _pickImage,
            icon: const Icon(Icons.photo_library_rounded),
            label: Text(
              _sourceFile == null ? 'Select Image' : 'Change Selected Image',
            ),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            _StatusBanner(
              text: _errorText!,
              isSuccess: false,
            ),
          ],
          if (_sourceFile != null) ...[
            const SizedBox(height: 16),
            _PreviewCard(
              title: 'Original Image',
              subtitle: FormReadyEngine.formatBytes(_originalBytes),
              file: _sourceFile!,
            ),
            const SizedBox(height: 16),
            const Text(
              'Target File Size Presets',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._presetsKb.map((kb) {
                  final selected = !_useCustomKb && _selectedTargetKb == kb;
                  return ChoiceChip(
                    label: Text(_presetLabel(kb)),
                    selected: selected,
                    onSelected: _isProcessing
                        ? null
                        : (_) {
                            setState(() {
                              _useCustomKb = false;
                              _selectedTargetKb = kb;
                            });
                          },
                  );
                }),
                ChoiceChip(
                  label: const Text('Custom KB'),
                  selected: _useCustomKb,
                  onSelected: _isProcessing
                      ? null
                      : (_) => setState(() => _useCustomKb = true),
                ),
              ],
            ),
            if (_useCustomKb) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _customKbController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Custom target size in KB (e.g. 50, 120, 350)',
                  suffixText: 'KB',
                ),
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Prefer PNG format (for text/graphics)'),
              subtitle: const Text(
                'Turn off for JPG — JPG usually achieves smaller KB sizes for photos.',
              ),
              value: _keepPng,
              onChanged: _isProcessing
                  ? null
                  : (val) => setState(() => _keepPng = val),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isProcessing ? null : _runCompression,
              icon: _isProcessing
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
                _isProcessing ? 'Compressing...' : 'Compress Image',
              ),
            ),
          ],
          if (_result != null) ...[
            const SizedBox(height: 20),
            _StatusBanner(
              text: _result!.message as String,
              isSuccess: _result!.targetReached as bool,
            ),
            const SizedBox(height: 12),
            _PreviewCard(
              title:
                  'Compressed Output (${_result!.width}x${_result!.height}px)',
              subtitle:
                  '${FormReadyEngine.formatBytes(_result!.outputBytes as int)} '
                  '(-${(_result!.reductionPercent as double).toStringAsFixed(1)}%)',
              file: _result!.outputFile as File,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _shareResult,
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share / Save Compressed Image'),
            ),
          ],
        ],
      ),
    );
  }
}

class PassportPhotoStudioScreen extends StatefulWidget {
  const PassportPhotoStudioScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<PassportPhotoStudioScreen> createState() =>
      _PassportPhotoStudioScreenState();
}

class _PassportPhotoStudioScreenState extends State<PassportPhotoStudioScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _widthController =
      TextEditingController(text: '413');
  final TextEditingController _heightController =
      TextEditingController(text: '531');
  final TextEditingController _maxKbController =
      TextEditingController(text: '100');

  static const _presets = [
    {'label': '35x45 mm (413x531 px)', 'w': 413, 'h': 531},
    {'label': '2x2 in Square (600x600 px)', 'w': 600, 'h': 600},
    {'label': '50x50 mm (590x590 px)', 'w': 590, 'h': 590},
  ];

  File? _sourceFile;
  int _presetIndex = 0;
  bool _customSize = false;
  double _zoom = 1.0;
  double _offsetX = 0.0;
  double _offsetY = 0.0;
  bool _isProcessing = false;
  dynamic _result;
  String? _errorText;

  @override
  void dispose() {
    _widthController.dispose();
    _heightController.dispose();
    _maxKbController.dispose();
    super.dispose();
  }

  Future _pickPhoto() async {
    setState(() => _errorText = null);
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() {
      _sourceFile = File(picked.path);
      _result = null;
      _zoom = 1.0;
      _offsetX = 0.0;
      _offsetY = 0.0;
    });
  }

  Future _generatePassportPhoto() async {
    if (_sourceFile == null) {
      setState(() => _errorText = 'Select a photograph first.');
      return;
    }

    int w = _presets[_presetIndex]['w'] as int;
    int h = _presets[_presetIndex]['h'] as int;
    if (_customSize) {
      w = (int.tryParse(_widthController.text.trim()) ?? 413).clamp(80, 3000);
      h = (int.tryParse(_heightController.text.trim()) ?? 531).clamp(80, 3000);
    }
    final maxKb =
        (int.tryParse(_maxKbController.text.trim()) ?? 100).clamp(10, 5000);

    setState(() {
      _isProcessing = true;
      _errorText = null;
      _result = null;
    });

    try {
      final res = await FormReadyEngine.processPassportPhoto(
        sourceFile: _sourceFile!,
        targetWidthPx: w,
        targetHeightPx: h,
        zoomFactor: _zoom,
        offsetX: _offsetX,
        offsetY: _offsetY,
        maxKb: maxKb,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _isProcessing = false;
      });
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorText = 'Failed to prepare photo: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Passport Photo Studio')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Choose generic dimensions or enter custom pixels, adjust framing, and set a target file size. Always verify specific portal or embassy photo rules before submitting.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _isProcessing ? null : _pickPhoto,
            icon: const Icon(Icons.portrait_rounded),
            label: Text(
              _sourceFile == null ? 'Select Photograph' : 'Change Photograph',
            ),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            _StatusBanner(text: _errorText!, isSuccess: false),
          ],
          if (_sourceFile != null) ...[
            const SizedBox(height: 16),
            _PreviewCard(
              title: 'Source Photo Framing',
              subtitle: 'Zoom: ${_zoom.toStringAsFixed(1)}x',
              file: _sourceFile!,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...List.generate(_presets.length, (i) {
                  return ChoiceChip(
                    label: Text(_presets[i]['label'] as String),
                    selected: !_customSize && _presetIndex == i,
                    onSelected: (_) => setState(() {
                      _customSize = false;
                      _presetIndex = i;
                    }),
                  );
                }),
                ChoiceChip(
                  label: const Text('Custom Pixels'),
                  selected: _customSize,
                  onSelected: (_) => setState(() => _customSize = true),
                ),
              ],
            ),
            if (_customSize) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _widthController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Width (px)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _heightController,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Height (px)'),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Text('Zoom (${_zoom.toStringAsFixed(1)}x)'),
            Slider(
              value: _zoom,
              min: 1.0,
              max: 2.5,
              onChanged: (v) => setState(() => _zoom = v),
            ),
            Text('Horizontal Position (${_offsetX.toStringAsFixed(2)})'),
            Slider(
              value: _offsetX,
              min: -1.0,
              max: 1.0,
              onChanged: (v) => setState(() => _offsetX = v),
            ),
            Text('Vertical Position (${_offsetY.toStringAsFixed(2)})'),
            Slider(
              value: _offsetY,
              min: -1.0,
              max: 1.0,
              onChanged: (v) => setState(() => _offsetY = v),
            ),
            TextField(
              controller: _maxKbController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Target Max File Size (KB)',
                suffixText: 'KB',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isProcessing ? null : _generatePassportPhoto,
              icon: _isProcessing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_rounded),
              label: Text(
                _isProcessing ? 'Processing...' : 'Create Passport Photo',
              ),
            ),
          ],
          if (_result != null) ...[
            const SizedBox(height: 20),
            _StatusBanner(
              text: _result!.message as String,
              isSuccess: _result!.targetReached as bool,
            ),
            const SizedBox(height: 12),
            _PreviewCard(
              title:
                  'Final Passport Photo (${_result!.width}x${_result!.height}px)',
              subtitle:
                  FormReadyEngine.formatBytes(_result!.outputBytes as int),
              file: _result!.outputFile as File,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Share.shareXFiles(
                [XFile((_result!.outputFile as File).path)],
                text: 'Passport Photo prepared with FormReady',
              ),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share / Save Passport Photo'),
            ),
          ],
        ],
      ),
    );
  }
}

class SignatureEditorScreen extends StatefulWidget {
  const SignatureEditorScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<SignatureEditorScreen> createState() => _SignatureEditorScreenState();
}

class _SignatureEditorScreenState extends State<SignatureEditorScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _targetKbController =
      TextEditingController(text: '50');

  File? _sourceFile;
  double _contrast = 1.3;
  double _brightness = 1.05;
  bool _highContrastInk = true;
  bool _exportAsPng = false;
  bool _isProcessing = false;
  dynamic _result;
  String? _errorText;

  @override
  void dispose() {
    _targetKbController.dispose();
    super.dispose();
  }

  Future _pickSignature() async {
    setState(() => _errorText = null);
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() {
      _sourceFile = File(picked.path);
      _result = null;
    });
  }

  Future _processSignature() async {
    if (_sourceFile == null) {
      setState(() => _errorText = 'Select a signature photo first.');
      return;
    }
    final targetKb =
        (int.tryParse(_targetKbController.text.trim()) ?? 50).clamp(5, 2000);

    setState(() {
      _isProcessing = true;
      _errorText = null;
      _result = null;
    });

    try {
      final res = await FormReadyEngine.processSignature(
        sourceFile: _sourceFile!,
        targetWidthPx: 800,
        contrast: _contrast,
        brightness: _brightness,
        highContrastInk: _highContrastInk,
        exportAsPng: _exportAsPng,
        targetKb: targetKb,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _isProcessing = false;
      });
      widget.onCompleted();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorText = 'Signature processing failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Signature Editor')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _isProcessing ? null : _pickSignature,
            icon: const Icon(Icons.draw_rounded),
            label: Text(
              _sourceFile == null
                  ? 'Select Signature Image'
                  : 'Change Signature Image',
            ),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            _StatusBanner(text: _errorText!, isSuccess: false),
          ],
          if (_sourceFile != null) ...[
            const SizedBox(height: 16),
            _PreviewCard(
              title: 'Original Signature',
              subtitle: 'Ready to clean & resize',
              file: _sourceFile!,
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Clean paper background (High-contrast ink)'),
              value: _highContrastInk,
              onChanged: (v) => setState(() => _highContrastInk = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Export as PNG (Off = JPG)'),
              value: _exportAsPng,
              onChanged: (v) => setState(() => _exportAsPng = v),
            ),
            Text('Contrast (${_contrast.toStringAsFixed(2)})'),
            Slider(
              value: _contrast,
              min: 0.6,
              max: 2.2,
              onChanged: (v) => setState(() => _contrast = v),
            ),
            Text('Brightness (${_brightness.toStringAsFixed(2)})'),
            Slider(
              value: _brightness,
              min: 0.6,
              max: 1.5,
              onChanged: (v) => setState(() => _brightness = v),
            ),
            TextField(
              controller: _targetKbController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Target size (KB)',
                suffixText: 'KB',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isProcessing ? null : _processSignature,
              icon: _isProcessing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_alt_rounded),
              label: Text(
                _isProcessing ? 'Preparing Signature...' : 'Prepare Signature',
              ),
            ),
          ],
          if (_result != null) ...[
            const SizedBox(height: 20),
            _StatusBanner(
              text: _result!.message as String,
              isSuccess: _result!.targetReached as bool,
            ),
            const SizedBox(height: 12),
            _PreviewCard(
              title: 'Prepared Signature',
              subtitle:
                  FormReadyEngine.formatBytes(_result!.outputBytes as int),
              file: _result!.outputFile as File,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Share.shareXFiles(
                [XFile((_result!.outputFile as File).path)],
                text: 'Signature prepared with FormReady',
              ),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share / Save Signature'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.title,
    required this.subtitle,
    required this.file,
  });

  final String title;
  final String subtitle;
  final File file;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F6FA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              file,
              height: 210,
              width: double.infinity,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.text, required this.isSuccess});

  final String text;
  final bool isSuccess;

  @override
  Widget build(BuildContext context) {
    final bg =
        isSuccess ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2);
    final fg =
        isSuccess ? const Color(0xFF15803D) : const Color(0xFFB91C1C);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess ? Icons.check_circle_rounded : Icons.info_rounded,
            color: fg,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: fg, fontSize: 13, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
