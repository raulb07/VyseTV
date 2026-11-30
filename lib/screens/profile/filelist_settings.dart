import 'package:flutter/material.dart';

import '../../data/sources/filelist.dart';
import '../../core/theme.dart';

/// Settings > FileList. The RSS address is stored in the device keychain.
class FileListSettingsTab extends StatefulWidget {
  const FileListSettingsTab({super.key});

  @override
  State<FileListSettingsTab> createState() => _FileListSettingsTabState();
}

class _FileListSettingsTabState extends State<FileListSettingsTab> {
  final _controller = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _showAddress = false;
  String? _message;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final value = await FileList.feedUrl();
      if (mounted) _controller.text = value ?? '';
    } catch (_) {
      if (mounted) {
        _message = 'Nu am putut citi adresa salvată în spațiul securizat.';
        _error = true;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() { _saving = true; _message = null; });
    try {
      await FileList.saveFeedUrl(_controller.text);
      if (mounted) setState(() => _message = 'Adresa RSS a fost salvată în siguranță pe acest dispozitiv.');
    } catch (e) {
      if (mounted) setState(() { _message = e.toString().replaceFirst('FormatException: ', ''); _error = true; });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    setState(() { _testing = true; _message = null; _error = false; });
    try {
      await FileList.saveFeedUrl(_controller.text);
      final items = await FileList.releases();
      if (mounted) setState(() => _message = 'Conexiune reușită. Feed-ul conține ${items.length} elemente.');
    } catch (e) {
      if (mounted) setState(() { _message = 'Nu am putut citi feed-ul: ${e.toString()}'; _error = true; });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _clear() async {
    await FileList.clear();
    _controller.clear();
    if (mounted) setState(() => _message = 'Adresa FileList a fost ștearsă de pe acest dispozitiv.');
  }

  @override
  void dispose() {
    _controller.dispose();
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
            const Text('FileList RSS', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(
              'Introdu adresa RSS personală FileList. Aceasta conține o cheie privată: rămâne doar în spațiul securizat al telefonului și nu este trimisă în contul VyseTV.',
              style: TextStyle(fontSize: 13, color: VyseColors.textDim, height: 1.45),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else
              TextField(
                controller: _controller,
                obscureText: !_showAddress,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'Adresa RSS FileList',
                  hintText: 'https://…',
                  suffixIcon: IconButton(
                    tooltip: _showAddress ? 'Ascunde adresa' : 'Afișează adresa',
                    onPressed: () => setState(() => _showAddress = !_showAddress),
                    icon: Icon(_showAddress ? Icons.visibility_off : Icons.visibility),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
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
                  child: Text(_testing ? 'Se verifică…' : 'Testează feed-ul'),
                ),
                TextButton(
                  onPressed: _loading ? null : _clear,
                  child: const Text('Șterge'),
                ),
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
