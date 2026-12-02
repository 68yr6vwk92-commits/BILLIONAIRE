import 'dart:convert';
import 'package:http/http.dart' as http;

class BridgeInstrument {
  final String symbol;
  final String? name;
  final double? payout;
  final bool available;
  final double? price;
  final DateTime? tickTime;
  const BridgeInstrument({required this.symbol,this.name,this.payout,required this.available,this.price,this.tickTime});
  factory BridgeInstrument.fromJson(Map<String,dynamic> j) {
    final tick=j['tick'] as Map<String,dynamic>?;
    return BridgeInstrument(symbol:j['symbol'] as String,name:j['name'] as String?,payout:(j['payout'] as num?)?.toDouble(),available:j['available']==true,price:(tick?['price'] as num?)?.toDouble(),tickTime:(tick?['time'] as num?)==null?null:DateTime.fromMillisecondsSinceEpoch(((tick!['time'] as num).toDouble()*1000).round(),isUtc:true));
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
  void close()=>_http.close();
}
