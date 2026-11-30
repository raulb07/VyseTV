// Personal FileList RSS integration. The feed URL contains a private passkey,
// so it is kept only in the Android/iOS secure keychain, never in SharedPreferences.
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

class FileListRelease {
  const FileListRelease({
    required this.title,
    required this.downloadUrl,
    required this.imdbId,
    required this.category,
    required this.size,
    required this.published,
  });

  final String title;
  final String downloadUrl;
  final String? imdbId;
  final String category;
  final String size;
  final String published;
}

class FileList {
  FileList._();

  static const _storage = FlutterSecureStorage();
  static const _key = 'filelist.rss.url';

  /// Save the personal RSS address on this device only.
  static Future<void> saveFeedUrl(String value) async {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) {
      throw const FormatException('Introdu un link RSS HTTP sau HTTPS valid.');
    }
    await _storage.write(key: _key, value: value.trim());
  }

  static Future<String?> feedUrl() => _storage.read(key: _key);

  static Future<void> clear() => _storage.delete(key: _key);

  /// Read the configured RSS feed. Never log the URL or response: both contain private links.
  static Future<List<FileListRelease>> releases({int limit = 500}) async {
    final address = await feedUrl();
    if (address == null || address.isEmpty) return const [];
    final uri = Uri.tryParse(address);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) {
      throw const FormatException('Linkul RSS FileList nu este valid.');
    }

    final response = await http.get(uri, headers: const {
      'Accept': 'application/rss+xml, application/xml, text/xml, */*',
      'User-Agent': 'VyseTV/1.0',
    }).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('FileList a răspuns cu HTTP ${response.statusCode}.');
    }

    final document = XmlDocument.parse(utf8.decode(response.bodyBytes, allowMalformed: true));
    final items = document.findAllElements('item').take(limit);
    return [
      for (final item in items)
        if (_text(item, 'title').isNotEmpty && _text(item, 'link').isNotEmpty)
          FileListRelease(
            title: _text(item, 'title'),
            downloadUrl: _text(item, 'link'),
            imdbId: _imdb(_text(item, 'description')),
            category: _text(item, 'category'),
            size: _size(_text(item, 'description')),
            published: _text(item, 'pubDate'),
          ),
    ];
  }

  /// Prefer exact IMDb matching; fall back to normalized title and optional release year.
  static Future<List<FileListRelease>> search({
    required String title,
    String? imdbId,
    int? year,
    int limit = 500,
  }) async {
    final all = await releases(limit: limit);
    final wantedImdb = _cleanImdb(imdbId);
    if (wantedImdb != null) {
      final exact = all.where((r) => _cleanImdb(r.imdbId) == wantedImdb).toList();
      if (exact.isNotEmpty) return exact;
    }

    final wanted = _normalize(title);
    if (wanted.isEmpty) return const [];
    final yearText = year == null ? null : year.toString();
    return all.where((r) {
      final candidate = _normalize(r.title);
      final titleMatches = candidate.contains(wanted) || wanted.contains(candidate);
      final yearMatches = yearText == null || r.title.contains(yearText);
      return titleMatches && yearMatches;
    }).toList();
  }

  static String _text(XmlElement parent, String name) =>
      parent.getElement(name)?.innerText.trim() ?? '';

  static String? _imdb(String text) {
    final match = RegExp(r'imdb\\.com/title/(tt\\d+)', caseSensitive: false).firstMatch(text);
    return match?.group(1)?.toLowerCase();
  }

  static String _size(String text) {
    final match = RegExp(r'Size\\s*:\\s*([^<\\r\\n]+)', caseSensitive: false).firstMatch(text);
    return match?.group(1)?.trim() ?? '';
  }

  static String? _cleanImdb(String? value) {
    if (value == null) return null;
    final match = RegExp(r'tt\\d+', caseSensitive: false).firstMatch(value);
    return match?.group(0)?.toLowerCase();
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'\\.\\w{2,4}$'), '')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
}
