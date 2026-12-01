import 'package:flutter/material.dart';

import '../../data/sources/filelist.dart';
import '../../core/theme.dart';

/// Settings > FileList. API credentials are stored in the device secure storage.
class FileListSettingsTab extends StatefulWidget {
  const FileListSettingsTab({super.key});

  @override
  State<FileListSettingsTab> createState() => _FileListSettingsTabState();
}

class _FileListSettingsTabState extends State<FileListSettingsTab> {
  final _username = TextEditingController();
  final _passkey = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _showPasskey = false;
  String? _message;
  bool _error = false;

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

  Future<void> _clear() async {
    await FileList.clear();
    _username.clear();
    _passkey.clear();
    if (mounted) setState(() => _message = 'Datele FileList au fost șterse de pe acest dispozitiv.');
  }

  @override
  void dispose() {
    _username.dispose();
    _passkey.dispose();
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
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(_message!, style: TextStyle(fontSize: 13, color: _error ? Colors.redAccent : VyseColors.accent)),
            ],
          ],
        ),
      ),
    ],
  );
}
