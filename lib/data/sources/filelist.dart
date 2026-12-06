// FileList official API integration. Credentials stay in Android/iOS secure storage.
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
    this.description = '',
    this.freeleech = false,
    this.doubleup = false,
    this.internal = false,
    this.moderated = false,
  });

  final String title;
  final String downloadUrl;
  final String? imdbId;
  final String category;
  final String description;
  final String size;
  final String seeders;
  final String published;
  final bool freeleech;
  final bool doubleup;
  final bool internal;
  final bool moderated;

  String get quality {
    final text = title.toUpperCase();
    for (final q in ['2160P', '4K', '1080P', '720P', '576P', '480P']) {
      if (text.contains(q)) return q == '2160P' ? '4K' : q;
    }
    if (text.contains('BLURAY') || text.contains('BLU-RAY')) return 'BluRay';
    if (text.contains('WEB-DL')) return 'WEB-DL';
    if (text.contains('WEBRIP')) return 'WEBRip';
    return '';
  }

  bool get isRoSubbed =>
      RegExp(r'(RO[ ._-]*SUB(?:BED)?|RO[ ._-]*SUBTITL(?:AT|ED))', caseSensitive: false)
          .hasMatch(title);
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
    // Migrate an existing local RSS passkey without displaying or logging it.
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
      throw const FormatException('Configurează username-ul și passkey-ul FileList în Profil → Addons → Your addons → Configure.');
    }
    final token = base64Encode(utf8.encode('$user:$key'));
    return {
      'Authorization': 'Basic $token',
      'Accept': 'application/json',
      'User-Agent': 'VyseTV raulb07',
    };
  }

  static Future<List<FileListRelease>> _request(Map<String, String> params) async {
    final response = await http.get(
      Uri.https('filelist.io', '/api.php', params),
      headers: await _headers(),
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Autentificare FileList nereușită. Verifică username-ul și passkey-ul API.');
    }
    if (response.statusCode == 429) {
      throw Exception('Ai atins limita de cereri FileList pe oră. Încearcă mai târziu.');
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
            category: raw['category']?.toString() ?? '',
            description: raw['small_description']?.toString() ?? '',
            size: _formatSize(raw['size']),
            seeders: (raw['seeders'] ?? raw['seeders_count'] ?? raw['seed'] ?? '').toString(),
            published: raw['upload_date']?.toString() ?? raw['added']?.toString() ?? '',
            freeleech: _flag(raw['freeleech']),
            doubleup: _flag(raw['doubleup']),
            internal: _flag(raw['internal']),
            moderated: _flag(raw['moderated']),
          ),
    ];
  }

  static Future<List<FileListRelease>> search({
    required String title,
    String? imdbId,
    int? year,
    String? category,
    int? season,
    int? episode,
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
      if (season != null) 'season': '$season',
      if (episode != null) 'episode': '$episode',
    });
  }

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

  static bool _flag(dynamic value) =>
      value == true || value?.toString() == '1' || value?.toString().toLowerCase() == 'true';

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
