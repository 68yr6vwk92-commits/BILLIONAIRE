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
