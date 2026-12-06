from pathlib import Path
p=Path("lib/screens/player/sources_page.dart")
s=p.read_text()
old="final queries=<String>{for(final v in variants) v,v.replaceAll('&','and'),v.replaceAll('&',' '),norm(v),norm(v).replaceAll(' ','')}.where((v)=>v.isNotEmpty);"
new="final queries=<String>{for(final v in variants) ...{v,v.replaceAll('&','and'),v.replaceAll('&',' '),norm(v),norm(v).replaceAll(' ','')}}.where((v)=>v.isNotEmpty);"
if old not in s: raise SystemExit("search expression to fix not found")
s=s.replace(old,new,1)
p.write_text(s)
p=Path("lib/screens/profile/filelist_settings.dart")
s=p.read_text()
old="const Text('Catalog personal de torrenturi. Căutarea se face automat pentru filme și episoade; datele API rămân pe dispozitiv.',style:TextStyle(fontSize:12.5,color:VyseColors.textDim,height:1.4)),"
new="Text('Catalog personal de torrenturi. Căutarea se face automat pentru filme și episoade; datele API rămân pe dispozitiv.',style:TextStyle(fontSize:12.5,color:VyseColors.textDim,height:1.4)),"
if old not in s: raise SystemExit("const Text expression to fix not found")
s=s.replace(old,new,1)
p.write_text(s)
print("FileList Dart compile fixes applied.")
