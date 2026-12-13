import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

void main() {
  runApp(const GloomAdminApp());
}

const String firebaseDbUrl =
    'https://tecpro-web-default-rtdb.asia-southeast1.firebasedatabase.app';

const Map<String, String> categoryLabels = {
  'hair': 'Hair Care',
  'nail': 'Nail Care',
  'skin': 'Skincare',
  'leg': 'Legs & Body',
  'lip': 'Lips',
  'intimate': 'Underarms & Intimate',
  'perfume': 'Perfumes & Mist',
  'makeup': 'Makeup & Tools',
};

class GloomAdminApp extends StatelessWidget {
  const GloomAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gloom Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0E1117),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF38BDF8),
          secondary: Color(0xFF10B981),
        ),
      ),
      home: const AdminHomePage(),
    );
  }
}

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  final _rawCtrl = TextEditingController();
  final _linkCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _shadesCtrl = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  Uint8List? _selectedImageBytes;
  String? _imageDataUrl;

  String _selectedCategory = 'hair';
  bool _isPublishing = false;
  String? _statusMsg;

  Future<void> _smartPaste() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = (clip?.text ?? _rawCtrl.text).trim();
    if (raw.isEmpty) {
      _showMsg('Clipboard is empty. Copy a Daraz link/share text first.');
      return;
    }
    _rawCtrl.text = raw;

    // Extract URL
    final urlMatch = RegExp(r'https?://\S+').firstMatch(raw);
    if (urlMatch != null) {
      _linkCtrl.text = urlMatch.group(0)!.trim();
    }

    // Extract Price (Rs. 1,391 / LKR 1,391)
    final priceMatch =
        RegExp(r'(?:Rs\.?|LKR)\s?[\d,]+(?:\.\d{1,2})?', caseSensitive: false)
            .firstMatch(raw);
    if (priceMatch != null) {
      _priceCtrl.text = priceMatch.group(0)!.trim();
    }

    // Extract Product Name (remove URL, price, separators)
    String cleaned = raw;
    if (urlMatch != null) cleaned = cleaned.replaceAll(urlMatch.group(0)!, '');
    if (priceMatch != null) {
      cleaned = cleaned.replaceAll(priceMatch.group(0)!, '');
    }
    cleaned = cleaned
        .replaceAll(RegExp(r'\s*\|\s*'), ' ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    if (cleaned.isNotEmpty) {
      _nameCtrl.text = cleaned;
    }

    _showMsg('Extracted! Pick a photo from Gallery and tap Publish.');
  }

  Future<void> _pickPhoto() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 70,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final base64Str = base64Encode(bytes);
      setState(() {
        _selectedImageBytes = bytes;
        _imageDataUrl = 'data:image/jpeg;base64,$base64Str';
      });
      _showMsg('Photo ready!');
    } catch (e) {
      _showMsg('Could not pick photo: $e');
    }
  }

  Future<void> _publishProduct() async {
    if (_nameCtrl.text.trim().isEmpty ||
        _priceCtrl.text.trim().isEmpty ||
        _linkCtrl.text.trim().isEmpty) {
      _showMsg('Name, Price, and Daraz Link are required.');
      return;
    }
    if (_imageDataUrl == null) {
      _showMsg('Please pick a product photo from Gallery.');
      return;
    }

    setState(() => _isPublishing = true);

    final shades = _shadesCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final payload = {
      'category': _selectedCategory,
      'tag': categoryLabels[_selectedCategory] ?? 'Beauty',
      'name': _nameCtrl.text.trim(),
      'price': _priceCtrl.text.trim(),
      'desc': _descCtrl.text.trim(),
      'image': _imageDataUrl,
      'link': _linkCtrl.text.trim(),
      'shades': shades,
    };

    try {
      final res = await http.post(
        Uri.parse('$firebaseDbUrl/gloom_products.json'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        _showMsg('Published to Gloom website!');
        setState(() {
          _rawCtrl.clear();
          _linkCtrl.clear();
          _nameCtrl.clear();
          _priceCtrl.clear();
          _descCtrl.clear();
          _shadesCtrl.clear();
          _selectedImageBytes = null;
          _imageDataUrl = null;
        });
      } else {
        _showMsg('Publish failed (${res.statusCode}).');
      }
    } catch (e) {
      _showMsg('Error: $e');
    } finally {
      setState(() => _isPublishing = false);
    }
  }

  void _showMsg(String msg) {
    setState(() => _statusMsg = msg);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF1E293B),
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22).withOpacity(0.88),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: child,
        ),
      ),
    );
  }

  InputDecoration _inputDec(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Color(0xFFCBD5E1)),
      hintStyle: const TextStyle(color: Color(0xFF64748B)),
      filled: true,
      fillColor: const Color(0xFF0D1117),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.14)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.12)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Gloom Admin',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF0E1117),
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0E1117), Color(0xFF131A26)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _glassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _rawCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: _inputDec(
                        'Daraz Share Text / Link',
                        hint: 'Paste from Daraz Share -> Copy',
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _smartPaste,
                      icon: const Icon(Icons.content_paste_go,
                          color: Colors.white),
                      label: const Text(
                        'Smart Paste & Extract',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (_statusMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _statusMsg!,
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _glassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_selectedImageBytes != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _selectedImageBytes!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    OutlinedButton.icon(
                      onPressed: _pickPhoto,
                      icon: const Icon(Icons.photo_library_outlined,
                          color: Color(0xFF38BDF8)),
                      label: Text(
                        _selectedImageBytes == null
                            ? 'Pick Photo from Gallery'
                            : 'Change Photo',
                        style: const TextStyle(color: Colors.white),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF38BDF8)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: _selectedCategory,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDec('Category'),
                      dropdownColor: const Color(0xFF1E293B),
                      items: categoryLabels.entries
                          .map((e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedCategory = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDec('Product Name'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _priceCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDec('Price (LKR)', hint: 'Rs. 1,391'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _linkCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDec('Daraz Affiliate Link'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descCtrl,
                      style: const TextStyle(color: Colors.white),
                      maxLines: 3,
                      decoration: _inputDec('Short Description (Optional)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _shadesCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDec(
                        'Color Shades (Optional)',
                        hint: '#e11d48, #db2777',
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _isPublishing ? null : _publishProduct,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _isPublishing ? 'Publishing...' : 'Publish to Gloom',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
