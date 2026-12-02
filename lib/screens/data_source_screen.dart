import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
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
  final _notifications=FlutterLocalNotificationsPlugin();
  Timer? _poller;
  bool _busy=false;
  String _status='Bridge not connected';
  DateTime? _lastUpdated;
  List<BridgeInstrument> _instruments=[];
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    final url=await _storage.read(key:'po_bridge_url');
    final token=await _storage.read(key:'po_bridge_token');
    if(!mounted)return;
    if(url!=null)_url.text=url;
    if(token!=null)_token.text=token;
  }
  Future<void> _setupNotifications() async {
    const settings=InitializationSettings(
      android:AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS:DarwinInitializationSettings(requestAlertPermission:false,requestBadgePermission:false,requestSoundPermission:false),
    );
    await _notifications.initialize(settings);
    await _notifications.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
      ?.requestPermissions(alert:true,badge:false,sound:true);
    await _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();
  }
  Future<bool> _showPairNotification(BridgeInstrument item) async {
    final pair=item.notificationPair;
    if(pair==null||pair.isEmpty||!item.signal)return false;
    const details=NotificationDetails(
      android:AndroidNotificationDetails('billionaire_pair_alerts','BILLIONAIRE Pair Alerts',
        channelDescription:'Notifications display only the currency pair name.',
        importance:Importance.max,priority:Priority.high),
      iOS:DarwinNotificationDetails(presentAlert:true,presentBadge:false,presentSound:true),
    );
    final id=DateTime.now().millisecondsSinceEpoch.remainder(2147483647);
    await _notifications.show(id,pair,'',details);
    return true;
  }
  Future<void> _test() async {
    if(_url.text.trim().isEmpty||_token.text.trim().isEmpty){setState(()=>_status='Enter the bridge address and access token.');return;}
    _poller?.cancel();
    try { await _setupNotifications(); } catch (_) {}
    await _refresh();
    if(_instruments.isNotEmpty){
      _poller=Timer.periodic(const Duration(seconds:2),(_)=>_refresh());
    }
  }
  Future<void> _refresh() async {
    if(_busy)return;
    if(mounted)setState(()=>_busy=true);
    try{
      final data=await _client.fetchMarket(_url.text,_token.text);
      for(final item in data){
        if(item.signal){
          try{
            final shown=await _showPairNotification(item);
            if(shown && item.notificationEventId!=null){
              await _client.acknowledgeNotification(_url.text,_token.text,item.notificationEventId!);
            }
          }catch(_){}
        }
      }
      await _storage.write(key:'po_bridge_url',value:_url.text.trim());
      await _storage.write(key:'po_bridge_token',value:_token.text.trim());
      if(!mounted)return;
      setState(() {
        _busy=false;
        _instruments=data;
        _lastUpdated=DateTime.now();
        _status=data.isEmpty?'Connected, but no OTC pairs are available.':'LIVE CONNECTION · polling every 2 seconds';
      });
    }catch(e){
      if(!mounted)return;
      setState(() {
        _busy=false;
        _status='Connection failed: $e';
      });
      _poller?.cancel();
    }
  }
  Future<void> _clear() async {
    _poller?.cancel();
    await _storage.delete(key:'po_bridge_url');
    await _storage.delete(key:'po_bridge_token');
    _url.clear();_token.clear();
    if(mounted)setState(() {
      _instruments=[];
      _lastUpdated=null;
      _status='Bridge settings removed from this device.';
    });
  }
  @override void dispose(){_poller?.cancel();_url.dispose();_token.dispose();_client.close();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('POCKET OPTION DATA BRIDGE')),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      const Text('READ-ONLY OTC CONNECTION',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.bold,letterSpacing:1.3)),
      const SizedBox(height:10),
      const Text('The SSID stays on your trusted computer/server as an environment secret. Never paste it into this app, chat, or GitHub. This screen connects to your private bridge using a separate access token.',style:TextStyle(color:Color(0xFFB9B1C8),height:1.55)),
      const SizedBox(height:18),
      TextField(controller:_url,keyboardType:TextInputType.url,autocorrect:false,decoration:const InputDecoration(labelText:'Bridge URL',hintText:'https://your-private-bridge.example',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextField(controller:_token,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Bridge access token',border:OutlineInputBorder())),
      const SizedBox(height:12),
      FilledButton(onPressed:_busy?null:_test,child:_busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Text('CONNECT & MONITOR LIVE FEED')),
      TextButton(onPressed:_busy?null:_clear,child:const Text('Remove saved bridge settings')),
      const SizedBox(height:14),
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFF171126),borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('CONNECTION STATUS',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.bold)),
        const SizedBox(height:8),Text(_status,style:const TextStyle(height:1.4)),
        if(_lastUpdated!=null)Text('Last refresh: ${_lastUpdated!.toLocal().toString().substring(11,19)}',style:const TextStyle(color:Color(0xFFB9B1C8),fontSize:11)),
        for(final item in _instruments)...[
          const Divider(height:18),
          Text(item.name??item.symbol,style:const TextStyle(fontWeight:FontWeight.bold)),
          Text('Payout: ${item.payout==null?'Unavailable':'${item.payout!.toStringAsFixed(0)}%'}  •  Price: ${item.price?.toString()??'Waiting'}',style:const TextStyle(color:Color(0xFFB9B1C8))),
          Text('Market: ${item.available?'Available':'Unavailable'}  •  Tick time: ${item.tickTime?.toLocal().toString()??'No tick received'}',style:const TextStyle(color:Color(0xFFB9B1C8),fontSize:11)),
          Text('Stochastic %K 1H: ${item.oneHourK?.toStringAsFixed(2)??'Waiting'}  |  1M: ${item.oneMinuteK?.toStringAsFixed(2)??'Waiting'}',style:const TextStyle(color:Color(0xFFB9B1C8),fontSize:12)),
          Text('Stochastic %D 1H: ${item.oneHourD?.toStringAsFixed(2)??'Waiting'}  |  1M: ${item.oneMinuteD?.toStringAsFixed(2)??'Waiting'}',style:const TextStyle(color:Color(0xFFB9B1C8),fontSize:11)),
          Text('Strategy: ${item.strategyState.replaceAll('_',' ').toUpperCase()}  •  History: ${item.historyReady?'Ready':'Collecting'}  •  Tick: ${item.tickFresh?'Fresh':'Stale'}',style:TextStyle(color:item.signal?Colors.greenAccent:const Color(0xFFB9B1C8),fontSize:11,fontWeight:FontWeight.w600)),
          if(item.signal) const Text('CONFIRMED CONDITION',style:TextStyle(color:Colors.greenAccent,fontSize:10)),
        ]
      ])),
      const SizedBox(height:18),
      const Text('SETUP REQUIREMENT',style:TextStyle(color:Color(0xFFFFD36A),fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      const Text('A Python bridge must be running on a trusted computer/server with PO_SSID and BRIDGE_TOKEN set as private environment variables. The bridge supports up to five OTC symbols and runs its own one-second scanner while the hosting process is awake. The app polls every two seconds while this screen is open and sends pair-name-only local notifications while actively polling. iOS may suspend app polling in the background; remote push notifications are not configured. Free hosting may sleep, so continuous 24/7 monitoring is not guaranteed.',style:TextStyle(color:Color(0xFFB9B1C8),height:1.55)),
      const SizedBox(height:10),
      const Text('Unofficial Pocket Option protocol. Verify each displayed price and payout against your Pocket Option app. Missing or stale data must not be treated as a signal.',style:TextStyle(color:Colors.orangeAccent,height:1.5)),
    ])
  );
}
