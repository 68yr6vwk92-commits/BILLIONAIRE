import 'dart:convert';
import 'package:http/http.dart' as http;
import '../strategy/stochastic.dart';

/// Read-only OTCharts adapter. It does not log in to Pocket Option.
/// The API key belongs to OTCharts and must never be committed to source control.
class OtcChartsClient {
  OtcChartsClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();
  final http.Client _http;
  static const _base = 'https://otcharts.com';

  Future<Map<String, dynamic>> _get(String path, String apiKey, [Map<String, String>? query]) async {
    if (apiKey.trim().isEmpty) throw const OtcDataException('Enter an OTCharts API key first.');
    final uri = Uri.parse('$_base$path').replace(queryParameters: query);
    final response = await _http.get(uri, headers: {'Authorization': 'Bearer ${apiKey.trim()}', 'Accept': 'application/json'}).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String detail = 'HTTP ${response.statusCode}';
      try { detail = (jsonDecode(response.body) as Map<String, dynamic>)['error']?.toString() ?? detail; } catch (_) {}
      throw OtcDataException(detail);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<OtcInstrument>> fetchOtcSymbols(String apiKey) async {
    final json = await _get('/v1/symbols', apiKey, {'venue': 'otc'});
    final rows = (json['symbols'] as List<dynamic>? ?? const []);
    return rows.map((e) => OtcInstrument.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<StochasticCandle>> fetchCandles(String apiKey, String symbol, int timeframeSeconds, {int limit = 100}) async {
    final json = await _get('/v1/candles', apiKey, {'venue': 'otc', 'symbol': symbol, 'tf': '$timeframeSeconds', 'limit': '$limit'});
    final rows = (json['candles'] as List<dynamic>? ?? const []);
    return rows.map((e) {
      final row = e as Map<String, dynamic>;
      return StochasticCandle(time: DateTime.fromMillisecondsSinceEpoch((row['time'] as num).toInt() * 1000, isUtc: true), high: (row['high'] as num).toDouble(), low: (row['low'] as num).toDouble(), close: (row['close'] as num).toDouble());
    }).toList();
  }

  /// One server-sent-events connection carries up to five OTC symbols on API Lite.
  /// Free API keys do not include live streaming.
  Stream<OtcTick> watchLiveTicks(String apiKey, List<String> symbols) async* {
    if (symbols.isEmpty) throw const OtcDataException('Choose at least one OTC instrument.');
    final uri = Uri.parse('$_base/v1/stream').replace(queryParameters: {'venue': 'otc', 'symbol': symbols.join(',')});
    final request = http.Request('GET', uri)..headers.addAll({'Authorization': 'Bearer ${apiKey.trim()}', 'Accept': 'text/event-stream', 'Cache-Control': 'no-cache'});
    final response = await _http.send(request).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final body = await response.stream.bytesToString();
      String detail = 'HTTP ${response.statusCode}';
      try { detail = (jsonDecode(body) as Map<String, dynamic>)['error']?.toString() ?? detail; } catch (_) {}
      throw OtcDataException(detail);
    }
    String eventName = '';
    await for (final line in response.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.startsWith('event:')) { eventName = line.substring(6).trim(); continue; }
      if (line.startsWith('data:')) {
        final raw = line.substring(5).trim();
        if (eventName == 'tick') {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          yield OtcTick(symbol: data['symbol'] as String, price: (data['price'] as num).toDouble(), timeUtc: DateTime.fromMillisecondsSinceEpoch((data['time'] as num).toInt() * 1000, isUtc: true));
        } else if (eventName == 'closed' || eventName == 'dropped' || eventName == 'unavailable') {
          throw OtcDataException('OTC stream event $eventName: $raw');
        }
      }
      if (line.isEmpty) eventName = '';
    }
  }

  Future<OtcPairSnapshot> fetchPairSnapshot(String apiKey, OtcInstrument instrument) async {
    if (instrument.open != true) throw OtcDataException('${instrument.name} is not currently open for trading.');
    if (instrument.payout == null) throw OtcDataException('Payout is unavailable for ${instrument.name}; the 85% filter cannot be verified.');
    final calculator = const StochasticCalculator(period: 10, smoothK: 1, dPeriod: 5);
    final oneHourCandles = await fetchCandles(apiKey, instrument.symbol, 3600, limit: 30);
    final oneMinuteCandles = await fetchCandles(apiKey, instrument.symbol, 60, limit: 30);
    final oneHour = calculator.calculate(oneHourCandles);
    final oneMinute = calculator.calculate(oneMinuteCandles);
    if (oneHour == null || oneMinute == null) throw OtcDataException('Not enough candle history for ${instrument.name}.');
    return OtcPairSnapshot(instrument: instrument, oneHour: oneHour, oneMinute: oneMinute, observedAtUtc: DateTime.now().toUtc());
  }

  Future<Map<String, dynamic>> fetchUsage(String apiKey) => _get('/v1/usage', apiKey);
  void close() => _http.close();
}

class OtcInstrument {
  final String symbol;
  final String name;
  final double? payout;
  final bool? open;
  const OtcInstrument({required this.symbol, required this.name, this.payout, this.open});
  factory OtcInstrument.fromJson(Map<String, dynamic> json) => OtcInstrument(symbol: json['symbol'] as String, name: json['name'] as String, payout: (json['payout'] as num?)?.toDouble(), open: json['open'] as bool?);
}

class OtcDataException implements Exception {
  final String message;
  const OtcDataException(this.message);
  @override String toString() => message;
}

class OtcPairSnapshot {
  final OtcInstrument instrument;
  final StochasticValue oneHour;
  final StochasticValue oneMinute;
  final DateTime observedAtUtc;
  const OtcPairSnapshot({required this.instrument, required this.oneHour, required this.oneMinute, required this.observedAtUtc});
}
