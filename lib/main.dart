import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;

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
  final _linkCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _imageCtrl = TextEditingController();
  final _shadesCtrl = TextEditingController();

  String _selectedCategory = 'hair';
  bool _isFetching = false;
  bool _isPublishing = false;
  String? _statusMsg;

  Future<void> _pasteAndFetch() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (clip?.text != null && clip!.text!.trim().isNotEmpty) {
      _linkCtrl.text = clip.text!.trim();
    }
    if (_linkCtrl.text.trim().isEmpty) {
      _showMsg('Please paste a Daraz product link first.');
      return;
    }

    setState(() {
      _isFetching = true;
      _statusMsg = 'Fetching product details...';
    });

    try {
      final uri = Uri.parse(_linkCtrl.text.trim());
      final response = await http.get(uri, headers: {
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      }).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final doc = html_parser.parse(response.body);

        final ogTitle = doc
                .querySelector('meta[property="og:title"]')
                ?.attributes['content'] ??
            doc.querySelector('title')?.text ??
            '';
        final ogDesc = doc
                .querySelector('meta[property="og:description"]')
                ?.attributes['content'] ??
            '';
        final ogImage = doc
                .querySelector('meta[property="og:image"]')
                ?.attributes['content'] ??
            '';

        if (ogTitle.isNotEmpty) {
          _nameCtrl.text = ogTitle
              .replaceAll('| Daraz.lk', '')
              .replaceAll('- Daraz.lk', '')
              .trim();
        }
        if (ogDesc.isNotEmpty) {
          _descCtrl.text = ogDesc.trim();
        }
        if (ogImage.isNotEmpty) {
          _imageCtrl.text =
              ogImage.startsWith('//') ? 'https:$ogImage' : ogImage;
        }

        final priceMatch = RegExp(r'Rs\.?\s?[\d,]+').firstMatch(response.body);
        if (priceMatch != null) {
          _priceCtrl.text = priceMatch.group(0) ?? '';
        }

        _showMsg('Details fetched! Review and tap Publish.');
      } else {
        _showMsg(
            'Could not auto-fetch (status ${response.statusCode}). Fill fields manually.');
      }
    } catch (e) {
      _showMsg(
          'Auto-fetch blocked by Daraz or network error. Fill fields manually.');
    } finally {
      setState(() => _isFetching = false);
    }
  }

  Future<void> _publishProduct() async {
    if (_nameCtrl.text.trim().isEmpty ||
        _priceCtrl.text.trim().isEmpty ||
        _linkCtrl.text.trim().isEmpty) {
      _showMsg('Name, Price, and Daraz Link are required.');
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
      'image': _imageCtrl.text.trim(),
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
        _linkCtrl.clear();
        _nameCtrl.clear();
        _priceCtrl.clear();
        _descCtrl.clear();
        _imageCtrl.clear();
        _shadesCtrl.clear();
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
            color: const Color(0xFF161B22).withOpacity(0.85),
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
                      controller: _linkCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDec(
                        'Daraz Product / Affiliate Link',
                        hint: 'https://www.daraz.lk/products/...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _isFetching ? null : _pasteAndFetch,
                      icon: _isFetching
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome, color: Colors.white),
                      label: Text(
                        _isFetching ? 'Fetching...' : 'Paste & Auto-Fetch',
                        style: const TextStyle(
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
                      controller: _imageCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDec('Photo URL'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descCtrl,
                      style: const TextStyle(color: Colors.white),
                      maxLines: 3,
                      decoration: _inputDec('Short Description'),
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
