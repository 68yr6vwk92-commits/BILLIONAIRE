class StochasticCandle {
  final DateTime time;
  final double high;
  final double low;
  final double close;

  const StochasticCandle({required this.time, required this.high, required this.low, required this.close});
}

class StochasticValue {
  final double percentK;
  final double percentD;
  const StochasticValue({required this.percentK, required this.percentD});
}

/// Stochastic settings 10/1/5: lookback 10, %K smoothing 1, %D smoothing 5.
/// Replace the last candle on every tick to calculate an intrabar value.
class StochasticCalculator {
  const StochasticCalculator({this.period = 10, this.smoothK = 1, this.dPeriod = 5});

  final int period;
  final int smoothK;
  final int dPeriod;

  StochasticValue? calculate(List<StochasticCandle> candles) {
    if (period < 1 || smoothK < 1 || dPeriod < 1 || candles.length < period) return null;
    final rawK = <double>[];
    for (var end = period; end <= candles.length; end++) {
      final window = candles.sublist(end - period, end);
      final highest = window.map((c) => c.high).reduce((a, b) => a > b ? a : b);
      final lowest = window.map((c) => c.low).reduce((a, b) => a < b ? a : b);
      final close = window.last.close;
      rawK.add(highest == lowest ? 50.0 : ((close - lowest) / (highest - lowest)) * 100.0);
    }
    final smoothedK = _sma(rawK, smoothK);
    if (smoothedK.isEmpty) return null;
    final smoothedD = _sma(smoothedK, dPeriod);
    return StochasticValue(percentK: smoothedK.last, percentD: smoothedD.isEmpty ? smoothedK.last : smoothedD.last);
  }

  List<double> _sma(List<double> values, int length) {
    if (values.length < length) return const [];
    final result = <double>[];
    for (var i = length - 1; i < values.length; i++) {
      final slice = values.sublist(i - length + 1, i + 1);
      result.add(slice.reduce((a, b) => a + b) / length);
    }
    return result;
  }
}
