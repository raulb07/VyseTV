from pathlib import Path
root=Path(".")

(root/"lib/data/sources/filelist.dart").write_text(r'''import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class FileListRelease {
  const FileListRelease({required this.title, required this.downloadUrl, this.imdbId, required this.category, required this.size, required this.seeders, required this.published});
  final String title, downloadUrl, category, size, seeders, published;
  final String? imdbId;
}

class FileList {
  FileList._();
  static const _store = FlutterSecureStorage();
  static const _userKey = 'filelist.api.username', _passKey = 'filelist.api.passkey';
  static Future<void> saveCredentials({required String username, required String passkey}) async {
    final u=username.trim(), p=passkey.trim();
    if (u.isEmpty || p.isEmpty) throw const FormatException('Completează username-ul și passkey-ul API FileList.');
    await _store.write(key:_userKey,value:u); await _store.write(key:_passKey,value:p);
  }
  static Future<String?> username()=>_store.read(key:_userKey);
  static Future<String?> passkey()=>_store.read(key:_passKey);
  static Future<void> clear() async { await _store.delete(key:_userKey); await _store.delete(key:_passKey); }
  static Future<Map<String,String>> _headers() async {
    final u=await username(), p=await passkey();
    if(u==null||u.isEmpty||p==null||p.isEmpty) throw const FormatException('Configurează datele API în Profil → Addons → FileList.');
    return {'Authorization':'Basic @@{base64Encode(utf8.encode("$u:$p"))}','Accept':'application/json','User-Agent':'VyseTV/1.0.9'};
  }
  static Future<List<FileListRelease>> _request(Map<String,String> params) async {
    final r=await http.get(Uri.https('filelist.io','/api.php',params),headers:await _headers()).timeout(const Duration(seconds:20));
    if(r.statusCode==401||r.statusCode==403) throw Exception('Autentificare FileList nereușită. Verifică username-ul și passkey-ul API.');
    if(r.statusCode==429) throw Exception('Limita de cereri FileList a fost atinsă. Încearcă mai târziu.');
    if(r.statusCode<200||r.statusCode>=300) throw Exception('FileList HTTP @@{r.statusCode}.');
    final data=jsonDecode(utf8.decode(r.bodyBytes));
    if(data is! List) throw const FormatException('Răspuns API FileList neașteptat.');
    return [for(final x in data) if(x is Map<String,dynamic> && (x['name']?.toString().isNotEmpty??false) && (x['download_link']?.toString().isNotEmpty??false))
      FileListRelease(title:x['name'].toString(),downloadUrl:x['download_link'].toString(),imdbId:_imdb(x['imdb']?.toString()),
        category:x['small_description']?.toString()??x['category']?.toString()??'',size:_size(x['size']),
        seeders:(x['seeders']??x['seeders_count']??x['seed']??'').toString(),published:x['added']?.toString()??'')];
  }
  static Future<List<FileListRelease>> search({required String title,String? imdbId,int? year,String? category}) async {
    final id=_imdb(imdbId), q=id??title.trim(); if(q.isEmpty)return const [];
    return _request({'action':'search-torrents','type':id==null?'name':'imdb','query':q,
      if(category!=null&&category.isNotEmpty)'category':category,if(id!=null&&title.trim().isNotEmpty)'name':title.trim()});
  }
  static Future<List<FileListRelease>> latest({int limit=100,String? category})=>_request({'action':'latest-torrents','limit':'@@{limit.clamp(1,100)}',if(category!=null&&category.isNotEmpty)'category':category});
  static String? _imdb(String? s)=>s==null?null:RegExp(r'tt\d+',caseSensitive:false).firstMatch(s)?.group(0)?.toLowerCase();
  static String _size(dynamic v){final n=num.tryParse(v?.toString()??'');if(n==null||n<=0)return v?.toString()??'';const u=['B','KB','MB','GB','TB'];var a=n.toDouble(),i=0;while(a>=1024&&i<u.length-1){a/=1024;i++;}return '@@{a.toStringAsFixed(a>=10||i==0?0:1)} @@{u[i]}';}
}
'''.replace("@@", "$"))

(root/"lib/screens/profile/filelist_settings.dart").write_text(r'''import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../data/app_settings.dart';
import '../../data/sources/filelist.dart';

class FileListSettingsSection extends StatefulWidget {
  const FileListSettingsSection({super.key});
  @override State<FileListSettingsSection> createState()=>_FileListSettingsSectionState();
}
class _FileListSettingsSectionState extends State<FileListSettingsSection>{
  final _user=TextEditingController(),_key=TextEditingController();
  bool _loading=true,_busy=false,_show=false,_error=false;
  String? _message;
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    try{final v=await Future.wait([FileList.username(),FileList.passkey()]);_user.text=v[0]??'';_key.text=v[1]??'';}
    catch(_){_message='Nu am putut citi datele securizate.';_error=true;}
    if(mounted)setState(()=>_loading=false);
  }
  Future<void> _save({bool test=false}) async {
    if(_busy)return;setState(() { _busy=true; _message=null; _error=false; });
    try{await FileList.saveCredentials(username:_user.text,passkey:_key.text);
      _message=test?'Conexiune reușită: @@{(await FileList.latest(limit:3)).length} rezultate recente.':'Datele API au fost salvate securizat pe dispozitiv.';}
    catch(e){_message=e.toString().replaceFirst('Exception: ','').replaceFirst('FormatException: ','');_error=true;}
    if(mounted)setState(()=>_busy=false);
  }
  Future<void> _clear() async {await FileList.clear();_user.clear();_key.clear();if(mounted)setState(()=>_message='Datele FileList au fost șterse.');}
  @override void dispose(){_user.dispose();_key.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:16),child:Container(
    width:double.infinity,padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:VyseColors.surface,borderRadius:BorderRadius.circular(14),border:Border.all(color:VyseColors.stroke)),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const Expanded(child:Text('FileList',style:TextStyle(fontSize:15,fontWeight:FontWeight.w700))),
        ListenableBuilder(listenable:AppSettings.fileListEnabled,builder:(_,__)=>Switch(value:AppSettings.fileListEnabled.value,onChanged:AppSettings.fileListEnabled.set))]),
      const Text('Catalog personal de torrenturi. Căutarea se face automat pentru filme și episoade; datele API rămân pe dispozitiv.',style:TextStyle(fontSize:12.5,color:VyseColors.textDim,height:1.4)),
      const SizedBox(height:12),
      if(_loading) const Center(child:CircularProgressIndicator()) else ...[
        TextField(controller:_user,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Username FileList',isDense:true,border:OutlineInputBorder())),
        const SizedBox(height:10),
        TextField(controller:_key,obscureText:!_show,autocorrect:false,enableSuggestions:false,decoration:InputDecoration(labelText:'Passkey API (nu parola contului)',isDense:true,border:const OutlineInputBorder(),suffixIcon:IconButton(onPressed:()=>setState(()=>_show=!_show),icon:Icon(_show?Icons.visibility_off:Icons.visibility)))),
        const SizedBox(height:10),
        Wrap(spacing:8,children:[
          FilledButton(onPressed:_busy?null:()=>_save(),child:Text(_busy?'Se procesează…':'Salvează')),
          OutlinedButton(onPressed:_busy?null:()=>_save(test:true),child:const Text('Testează API')),
          TextButton(onPressed:_busy?null:_clear,child:const Text('Șterge')),
        ]),
      ],
      if(_message!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(_message!,style:TextStyle(fontSize:12.5,color:_error?Colors.redAccent:VyseColors.accent))),
    ])));
}
'''.replace("@@", "$"))

p=root/"lib/data/app_settings.dart"; s=p.read_text()
needle="  static final addons = Setting<String>('addons.list', '[]');"
assert needle in s
s=s.replace(needle,needle+"\n  static final fileListEnabled = Setting<bool>('addons.filelist.enabled', true);",1)
s=s.replace("        addons, streamingMode,","        addons, fileListEnabled, streamingMode,",1);p.write_text(s)

p=root/"lib/screens/player/sources_page.dart";s=p.read_text()
needle="import '../../data/sources/addons.dart';";assert needle in s
s=s.replace(needle,needle+"\nimport '../../data/sources/filelist.dart';\nimport '../../data/app_settings.dart';",1)
needle="class _SourcesPageState extends State<SourcesPage> {\n";assert needle in s
s=s.replace(needle,needle+"  static const _fileListAddon = Addon(manifestUrl:'filelist://personal',id:'filelist',name:'FileList',streams:true,streamTypes:['movie','series']);\n",1)
marker="    final from = t.inlineFrom;\n    final inline = from == null ? const <AddonStream>[] : [for (final s in t.inline) ?AddonStream.parse(from, s)];\n";assert marker in s
block=r'''
    List<FileListRelease> releases=const [];
    if(AppSettings.fileListEnabled.value&&widget.anime==null&&(t.type=='movie'||t.type=='series')){
      final title=(t.title?.trim().isNotEmpty??false)?t.title!.trim():_m.title.trim();
      final found=<FileListRelease>[];
      if(t.imdb!=null){try{found.addAll(await FileList.search(title:title,imdbId:t.imdb,year:t.year));}catch(_){}}
      String ascii(String v)=>v.replaceAll('ă','a').replaceAll('Ă','A').replaceAll('â','a').replaceAll('Â','A').replaceAll('î','i').replaceAll('Î','I').replaceAll('ș','s').replaceAll('Ș','S').replaceAll('ş','s').replaceAll('Ş','S').replaceAll('ț','t').replaceAll('Ț','T').replaceAll('ţ','t').replaceAll('Ţ','T');
      final variants=<String>{title,ascii(title)};
      if(t.type=='series'&&_ep!=null){
        final season=_ep!.season,episode=_ep!.number,epName=_ep!.name?.trim()??'';
        if(epName.isNotEmpty){variants.add(epName);variants.add(ascii(epName));variants.add('$title $epName');}
        variants.add('$title S@@{season.toString().padLeft(2,'0')}E@@{episode.toString().padLeft(2,'0')}');
        variants.add('$title @@{season}x@@{episode.toString().padLeft(2,'0')}');
      }
      String norm(String v)=>v.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'),' ').replaceAll(RegExp(r'\s+'),' ').trim();
      final queries=<String>{for(final v in variants) v,v.replaceAll('&','and'),v.replaceAll('&',' '),norm(v),norm(v).replaceAll(' ','')}.where((v)=>v.isNotEmpty);
      for(final q in queries){try{found.addAll(await FileList.search(title:q,year:t.year));}catch(_){}}
      final seen=<String>{};releases=[for(final r in found)if(seen.add(r.downloadUrl))r];
    }
    if(releases.isNotEmpty&&!_addons.any((a)=>a.manifestUrl==_fileListAddon.manifestUrl)){
      _addons.add(_fileListAddon);
      _results[_fileListAddon.manifestUrl]=_Result()..loading=false..covered=true..streams=[
        for(final r in releases) AddonStream(addon:_fileListAddon,url:r.downloadUrl,
          text:[r.title,r.category].where((x)=>x.trim().isNotEmpty).join(' · '),name:r.title,
          description:[if(r.seeders.isNotEmpty)'👤 @@{r.seeders}',if(r.size.isNotEmpty)'💾 @@{r.size}'].join(' · '),filename:r.title),
      ];
    }
'''
s=s.replace(marker,marker+block.replace("@@","$"),1)
needle="    for (final a in [..._addons]) {\n      final r = _results[a.manifestUrl]!;\n";assert needle in s
s=s.replace(needle,needle+"      if (a.manifestUrl == _fileListAddon.manifestUrl) continue;\n",1);p.write_text(s)

p=root/"lib/screens/profile/profile_page.dart";s=p.read_text()
needle="import 'account_sheet.dart';";assert needle in s
s=s.replace(needle,needle+"\nimport 'filelist_settings.dart';",1)
needle="      const _TmdbKeySection(),\n";assert needle in s
s=s.replace(needle,needle+"      const FileListSettingsSection(),\n",1);p.write_text(s)
print("FileList integration applied to 1.0.9")
