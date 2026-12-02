import 'dart:convert';
import 'package:http/http.dart' as http;

class BridgeInstrument {
  final String symbol;
  final String? name;
  final double? payout;
  final bool available;
  final double? price;
  final DateTime? tickTime;
  final double? oneHourK;
  final double? oneMinuteK;
  final double? oneHourD;
  final double? oneMinuteD;
  final String strategyState;
  final bool historyReady;
  final bool tickFresh;
  final bool signal;
  final String? notificationPair;
  final String? notificationEventId;
  const BridgeInstrument({required this.symbol,this.name,this.payout,required this.available,this.price,this.tickTime,this.oneHourK,this.oneMinuteK,this.oneHourD,this.oneMinuteD,this.strategyState='waiting_for_verified_data',this.historyReady=false,this.tickFresh=false,this.signal=false,this.notificationPair,this.notificationEventId});
  factory BridgeInstrument.fromJson(Map<String,dynamic> j) {
    final tick=j['tick'] as Map<String,dynamic>?;
    final stoch=j['stochastic'] as Map<String,dynamic>? ?? const {};
    final strategy=j['strategy'] as Map<String,dynamic>? ?? const {};
    return BridgeInstrument(
      symbol:j['symbol'] as String,name:j['name'] as String?,
      payout:(j['payout'] as num?)?.toDouble(),available:j['available']==true,
      price:(tick?['price'] as num?)?.toDouble(),
      tickTime:(tick?['time'] as num?)==null?null:DateTime.fromMillisecondsSinceEpoch(((tick!['time'] as num).toDouble()*1000).round(),isUtc:true),
      oneHourK:(stoch['one_hour_k'] as num?)?.toDouble(),
      oneMinuteK:(stoch['one_minute_k'] as num?)?.toDouble(),
      oneHourD:(stoch['one_hour_d'] as num?)?.toDouble(),
      oneMinuteD:(stoch['one_minute_d'] as num?)?.toDouble(),
      strategyState:strategy['state'] as String? ?? 'waiting_for_verified_data',
      historyReady:j['history_ready']==true,tickFresh:j['tick_fresh']==true,signal:strategy['signal']==true,
      notificationPair:strategy['notification'] as String?,
      notificationEventId:strategy['notification_event_id'] as String?,
    );
  }
}
class PocketBridgeClient {
  PocketBridgeClient({http.Client? client}):_http=client??http.Client();
  final http.Client _http;
  Future<List<BridgeInstrument>> fetchMarket(String baseUrl,String token) async {
    final base=baseUrl.trim().replaceFirst(RegExp(r'/+$'),'');
    if(!base.startsWith('https://') && !base.startsWith('http://127.0.0.1') && !base.startsWith('http://localhost')) {
      throw const FormatException('Use HTTPS for a remote bridge.');
    }
    final response=await _http.get(Uri.parse('$base/v1/market'),headers:{'Authorization':'Bearer ${token.trim()}','Accept':'application/json'}).timeout(const Duration(seconds:15));
    if(response.statusCode!=200) throw Exception('Bridge returned HTTP ${response.statusCode}: ${response.body}');
    final json=jsonDecode(response.body) as Map<String,dynamic>;
    if(json['read_only']!=true || json['source']!='Pocket Option OTC WebSocket') throw const FormatException('Unrecognized market source.');
    return (json['instruments'] as List<dynamic>? ?? const []).map((e)=>BridgeInstrument.fromJson(e as Map<String,dynamic>)).toList();
  }
  Future<void> acknowledgeNotification(String baseUrl,String token,String eventId) async {
    var base=baseUrl.trim();
    while(base.endsWith('/')) { base=base.substring(0,base.length-1); }
    final response=await _http.post(
      Uri.parse('$base/v1/notifications/$eventId/ack'),
      headers:{'Authorization':'Bearer ${token.trim()}','Accept':'application/json'},
    ).timeout(const Duration(seconds:10));
    if(response.statusCode!=200 && response.statusCode!=204) {
      throw Exception('Notification acknowledgement failed: HTTP ${response.statusCode}');
    }
  }
  void close()=>_http.close();
}
