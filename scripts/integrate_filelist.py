from pathlib import Path

root = Path(".")

# The workflow copies the maintained FileList API and settings UI from this repository
# into the clean upstream checkout before running this script.
for required in (
    root / "lib/data/sources/filelist.dart",
    root / "lib/screens/profile/filelist_settings.dart",
):
    if not required.is_file():
        raise SystemExit(f"Missing maintained FileList component: {required}")

# Remove invalid const qualifiers where widgets depend on runtime theme colors.
# These widgets are built with VyseColors getters, which are not const expressions.
for relative in ("lib/screens/profile/profile_page.dart", "lib/screens/profile/filelist_settings.dart"):
    target = root / relative
    if target.is_file():
        source = target.read_text()
        for widget in ("Icon", "Text", "Divider", "Padding"):
            source = source.replace(f"const {widget}(", f"{widget}(")
        target.write_text(source)

# Persist the addon toggle and its position in Settings > Addons > Your addons.
p = root / "lib/data/app_settings.dart"
s = p.read_text()
needle = "  static final addons = Setting<String>('addons.list', '[]');"
if "static final fileListEnabled" not in s:
    if needle not in s:
        raise SystemExit("Could not locate AppSettings.addons")
    s = s.replace(
        needle,
        needle
        + "\n  // Built-in FileList source addon: local enable state and position in Your addons.\n"
        + "  static final fileListEnabled = Setting<bool>('addons.filelist.enabled', true);\n"
        + "  static final fileListPosition = Setting<int>('addons.filelist.position', 0);",
        1,
    )
if "addons, fileListEnabled, fileListPosition," not in s:
    if "        addons, streamingMode," not in s:
        raise SystemExit("Could not locate AppSettings._all addon entry")
    s = s.replace(
        "        addons, streamingMode,",
        "        addons, fileListEnabled, fileListPosition, streamingMode,",
        1,
    )
p.write_text(s)

# Add FileList to the same Your addons list as native/Stremio addons.
p = root / "lib/screens/profile/profile_page.dart"
s = p.read_text()
if "import 'filelist_settings.dart';" not in s:
    anchor = "import 'account_sheet.dart';"
    if anchor not in s:
        raise SystemExit("Could not locate profile imports")
    s = s.replace(anchor, anchor + "\nimport 'filelist_settings.dart';", 1)

row = r'''
// FileList is built in, but is presented alongside installed addons so its order,
// enable switch and configuration are in one predictable place.
class _FileListAddonRow extends StatefulWidget {
  const _FileListAddonRow({required this.index, required this.count, required this.onMove});
  final int index;
  final int count;
  final ValueChanged<int> onMove;

  @override
  State<_FileListAddonRow> createState() => _FileListAddonRowState();
}

class _FileListAddonRowState extends State<_FileListAddonRow> {
  bool _configuring = false;

  @override
  Widget build(BuildContext context) {
    final phone = Layout.isPhone(context);
    return ListenableBuilder(
      listenable: AppSettings.fileListEnabled,
      builder: (context, _) {
        final on = AppSettings.fileListEnabled.value;
        final logo = Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(Icons.cloud_download_outlined, color: VyseColors.textDim, size: 23),
        );
        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('FileList', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: on ? VyseColors.text : VyseColors.textDim)),
                if (on) const _Kind('Built in', Icons.verified_outlined),
                if (!on) const _Kind('Off', Icons.block_rounded),
                const _Kind('Sources', Icons.play_circle_outline_rounded),
              ],
            ),
            const SizedBox(height: 5),
            const Text(
              'Personal torrent catalogue · API credentials stay on this device',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: VyseColors.textDim, height: 1.35),
            ),
          ],
        );
        final controls = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _IconAction(icon: Icons.arrow_upward_rounded, tooltip: 'Move up', onTap: widget.index == 0 ? null : () => widget.onMove(-1)),
            _IconAction(icon: Icons.arrow_downward_rounded, tooltip: 'Move down', onTap: widget.index == widget.count - 1 ? null : () => widget.onMove(1)),
            _IconAction(icon: Icons.tune_rounded, tooltip: _configuring ? 'Close configuration' : 'Configure', onTap: () => setState(() => _configuring = !_configuring)),
            const SizedBox(width: 8),
            _Switch(value: on, onChanged: AppSettings.fileListEnabled.set),
          ],
        );

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: phone
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [logo, const SizedBox(width: 14), Expanded(child: info)],
                        ),
                        const SizedBox(height: 10),
                        Align(alignment: Alignment.centerRight, child: controls),
                      ],
                    )
                  : Row(
                      children: [
                        logo,
                        const SizedBox(width: 16),
                        Expanded(child: info),
                        const SizedBox(width: 16),
                        controls,
                      ],
                    ),
            ),
            if (_configuring) const FileListSettingsTab(),
            const Divider(height: 1, thickness: 1, color: VyseColors.stroke),
          ],
        );
      },
    );
  }
}

'''
if "class _FileListAddonRow extends StatefulWidget" not in s:
    anchor = "class _AddonsTab extends StatefulWidget {"
    if anchor not in s:
        raise SystemExit("Could not locate _AddonsTab for FileList row")
    s = s.replace(anchor, row + anchor, 1)

method = r'''
  List<Widget> _orderedAddonRows(List<Addon> addons) {
    final count = addons.length + 1;
    final position = AppSettings.fileListPosition.value.clamp(0, addons.length).toInt();
    final rows = <Widget>[];
    var addonIndex = 0;
    for (var i = 0; i < count; i++) {
      if (i == position) {
        rows.add(_FileListAddonRow(
          index: i,
          count: count,
          onMove: (delta) => AppSettings.fileListPosition.set((position + delta).clamp(0, addons.length).toInt()),
        ));
      } else {
        final addon = addons[addonIndex++];
        rows.add(_AddonRow(addon: addon, first: i == 0, last: i == count - 1));
      }
    }
    return rows;
  }

'''
if "List<Widget> _orderedAddonRows" not in s:
    anchor = "  @override\n  Widget build(BuildContext context) => Column(\n    children: [\n      const _StreamingModeNote(),"
    if anchor not in s:
        raise SystemExit("Could not locate _AddonsTab build method")
    s = s.replace(anchor, method + anchor, 1)

import re
pattern = re.compile(
    r":\s*\[for\s*\(final \(i, a\) in list\.indexed\)\s*_AddonRow\(addon: a, first: i == 0, last: i == list\.length - 1\)\]"
)
s, count = pattern.subn(": _orderedAddonRows(list)", s, count=1)
if count != 1:
    print("DIAGNOSTIC: exact addon row expression not found after whitespace-tolerant match")
    for i, line in enumerate(s.splitlines()):
        if "list.indexed" in line or "_AddonRow(addon: a" in line:
            print(f"{i + 1}: {line}")
    raise SystemExit("Could not replace Your addons row expression")
p.write_text(s)

# Inject FileList results into the native sources page. Search IMDb first, then a small
# set of title/episode variants to stay well below the FileList API request limit.
p = root / "lib/screens/player/sources_page.dart"
s = p.read_text()
if "import '../../data/sources/filelist.dart';" not in s:
    anchor = "import '../../data/sources/addons.dart';"
    if anchor not in s:
        raise SystemExit("Could not locate sources imports")
    extra = "\nimport '../../data/sources/filelist.dart';"
    if "import '../../data/app_settings.dart';" not in s:
        extra += "\nimport '../../data/app_settings.dart';"
    s = s.replace(anchor, anchor + extra, 1)

addon = r'''
  static const _fileListAddon = Addon(
    manifestUrl: 'filelist://personal',
    id: 'filelist',
    name: 'FileList',
    streams: true,
    streamTypes: ['movie', 'series'],
  );

'''
if "static const _fileListAddon" not in s:
    anchor = "class _SourcesPageState extends State<SourcesPage> {\n"
    if anchor not in s:
        raise SystemExit("Could not locate SourcesPage state")
    s = s.replace(anchor, anchor + addon, 1)

block = r'''
    // FileList: combine IMDb lookup with a few title and episode-name variants.
    // The credentials and direct download links never leave this device/app.
    List<FileListRelease> fileListReleases = const [];
    if (AppSettings.fileListEnabled.value && widget.anime == null && (t.type == 'movie' || t.type == 'series')) {
      final title = (t.title?.trim().isNotEmpty ?? false) ? t.title!.trim() : _m.title.trim();
      final season = t.type == 'series' ? _ep?.season : null;
      final episode = t.type == 'series' ? _ep?.number : null;
      final byImdb = <FileListRelease>[];
      final byTitle = <FileListRelease>[];

      if (t.imdb != null) {
        try {
          byImdb.addAll(await FileList.search(
            title: title,
            imdbId: t.imdb,
            year: t.year,
            season: season,
            episode: episode,
          ));
        } catch (_) {
          // Continue with title search if IMDb lookup is unavailable.
        }
      }

      String asciiTitle(String value) => value
          .replaceAll('ă', 'a').replaceAll('Ă', 'A')
          .replaceAll('â', 'a').replaceAll('Â', 'A')
          .replaceAll('î', 'i').replaceAll('Î', 'I')
          .replaceAll('ș', 's').replaceAll('Ș', 'S')
          .replaceAll('ş', 's').replaceAll('Ş', 'S')
          .replaceAll('ț', 't').replaceAll('Ț', 'T')
          .replaceAll('ţ', 't').replaceAll('Ţ', 'T');

      final variants = <String>{title, asciiTitle(title)};
      if (season != null && episode != null) {
        final s2 = season.toString().padLeft(2, '0');
        final e2 = episode.toString().padLeft(2, '0');
        variants.add('$title S\${s2}E\${e2}');
        variants.add('$title \${season}x\${e2}');
        variants.add('$title \${season} \${e2}');
        final episodeName = _ep?.name?.trim() ?? '';
        if (episodeName.isNotEmpty) {
          variants.add(episodeName);
          variants.add(asciiTitle(episodeName));
          variants.add('$title $episodeName');
        }
      }

      final compactVariants = <String>{
        for (final value in variants)
          value,
        for (final value in variants)
          value.replaceAll('&', 'and'),
        for (final value in variants)
          value.replaceAll('&', ' '),
      }.where((value) => value.trim().isNotEmpty).take(7);

      for (final variant in compactVariants) {
        try {
          byTitle.addAll(await FileList.search(
            title: variant,
            year: t.year,
            season: season,
            episode: episode,
          ));
        } catch (_) {
          // FileList must never block the other source providers.
        }
      }

      final seen = <String>{};
      fileListReleases = [
        for (final release in [...byImdb, ...byTitle])
          if (seen.add(release.downloadUrl)) release,
      ];
    }

    if (fileListReleases.isNotEmpty && !_addons.any((a) => a.manifestUrl == _fileListAddon.manifestUrl)) {
      _addons.add(_fileListAddon);
      _results[_fileListAddon.manifestUrl] = _Result()
        ..loading = false
        ..covered = true
        ..streams = [
          for (final release in fileListReleases)
            AddonStream(
              addon: _fileListAddon,
              url: release.downloadUrl,
              text: [release.title, release.category].where((part) => part.trim().isNotEmpty).join(' · '),
              name: release.title,
              description: [
                if (release.quality.isNotEmpty) release.quality,
                if (release.seeders.isNotEmpty) '↑ \${release.seeders} seeders',
                if (release.size.isNotEmpty) '💾 \${release.size}',
              ].join(' · '),
              filename: release.title,
            ),
        ];
    }
'''
block = block.replace(r"\${", "${")

if "List<FileListRelease> fileListReleases" not in s:
    marker = "    final from = t.inlineFrom;\n    final inline = from == null ? const <AddonStream>[] : [for (final s in t.inline) ?AddonStream.parse(from, s)];\n"
    if marker not in s:
        raise SystemExit("Could not locate source search insertion point")
    s = s.replace(marker, marker + block, 1)

skip = "      if (a.manifestUrl == _fileListAddon.manifestUrl) continue;"
if skip not in s:
    anchor = "    for (final a in [..._addons]) {\n      final r = _results[a.manifestUrl]!;\n"
    if anchor not in s:
        raise SystemExit("Could not locate addon stream request loop")
    s = s.replace(anchor, anchor + skip + " // already populated from the personal FileList API\n", 1)

# The FileList row is injected after the initial const cleanup above. Remove const
# from widgets whose styles read runtime VyseColors values, otherwise Dart cannot
# evaluate them as compile-time constants. This runs after all UI injection.
for widget in ("Icon", "Text", "Divider"):
    s = s.replace(f"const {widget}(", f"{widget}(")
p.write_text(s)
# Final cleanup after injecting the FileList row: its runtime theme colors cannot be const.
for relative in ("lib/screens/profile/profile_page.dart", "lib/screens/profile/filelist_settings.dart", "lib/screens/player/sources_page.dart"):
    target = root / relative
    if target.is_file():
        source = target.read_text()
        for widget in ("Icon", "Text", "Divider"):
            source = source.replace(f"const {widget}(", f"{widget}(")
        target.write_text(source)


# The 1.0.9 theme exposes these palette entries as runtime getters, while the
# maintained sources page uses them in const widget trees. Use the matching
# literal colors so those expressions remain compile-time constants.
p = root / "lib/screens/player/sources_page.dart"
s = p.read_text()
palette = {
    "VyseColors.bg": "Color(0xFF07080F)",
    "VyseColors.surface": "Color(0xFF0E1020)",
    "VyseColors.surfaceHi": "Color(0xFF171A2E)",
    "VyseColors.stroke": "Color(0x14FFFFFF)",
    "VyseColors.text": "Color(0xFFF4F5FB)",
    "VyseColors.textDim": "Color(0xFFA3A8C3)",
    "VyseColors.textFaint": "Color(0xFF61668A)",
    "VyseColors.accent": "Color(0xFFFFA53A)",
    "VyseColors.accentHot": "Color(0xFFFF6A00)",
    "VyseColors.violet": "Color(0xFF7A5CFF)",
    "VyseColors.star": "Color(0xFFFFC23A)",
}
for old, new in sorted(palette.items(), key=lambda item: len(item[0]), reverse=True):
    s = s.replace(old, new)
p.write_text(s)

# The pinned 1.0.9 player API predates the optional "again" argument.
p = root / "lib/screens/player/player_page.dart"
s = p.read_text()
s = s.replace(", again: again ? LastSource.of(media) : null", "")
s = re.sub(r"^\s*again: again \? LastSource\.of\(a\.media\) : null,\s*$", "", s, flags=re.M)
p.write_text(s)

print("FileList integration applied: Your addons card, Configure screen, all sources, and episode-aware search.")
