import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../data/pocket_bridge_client.dart';

class DataSourceScreen extends StatefulWidget {
  const DataSourceScreen({super.key});
  @override State<DataSourceScreen> createState()=>_DataSourceScreenState();
}
class _DataSourceScreenState extends State<DataSourceScreen> {
  static const _storage=FlutterSecureStorage();
  final _url=TextEditingController();
  final _token=TextEditingController();
  final _client=PocketBridgeClient();
  bool _busy=false;
  String _status='Bridge not connected';
  List<BridgeInstrument> _instruments=[];
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    final url=await _storage.read(key:'po_bridge_url');
    final token=await _storage.read(key:'po_bridge_token');
    if(!mounted)return;
    if(url!=null)_url.text=url;
    if(token!=null)_token.text=token;
  }
  Future<void> _test() async {
    if(_url.text.trim().isEmpty||_token.text.trim().isEmpty){setState(()=>_status='Enter the bridge address and access token.');return;}
    setState(()=>_busy=true);
    try{
      final data=await _client.fetchMarket(_url.text,_token.text);
      await _storage.write(key:'po_bridge_url',value:_url.text.trim());
      await _storage.write(key:'po_bridge_token',value:_token.text.trim());
      if(!mounted)return;
      setState(()=>{_busy=false,_instruments=data,_status:data.isEmpty?'Connected, but no available OTC pairs were returned.':'Connected to Pocket Option OTC market feed.'});
    }catch(e){if(!mounted)return;setState(()=>{_busy=false,_status='Connection failed: $e'});}
  }
  Future<void> _clear() async {
    await _storage.delete(key:'po_bridge_url');
    await _storage.delete(key:'po_bridge_token');
    _url.clear();_token.clear();
    if(mounted)setState(()=>{_instruments=[],_status='Bridge settings removed from this device.'});
  }
  @override void dispose(){_url.dispose();_token.dispose();_client.close();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('POCKET OPTION DATA BRIDGE')),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      const Text('READ-ONLY OTC CONNECTION',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.bold,letterSpacing:1.3)),
      const SizedBox(height:10),
      const Text('The SSID stays on your trusted computer/server as an environment secret. Never paste it into this app, chat, or GitHub. This screen connects to your private read-only bridge using a separate access token.',style:TextStyle(color:Color(0xFFB9B1C8),height:1.55)),
      const SizedBox(height:18),
      TextField(controller:_url,keyboardType:TextInputType.url,autocorrect:false,decoration:const InputDecoration(labelText:'Bridge URL',hintText:'https://your-private-bridge.example',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextField(controller:_token,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Bridge access token',border:OutlineInputBorder())),
      const SizedBox(height:12),
      FilledButton(onPressed:_busy?null:_test,child:_busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Text('SAVE & TEST LIVE OTC FEED')),
      TextButton(onPressed:_busy?null:_clear,child:const Text('Remove saved bridge settings')),
      const SizedBox(height:14),
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFF171126),borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('CONNECTION STATUS',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.bold)),
        const SizedBox(height:8),Text(_status,style:const TextStyle(height:1.4)),
        for(final item in _instruments)...[
          const Divider(height:18),
          Text(item.name??item.symbol,style:const TextStyle(fontWeight:FontWeight.bold)),
          Text('Payout: ${item.payout==null?'Unavailable':'${item.payout!.toStringAsFixed(0)}%'}  •  Tick: ${item.price?.toString()??'Waiting'}',style:const TextStyle(color:Color(0xFFB9B1C8))),
        ]
      ])),
      const SizedBox(height:18),
      const Text('SETUP REQUIREMENT',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      const Text('The Python bridge in the BILLIONAIRE GitHub repository must be running on a trusted computer/server with PO_SSID and BRIDGE_TOKEN set as private environment variables. It supports up to five OTC symbols. A free always-on server is not guaranteed; the host must remain online.',style:TextStyle(color:Color(0xFFB9B1C8),height:1.55)),
      const SizedBox(height:10),
      const Text('Unofficial Pocket Option protocol. Connection or payout data may stop working if the platform changes its service. Live strategy alerts remain disabled until candle history, intrabar calculations and feed matching are verified.',style:TextStyle(color:Colors.orangeAccent,height:1.5)),
    ])
  );
}
