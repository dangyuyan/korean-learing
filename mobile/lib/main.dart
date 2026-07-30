import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api/v1');
void main() => runApp(const HanmadiApp());

class ApiClient {
  ApiClient(this.storage); final FlutterSecureStorage storage;
  Future<Map<String, String>> deviceHeaders() async => {'X-Device-Id': await deviceId()};
  Future<Map<String, String>> headers() async => {'Content-Type':'application/json', ...await deviceHeaders()};
  Future<String> deviceId() async { final existing=await storage.read(key:'device_id'); if(existing!=null)return existing; final created='device_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 32)}'; await storage.write(key:'device_id',value:created); return created; }
  Future<Map<String, dynamic>> analyze(String sentence) async {
    final response = await http.post(Uri.parse('$apiBaseUrl/analysis'), headers: await headers(), body: jsonEncode({'sentence':sentence}));
    final data = jsonDecode(response.body) as Map<String,dynamic>;
    if (response.statusCode >= 400) throw Exception(data['detail'] ?? '分析失败'); return data;
  }
  Future<List<dynamic>> books() async {
    final response=await http.get(Uri.parse('$apiBaseUrl/word-books'),headers:await headers());
    if(response.statusCode>=400)throw Exception('读取词书失败'); return jsonDecode(response.body) as List<dynamic>;
  }
  Future<void> importBook(String title, List<Map<String,String>> words) async {
    final response=await http.post(Uri.parse('$apiBaseUrl/word-books/import'),headers:await headers(),body:jsonEncode({'title':title,'words':words}));
    if(response.statusCode>=400)throw Exception('导入词书失败');
  }
  Future<Map<String,dynamic>> previewPdf(Uint8List bytes, String filename) async {
    final request=http.MultipartRequest('POST',Uri.parse('$apiBaseUrl/word-books/preview-pdf'));
    request.headers.addAll(await deviceHeaders()); request.fields['title']=filename.replaceFirst(RegExp(r'\.pdf$',caseSensitive:false),''); request.files.add(http.MultipartFile.fromBytes('file',bytes,filename:filename));
    final response=await request.send(); final body=await response.stream.bytesToString();
    if(response.statusCode>=400){final error=jsonDecode(body) as Map<String,dynamic>;throw Exception(error['detail']??'PDF 解析失败');} return jsonDecode(body) as Map<String,dynamic>;
  }
  Future<List<dynamic>> studyWords(int bookId) async {
    final response=await http.get(Uri.parse('$apiBaseUrl/word-books/$bookId/study'),headers:await headers());
    if(response.statusCode>=400)throw Exception('获取复习词条失败'); return jsonDecode(response.body) as List<dynamic>;
  }
  Future<void> reviewWord(int bookId,int wordId,bool remembered) async {
    final response=await http.post(Uri.parse('$apiBaseUrl/word-books/$bookId/words/$wordId/review'),headers:await headers(),body:jsonEncode({'remembered':remembered}));
    if(response.statusCode>=400)throw Exception('提交复习结果失败');
  }
}

class HanmadiApp extends StatelessWidget {
  const HanmadiApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(title:'한마디', theme:ThemeData(colorSchemeSeed:const Color(0xff216b5b), useMaterial3:true), home: AppShell(api:ApiClient(const FlutterSecureStorage())));
}

class AppShell extends StatefulWidget { const AppShell({super.key,required this.api}); final ApiClient api; @override State<AppShell> createState()=>_AppShellState(); }
class _AppShellState extends State<AppShell> { int index=0; @override Widget build(BuildContext context) { final pages=[AnalysisPage(api:widget.api),WordBookPage(api:widget.api)]; return Scaffold(body:pages[index],bottomNavigationBar:NavigationBar(selectedIndex:index,onDestinationSelected:(value)=>setState(()=>index=value),destinations:const[NavigationDestination(icon:Icon(Icons.auto_awesome),label:'句子解析'),NavigationDestination(icon:Icon(Icons.menu_book),label:'导入词书')])); } }

class AnalysisPage extends StatefulWidget { const AnalysisPage({super.key, required this.api}); final ApiClient api; @override State<AnalysisPage> createState()=>_AnalysisPageState(); }
class _AnalysisPageState extends State<AnalysisPage> {
  final controller=TextEditingController(text:'오늘은 날씨가 정말 좋아요.'); Map<String,dynamic>? result; String? error; bool loading=false;
  Future<void> analyze() async { setState(()=>loading=true); try { result=await widget.api.analyze(controller.text.trim()); error=null; } catch(e) { error=e.toString().replaceFirst('Exception: ',''); } finally { if(mounted)setState(()=>loading=false); } }
  @override Widget build(BuildContext context) => Scaffold(appBar:AppBar(title:const Text('한마디 · 句子解析')), body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
    const Text('读懂每一句韩语',style:TextStyle(fontSize:28,fontWeight:FontWeight.bold)),const SizedBox(height:12),TextField(controller:controller,minLines:2,maxLines:4,decoration:const InputDecoration(border:OutlineInputBorder(),hintText:'输入韩语句子')),
    const SizedBox(height:12),FilledButton(onPressed:loading?null:analyze,child:Text(loading?'正在分析…':'开始解析')),
    if(error!=null) Padding(padding:const EdgeInsets.only(top:16),child:Text(error!,style:const TextStyle(color:Colors.red))), if(result!=null) AnalysisResult(result:result!),
  ])));
}
class AnalysisResult extends StatelessWidget { const AnalysisResult({super.key,required this.result}); final Map<String,dynamic> result;
  @override Widget build(BuildContext context) => Card(margin:const EdgeInsets.only(top:20),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(result['translation'] as String,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:12),Text(result['tip'] as String),const Divider(height:30),const Text('语法解析',style:TextStyle(fontWeight:FontWeight.bold)),...((result['grammar'] as List).map((g)=>ListTile(contentPadding:EdgeInsets.zero,title:Text('${g['form']} · ${g['label']}'),subtitle:Text(g['description']))),const Padding(padding:EdgeInsets.only(top:8),child:Text('词书内容由“导入词书”页面维护。',style:TextStyle(color:Colors.black54)))
  ])));
}

class WordBookPage extends StatefulWidget { const WordBookPage({super.key,required this.api}); final ApiClient api; @override State<WordBookPage> createState()=>_WordBookPageState(); }
class _WordBookPageState extends State<WordBookPage> { final title=TextEditingController(); final csv=TextEditingController(); List<dynamic> books=[]; bool loading=false;
  @override void initState(){super.initState();load();} Future<void> load() async { try{books=await widget.api.books();if(mounted)setState((){});}catch(_){ } }
  List<Map<String,String>> parseCsv(){return csv.text.split('\n').where((line)=>line.trim().isNotEmpty).skip(csv.text.trimLeft().toLowerCase().startsWith('word,')?1:0).map((line){final c=line.split(',');return {'word':c[0].trim(),'meaning':c.length>1?c[1].trim():'','part_of_speech':c.length>2?c[2].trim():'','example':c.length>3?c.sublist(3).join(',').trim():''};}).where((word)=>word['word']!.isNotEmpty&&word['meaning']!.isNotEmpty).toList();}
  Future<void> import() async { final words=parseCsv();if(title.text.trim().isEmpty||words.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('请填写词书名称和至少一个有效词条')));return;}setState(()=>loading=true);try{await widget.api.importBook(title.text.trim(),words);title.clear();csv.clear();await load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('已导入 ${words.length} 个单词')));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('导入失败，请检查后端服务')));}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> importPdf() async {
    final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['pdf'],withData:true); final file=picked?.files.single;
    if(file?.bytes==null)return; setState(()=>loading=true);
    try {
      final preview=await widget.api.previewPdf(file!.bytes!,file.name); final items=(preview['words'] as List).cast<Map<String,dynamic>>(); if(!mounted)return;
      await showDialog<void>(context:context,builder:(dialogContext) {
        final rows=items.take(60).map((word)=>ListTile(dense:true,title:Text(word['word'] as String),subtitle:Text('${word['meaning']} · ${word['part_of_speech']}'))).toList();
        if(items.length>60)rows.add(const ListTile(title:Text('其余词条将在导入后显示')));
        return AlertDialog(title:Text('${preview['title']} · ${items.length} 个词'),content:SizedBox(width:360,height:360,child:ListView(children:rows)),actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('取消')),FilledButton(onPressed:()async{final words=items.map<Map<String,String>>((item)=>{for(final entry in item.entries)entry.key.toString():entry.value.toString()}).toList();await widget.api.importBook(preview['title'] as String,words);if(dialogContext.mounted)Navigator.pop(dialogContext);},child:const Text('确认导入'))]);
      });
      await load();
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}finally{if(mounted)setState(()=>loading=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('我的词书')),body:ListView(padding:const EdgeInsets.all(20),children:[const Text('导入背词教材',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),const SizedBox(height:8),const Text('支持粘贴 CSV 或上传 PDF；PDF 会先识别并预览词条。'),const SizedBox(height:12),OutlinedButton.icon(onPressed:loading?null:importPdf,icon:const Icon(Icons.picture_as_pdf),label:const Text('上传 PDF 词书')),const SizedBox(height:16),const Text('CSV：单词,释义,词性,例句'),const SizedBox(height:10),TextField(controller:title,decoration:const InputDecoration(labelText:'词书名称',border:OutlineInputBorder())),const SizedBox(height:12),TextField(controller:csv,minLines:7,maxLines:12,decoration:const InputDecoration(hintText:'word,meaning,part_of_speech\n안녕하세요,你好,感叹词',border:OutlineInputBorder())),const SizedBox(height:12),FilledButton(onPressed:loading?null:import,child:Text(loading?'处理中…':'导入词书')),const Divider(height:40),const Text('已导入词书',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),...books.map((book)=>Card(child:ListTile(leading:const Icon(Icons.menu_book),title:Text(book['title']),subtitle:Text('${book['word_count']} 个词 · ${book['description']??''}'),trailing:FilledButton.tonal(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>StudyPage(api:widget.api,bookId:book['id'] as int,title:book['title'] as String))),child:const Text('开始背词')))))]));
}

class StudyPage extends StatefulWidget { const StudyPage({super.key,required this.api,required this.bookId,required this.title}); final ApiClient api; final int bookId; final String title; @override State<StudyPage> createState()=>_StudyPageState(); }
class _StudyPageState extends State<StudyPage> {
  List<dynamic> cards=[]; int index=0; bool revealed=false; bool loading=true; bool submitting=false; String? error;
  @override void initState(){super.initState();load();}
  Future<void> load() async { try{cards=await widget.api.studyWords(widget.bookId);error=null;}catch(e){error='无法获取待复习单词';}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> grade(bool remembered) async { if(submitting||index>=cards.length)return;setState(()=>submitting=true);try{await widget.api.reviewWord(widget.bookId,cards[index]['id'] as int,remembered);setState((){index++;revealed=false;});}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('保存复习结果失败，请重试')));}finally{if(mounted)setState(()=>submitting=false);}}
  @override Widget build(BuildContext context){
    if(loading)return Scaffold(appBar:AppBar(title:Text(widget.title)),body:const Center(child:CircularProgressIndicator()));
    if(error!=null)return Scaffold(appBar:AppBar(title:Text(widget.title)),body:Center(child:Text(error!)));
    if(cards.isEmpty)return Scaffold(appBar:AppBar(title:Text(widget.title)),body:const _StudyComplete(message:'这本词书暂时没有待复习的单词。'));
    if(index>=cards.length)return Scaffold(appBar:AppBar(title:Text(widget.title)),body:const _StudyComplete(message:'本轮复习完成，做得很好！'));
    final card=cards[index] as Map<String,dynamic>; final total=cards.length;
    return Scaffold(appBar:AppBar(title:Text(widget.title)),body:SafeArea(child:Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      LinearProgressIndicator(value:(index+1)/total,borderRadius:BorderRadius.circular(8)),const SizedBox(height:10),Text('${index+1} / $total',style:const TextStyle(color:Colors.black54)),const Spacer(),
      GestureDetector(onTap:()=>setState(()=>revealed=!revealed),child:AnimatedSwitcher(duration:const Duration(milliseconds:260),transitionBuilder:(child,animation)=>RotationYTransition(turns:animation,child:child),child:Card(key:ValueKey(revealed),elevation:2,clipBehavior:Clip.antiAlias,child:Container(width:double.infinity,height:360,padding:const EdgeInsets.all(28),decoration:BoxDecoration(color:revealed?const Color(0xffedf7f2):Colors.white),child:revealed?_CardBack(card:card):_CardFront(word:card['word'] as String)))),const SizedBox(height:12),Text(revealed?'你记住这个词了吗？':'点击卡片查看答案',style:const TextStyle(color:Colors.black54)),const Spacer(),
      if(revealed)Row(children:[Expanded(child:OutlinedButton.icon(onPressed:submitting?null:()=>grade(false),icon:const Icon(Icons.refresh),label:const Text('不记得'))),const SizedBox(width:12),Expanded(child:FilledButton.icon(onPressed:submitting?null:()=>grade(true),icon:const Icon(Icons.check),label:const Text('记得')))]) else SizedBox(width:double.infinity,child:FilledButton.tonal(onPressed:()=>setState(()=>revealed=true),child:const Text('显示释义'))),
    ])));
  }
}
class _CardFront extends StatelessWidget { const _CardFront({required this.word}); final String word; @override Widget build(BuildContext context)=>Column(mainAxisAlignment:MainAxisAlignment.center,children:[const Text('韩语单词',style:TextStyle(color:Colors.black54)),const SizedBox(height:18),Text(word,textAlign:TextAlign.center,style:const TextStyle(fontSize:38,fontWeight:FontWeight.bold))]); }
class _CardBack extends StatelessWidget { const _CardBack({required this.card}); final Map<String,dynamic> card; @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[Text(card['word'] as String,style:const TextStyle(fontSize:30,fontWeight:FontWeight.bold)),const SizedBox(height:18),Text(card['meaning'] as String,style:const TextStyle(fontSize:24)),if((card['part_of_speech'] as String).isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text(card['part_of_speech'] as String,style:const TextStyle(color:Colors.black54))),if((card['example'] as String).isNotEmpty)...[const Divider(height:32),Text(card['example'] as String,style:const TextStyle(fontSize:16))]]); }
class _StudyComplete extends StatelessWidget { const _StudyComplete({required this.message}); final String message; @override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.celebration,size:56,color:Color(0xff216b5b)),const SizedBox(height:14),Text(message,textAlign:TextAlign.center,style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold))]))); }
class RotationYTransition extends AnimatedWidget { const RotationYTransition({super.key,required Animation<double> turns,required this.child}):super(listenable:turns); final Widget child; @override Widget build(BuildContext context){final value=(listenable as Animation<double>).value;final angle=(value-1)*3.14159;return Transform(alignment:Alignment.center,transform:Matrix4.rotationY(angle)..setEntry(3,2,0.001),child:child);} }
