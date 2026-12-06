import 'package:flutter/material.dart';

import '../../data/sources/filelist.dart';
import '../../core/theme.dart';

/// FileList API credentials and live catalogue browser.
class FileListSettingsTab extends StatefulWidget {
  const FileListSettingsTab({super.key});

  @override
  State<FileListSettingsTab> createState() => _FileListSettingsTabState();
}

class _ResultTag extends StatelessWidget {
  const _ResultTag({required this.label, this.highlighted = false});
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: highlighted ? VyseColors.accent.withValues(alpha: .13) : Colors.white.withValues(alpha: .055),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: highlighted ? VyseColors.accent.withValues(alpha: .28) : VyseColors.stroke),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
        color: highlighted ? VyseColors.accent : VyseColors.textDim,
      ),
    ),
  );
}

class _FileListSettingsTabState extends State<FileListSettingsTab> {
  final _username = TextEditingController();
  final _passkey = TextEditingController();
  final _query = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _fetching = false;
  bool _showPasskey = false;
  String? _message;
  bool _error = false;
  String? _category;
  List<FileListRelease> _items = const [];

  // All 27 FileList API categories, plus the RO Subbed virtual filter.
  // RO Subbed is not a separate API category; it filters release names locally.
  static const _categories = <String, String>{
    'Toate categoriile': '',
    'Filme SD': '1',
    'Filme DVD': '2',
    'Filme DVD-RO': '3',
    'Filme HD': '4',
    'FLAC': '5',
    'Filme 4K': '6',
    'XXX': '7',
    'Programe': '8',
    'Jocuri PC': '9',
    'Jocuri Console': '10',
    'Audio': '11',
    'Videoclip': '12',
    'Sport': '13',
    'TV': '14',
    'Desene': '15',
    'Docs': '16',
    'Linux': '17',
    'Diverse': '18',
    'Filme HD-RO': '19',
    'Filme Blu-Ray': '20',
    'Seriale HD': '21',
    'Mobile': '22',
    'Seriale SD': '23',
    'Anime': '24',
    'Filme 3D': '25',
    'Filme 4K Blu-Ray': '26',
    'Seriale 4K': '27',
    'RO Subbed': 'ro_subbed',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final values = await Future.wait([FileList.username(), FileList.passkey()]);
      if (mounted) {
        _username.text = values[0] ?? '';
        _passkey.text = values[1] ?? '';
      }
    } catch (_) {
      if (mounted) {
        _message = 'Nu am putut citi datele din spațiul securizat.';
        _error = true;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() { _saving = true; _message = null; _error = false; });
    try {
      await FileList.saveCredentials(username: _username.text, passkey: _passkey.text);
      if (mounted) setState(() => _message = 'Datele API au fost salvate securizat pe acest telefon.');
    } catch (e) {
      if (mounted) setState(() { _message = e.toString().replaceFirst('FormatException: ', ''); _error = true; });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    setState(() { _testing = true; _message = null; _error = false; });
    try {
      await FileList.saveCredentials(username: _username.text, passkey: _passkey.text);
      final items = await FileList.latest(limit: 5);
      if (mounted) setState(() => _message = 'Conexiune API reușită. FileList a returnat ${items.length} rezultate recente.');
    } catch (e) {
      if (mounted) setState(() { _message = e.toString().replaceFirst('Exception: ', ''); _error = true; });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _browse({bool search = false}) async {
    if (_fetching) return;
    setState(() { _fetching = true; _message = null; _error = false; });
    try {
      await FileList.saveCredentials(username: _username.text, passkey: _passkey.text);
      final category = _category;
      final query = _query.text.trim();
      final roSubbedOnly = category == 'ro_subbed';
      final apiCategory = roSubbedOnly ? null : category;
      final fetched = search && query.isNotEmpty
          ? await FileList.search(title: query, category: apiCategory)
          : await FileList.latest(limit: 100, category: apiCategory);
      final results = roSubbedOnly
          ? fetched.where((item) => item.isRoSubbed).toList()
          : fetched;
      if (mounted) {
        setState(() {
          _items = results;
          _message = results.isEmpty
              ? 'Nu au fost găsite rezultate.'
              : '${results.length} rezultate afișate.';
        });
      }
    } catch (e) {
      if (mounted) setState(() { _message = e.toString().replaceFirst('Exception: ', ''); _error = true; });
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _clear() async {
    await FileList.clear();
    _username.clear();
    _passkey.clear();
    if (mounted) setState(() {
      _items = const [];
      _message = 'Datele FileList au fost șterse de pe acest dispozitiv.';
    });
  }

  @override
  void dispose() {
    _username.dispose();
    _passkey.dispose();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: VyseColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VyseColors.stroke),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('FileList API', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(
              'Introdu username-ul FileList și passkey-ul API (NU parola contului). Datele sunt păstrate doar în spațiul securizat al telefonului. Nu le trimite în chat.',
              style: TextStyle(fontSize: 13, color: VyseColors.textDim, height: 1.45),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else ...[
              TextField(
                controller: _username,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: 'Username FileList', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passkey,
                obscureText: !_showPasskey,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Passkey API FileList',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _showPasskey ? 'Ascunde' : 'Afișează',
                    onPressed: () => setState(() => _showPasskey = !_showPasskey),
                    icon: Icon(_showPasskey ? Icons.visibility_off : Icons.visibility),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: _saving || _loading ? null : _save,
                  child: Text(_saving ? 'Se salvează…' : 'Salvează'),
                ),
                OutlinedButton(
                  onPressed: _testing || _loading ? null : _test,
                  child: Text(_testing ? 'Se verifică…' : 'Testează API'),
                ),
                TextButton(onPressed: _loading ? null : _clear, child: const Text('Șterge')),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: VyseColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VyseColors.stroke),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Catalog FileList', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
              'Răsfoiește cele mai noi torrenturi sau caută direct în catalogul FileList. API-ul returnează până la 100 de intrări la listarea celor mai recente.',
              style: TextStyle(fontSize: 13, color: VyseColors.textDim, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _query,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _browse(search: true),
              decoration: InputDecoration(
                labelText: 'Caută film, serial sau IMDb',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: 'Caută',
                  onPressed: _fetching ? null : () => _browse(search: true),
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category ?? '',
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Categorie', border: OutlineInputBorder()),
              items: [
                for (final entry in _categories.entries)
                  DropdownMenuItem<String>(value: entry.value, child: Text(entry.key)),
              ],
              onChanged: _fetching ? null : (value) => setState(() => _category = value == '' ? null : value),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _fetching ? null : () => _browse(),
                  icon: const Icon(Icons.new_releases_outlined),
                  label: const Text('Cele mai noi'),
                ),
                OutlinedButton.icon(
                  onPressed: _fetching ? null : () => _browse(search: true),
                  icon: const Icon(Icons.search),
                  label: const Text('Caută'),
                ),
              ],
            ),
            if (_fetching) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(_message!, style: TextStyle(fontSize: 13, color: _error ? Colors.redAccent : VyseColors.accent)),
            ],
            if (_items.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Divider(color: VyseColors.stroke),
              for (var i = 0; i < _items.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2, right: 10),
                        child: Icon(Icons.movie_outlined, size: 20, color: VyseColors.accent),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_items[i].title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (_items[i].quality.isNotEmpty)
                                  _ResultTag(label: _items[i].quality, highlighted: true),
                                if (_items[i].category.isNotEmpty)
                                  _ResultTag(label: _items[i].category),
                                if (_items[i].description.isNotEmpty)
                                  _ResultTag(label: _items[i].description),
                                if (_items[i].size.isNotEmpty)
                                  _ResultTag(label: _items[i].size),
                                if (_items[i].seeders.isNotEmpty)
                                  _ResultTag(label: '↑ ${_items[i].seeders} seeders', highlighted: true),
                                if (_items[i].freeleech)
                                  const _ResultTag(label: 'FREELEECH', highlighted: true),
                                if (_items[i].doubleup)
                                  const _ResultTag(label: '2X'),
                                if (_items[i].published.isNotEmpty)
                                  _ResultTag(label: _items[i].published),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (i != _items.length - 1) const Divider(height: 1, color: VyseColors.stroke),
              ],
            ],
          ],
        ),
      ),
    ],
  );
}
