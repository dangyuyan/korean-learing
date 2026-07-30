import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api/v1');
void main() => runApp(const HanmadiApp());

class ApiClient {
  ApiClient(this.storage); final FlutterSecureStorage storage;
  Future<Map<String, String>> headers() async => {'Content-Type':'application/json', 'X-Device-Id': await deviceId()};
  Future<String> deviceId() async { final existing=await storage.read(key:'device_id'); if(existing!=null)return existing; final created='device_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 32)}'; await storage.write(key:'device_id',value:created); return created; }
  Future<Map<String, dynamic>> analyze(String sentence) async {
    final response = await http.post(Uri.parse('$apiBaseUrl/analysis'), headers: await headers(), body: jsonEncode({'sentence':sentence}));
    final data = jsonDecode(response.body) as Map<String,dynamic>;
    if (response.statusCode >= 400) throw Exception(data['detail'] ?? '分析失败'); return data;
  }
  Future<void> saveWords(String sentence, List<dynamic> words) async {
    final response = await http.post(Uri.parse('$apiBaseUrl/words'), headers: await headers(), body: jsonEncode({'source_sentence':sentence,'words':words}));
    if (response.statusCode >= 400) throw Exception('词书保存失败');
  }
}

class HanmadiApp extends StatelessWidget {
  const HanmadiApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(title:'한마디', theme:ThemeData(colorSchemeSeed:const Color(0xff216b5b), useMaterial3:true), home: AnalysisPage(api:ApiClient(const FlutterSecureStorage())));
}

class AnalysisPage extends StatefulWidget { const AnalysisPage({super.key, required this.api}); final ApiClient api; @override State<AnalysisPage> createState()=>_AnalysisPageState(); }
class _AnalysisPageState extends State<AnalysisPage> {
  final controller=TextEditingController(text:'오늘은 날씨가 정말 좋아요.'); Map<String,dynamic>? result; String? error; bool loading=false;
  Future<void> analyze() async { setState(()=>loading=true); try { result=await widget.api.analyze(controller.text.trim()); error=null; } catch(e) { error=e.toString().replaceFirst('Exception: ',''); } finally { if(mounted)setState(()=>loading=false); } }
  @override Widget build(BuildContext context) => Scaffold(appBar:AppBar(title:const Text('한마디 · 句子解析')), body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
    const Text('读懂每一句韩语',style:TextStyle(fontSize:28,fontWeight:FontWeight.bold)),const SizedBox(height:12),TextField(controller:controller,minLines:2,maxLines:4,decoration:const InputDecoration(border:OutlineInputBorder(),hintText:'输入韩语句子')),
    const SizedBox(height:12),FilledButton(onPressed:loading?null:analyze,child:Text(loading?'正在分析…':'开始解析')),
    if(error!=null) Padding(padding:const EdgeInsets.only(top:16),child:Text(error!,style:const TextStyle(color:Colors.red))), if(result!=null) AnalysisResult(result:result!,onSave:()=>widget.api.saveWords(result!['sentence'] as String,result!['words'] as List)),
  ])));
}
class AnalysisResult extends StatelessWidget { const AnalysisResult({super.key,required this.result,required this.onSave}); final Map<String,dynamic> result; final Future<void> Function() onSave;
  @override Widget build(BuildContext context) => Card(margin:const EdgeInsets.only(top:20),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(result['translation'] as String,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:12),Text(result['tip'] as String),const Divider(height:30),const Text('语法解析',style:TextStyle(fontWeight:FontWeight.bold)),...((result['grammar'] as List).map((g)=>ListTile(contentPadding:EdgeInsets.zero,title:Text('${g['form']} · ${g['label']}'),subtitle:Text(g['description']))),FilledButton.tonal(onPressed:() async { await onSave(); if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('已加入词书'))); },child:const Text('加入词书'))
  ])));
}
