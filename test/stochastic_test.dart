import 'package:flutter_test/flutter_test.dart';
import 'package:billionaire/strategy/stochastic.dart';

void main() {
  test('10/1/5 stochastic returns a bounded %K and smoothed %D', () {
    final candles = List.generate(14, (i) => StochasticCandle(time: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)), low: 10, high: 20, close: i == 13 ? 19 : 15));
    final value = const StochasticCalculator(period: 10, smoothK: 1, dPeriod: 5).calculate(candles);
    expect(value, isNotNull);
    expect(value!.percentK, inInclusiveRange(0, 100));
    expect(value.percentD, inInclusiveRange(0, 100));
  });

  test('insufficient candle history returns null', () {
    final candles = List.generate(9, (i) => StochasticCandle(time: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)), low: 1, high: 2, close: 1.5));
    expect(const StochasticCalculator().calculate(candles), isNull);
  });
}
