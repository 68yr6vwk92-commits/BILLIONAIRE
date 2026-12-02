import 'package:flutter_test/flutter_test.dart';
import 'package:billionaire/strategy/strategy_engine.dart';

void main() {
  final time = DateTime(2026, 12, 2, 12, 0);

  test('upper setup waits for 1H then confirms on 1M', () {
    final engine = StrategyEngine();
    expect(engine.evaluate(pair: 'EUR/USD OTC', oneHourK: 95, oneMinuteK: 80, payoutPercent: 90, tunisianLocalTime: time), isNull);
    final signal = engine.evaluate(pair: 'EUR/USD OTC', oneHourK: 96, oneMinuteK: 95, payoutPercent: 90, tunisianLocalTime: time);
    expect(signal?.side, SignalSide.upper);
    expect(signal?.notificationBody, 'EUR/USD OTC');
  });

  test('upper setup cancels below 94', () {
    final engine = StrategyEngine();
    engine.evaluate(pair: 'EUR/USD OTC', oneHourK: 95, oneMinuteK: 70, payoutPercent: 90, tunisianLocalTime: time);
    engine.evaluate(pair: 'EUR/USD OTC', oneHourK: 93.9, oneMinuteK: 99, payoutPercent: 90, tunisianLocalTime: time);
    expect(engine.pendingSideFor('EUR/USD OTC'), isNull);
  });

  test('lower setup cancels above 6', () {
    final engine = StrategyEngine();
    engine.evaluate(pair: 'GBP/JPY OTC', oneHourK: 5, oneMinuteK: 30, payoutPercent: 90, tunisianLocalTime: time);
    engine.evaluate(pair: 'GBP/JPY OTC', oneHourK: 6.1, oneMinuteK: 1, payoutPercent: 90, tunisianLocalTime: time);
    expect(engine.pendingSideFor('GBP/JPY OTC'), isNull);
  });

  test('payout below 85 suppresses signal', () {
    final engine = StrategyEngine();
    expect(engine.evaluate(pair: 'EUR/USD OTC', oneHourK: 95, oneMinuteK: 95, payoutPercent: 84.99, tunisianLocalTime: time), isNull);
  });

  test('monitoring window is 05:00 inclusive to 22:00 exclusive', () {
    final engine = StrategyEngine();
    expect(engine.isWithinMonitoringWindow(DateTime(2026, 12, 2, 5, 0)), isTrue);
    expect(engine.isWithinMonitoringWindow(DateTime(2026, 12, 2, 21, 59)), isTrue);
    expect(engine.isWithinMonitoringWindow(DateTime(2026, 12, 2, 22, 0)), isFalse);
  });
}
