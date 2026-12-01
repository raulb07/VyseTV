// FileList official API integration. Credentials are stored only in secure storage.
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class FileListRelease {
  const FileListRelease({
    required this.title,
    required this.downloadUrl,
    required this.imdbId,
    required this.category,
    required this.size,
    required this.seeders,
    required this.published,
  });

  final String title;
  final String downloadUrl;
  final String? imdbId;
  final String category;
  final String size;
  final String seeders;
  final String published;
}

class FileList {
  FileList._();

  static const _storage = FlutterSecureStorage();
  static const _usernameKey = 'filelist.api.username';
  static const _passkeyKey = 'filelist.api.passkey';
  static const _legacyRssKey = 'filelist.rss.url';

  static Future<void> saveCredentials({
    required String username,
    required String passkey,
  }) async {
    final user = username.trim();
    final key = passkey.trim();
    if (user.isEmpty || key.isEmpty) {
      throw const FormatException('Introdu username-ul și passkey-ul FileList.');
    }
    await _storage.write(key: _usernameKey, value: user);
    await _storage.write(key: _passkeyKey, value: key);
  }

  static Future<String?> username() => _storage.read(key: _usernameKey);
  static Future<String?> passkey() async {
    final saved = await _storage.read(key: _passkeyKey);
    if (saved != null && saved.isNotEmpty) return saved;
    // Migrate the passkey already saved in the previous RSS configuration without exposing it.
    final legacy = await _storage.read(key: _legacyRssKey);
    final uri = legacy == null ? null : Uri.tryParse(legacy);
    final migrated = uri?.queryParameters['passkey'];
    if (migrated != null && migrated.isNotEmpty) {
      await _storage.write(key: _passkeyKey, value: migrated);
      await _storage.delete(key: _legacyRssKey);
      return migrated;
    }
    return null;
  }

  static Future<void> clear() async {
    await _storage.delete(key: _usernameKey);
    await _storage.delete(key: _passkeyKey);
  }

  static Future<Map<String, String>> _headers() async {
    final user = await username();
    final key = await passkey();
    if (user == null || user.isEmpty || key == null || key.isEmpty) {
      throw const FormatException('Configurează username-ul și passkey-ul FileList în Profil → FileList.');
    }
    final token = base64Encode(utf8.encode('$user:$key'));
    return {
      'Authorization': 'Basic $token',
      'Accept': 'application/json',
      'User-Agent': 'VyseTV/1.0',
    };
  }

  static Future<List<FileListRelease>> _request(Map<String, String> params) async {
    final response = await http.get(
      Uri.https('filelist.io', '/api.php', params),
      headers: await _headers(),
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Autentificare FileList nereușită. Verifică username-ul și passkey-ul.');
    }
    if (response.statusCode == 429) {
      throw Exception('Ai atins limita FileList de cereri pe oră. Încearcă mai târziu.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('FileList a răspuns cu HTTP ${response.statusCode}.');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) {
      throw const FormatException('Răspuns API FileList neașteptat.');
    }
    return [
      for (final raw in decoded)
        if (raw is Map<String, dynamic> &&
            (raw['name']?.toString().isNotEmpty ?? false) &&
            (raw['download_link']?.toString().isNotEmpty ?? false))
          FileListRelease(
            title: raw['name'].toString(),
            downloadUrl: raw['download_link'].toString(),
            imdbId: _cleanImdb(raw['imdb']?.toString()),
            category: raw['small_description']?.toString() ?? raw['category']?.toString() ?? '',
            size: _formatSize(raw['size']),
            seeders: (raw['seeders'] ?? raw['seeders_count'] ?? raw['seed'] ?? '').toString(),
            published: raw['added']?.toString() ?? '',
          ),
    ];
  }

  /// Search the full FileList index by IMDb ID or release name.
  static Future<List<FileListRelease>> search({
    required String title,
    String? imdbId,
    int? year,
    String? category,
  }) async {
    final imdb = _cleanImdb(imdbId);
    final query = imdb ?? title.trim();
    if (query.isEmpty) return const [];
    return _request({
      'action': 'search-torrents',
      'type': imdb == null ? 'name' : 'imdb',
      'query': query,
      if (category != null && category.isNotEmpty) 'category': category,
      if (imdb != null && title.trim().isNotEmpty) 'name': title.trim(),
    });
  }

  /// Browse the newest torrents. FileList currently caps this endpoint at 100 per request.
  static Future<List<FileListRelease>> latest({
    int limit = 100,
    String? category,
  }) async {
    final safeLimit = limit.clamp(1, 100);
    return _request({
      'action': 'latest-torrents',
      'limit': '$safeLimit',
      if (category != null && category.isNotEmpty) 'category': category,
    });
  }

  static String? _cleanImdb(String? value) {
    if (value == null) return null;
    final match = RegExp(r'tt\d+', caseSensitive: false).firstMatch(value);
    return match?.group(0)?.toLowerCase();
  }

  static String _formatSize(dynamic value) {
    final bytes = num.tryParse(value?.toString() ?? '');
    if (bytes == null || bytes <= 0) return value?.toString() ?? '';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var amount = bytes.toDouble();
    var unit = 0;
    while (amount >= 1024 && unit < units.length - 1) {
      amount /= 1024;
      unit++;
    }
    return '${amount.toStringAsFixed(amount >= 10 || unit == 0 ? 0 : 1)} ${units[unit]}';
  }
}
