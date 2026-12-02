/// Tunisia uses UTC+1. Convert from UTC instead of trusting the phone's
/// configurable timezone, which may be restricted or incorrect.
DateTime tunisianTimeNow() => DateTime.now().toUtc().add(const Duration(hours: 1));
DateTime tunisianTimeFromUtc(DateTime utc) => utc.toUtc().add(const Duration(hours: 1));

enum SignalSide { upper, lower }

class StrategySignal {
  final String pair;
  final SignalSide side;
  final DateTime detectedAt;
  const StrategySignal({required this.pair, required this.side, required this.detectedAt});

  /// Notification body is deliberately only the pair name.
  String get notificationBody => pair;
}

class StrategyEngine {
  StrategyEngine({this.minimumPayout = 85.0});

  final double minimumPayout;
  final Map<String, SignalSide> _pending = {};

  bool isWithinMonitoringWindow(DateTime tunisianLocalTime) {
    final minutes = tunisianLocalTime.hour * 60 + tunisianLocalTime.minute;
    return minutes >= 5 * 60 && minutes < 22 * 60;
  }

  /// Values are live %K readings. Call on every quote update, not only candle close.
  /// The caller must supply verified platform-matched values and payout.
  StrategySignal? evaluate({
    required String pair,
    required double oneHourK,
    required double oneMinuteK,
    required double payoutPercent,
    required DateTime tunisianLocalTime,
  }) {
    if (!isWithinMonitoringWindow(tunisianLocalTime)) {
      _pending.remove(pair);
      return null;
    }

    var pending = _pending[pair];
    if (pending == SignalSide.upper && oneHourK < 94) {
      _pending.remove(pair);
      pending = null;
    } else if (pending == SignalSide.lower && oneHourK > 6) {
      _pending.remove(pair);
      pending = null;
    }

    if (pending == null) {
      if (oneHourK >= 95) {
        pending = SignalSide.upper;
        _pending[pair] = pending;
      } else if (oneHourK <= 5) {
        pending = SignalSide.lower;
        _pending[pair] = pending;
      } else {
        return null;
      }
    }

    if (payoutPercent < minimumPayout) return null;
    if (pending == SignalSide.upper && oneMinuteK >= 95) {
      return StrategySignal(pair: pair, side: pending, detectedAt: tunisianLocalTime);
    }
    if (pending == SignalSide.lower && oneMinuteK <= 5) {
      return StrategySignal(pair: pair, side: pending, detectedAt: tunisianLocalTime);
    }
    return null;
  }

  SignalSide? pendingSideFor(String pair) => _pending[pair];
  void resetPair(String pair) => _pending.remove(pair);
  void resetAll() => _pending.clear();
}

/// Implementations must provide quotes and payout from a source validated
/// against Pocket Option OTC. No third-party feed is assumed equivalent.
abstract interface class OtcMarketDataSource {
  Future<List<String>> availablePairs();
  Stream<OtcMarketUpdate> watchPair(String pair);
}

class OtcMarketUpdate {
  final String pair;
  final double oneHourK;
  final double oneMinuteK;
  final double payoutPercent;
  final DateTime tunisianLocalTime;
  const OtcMarketUpdate({required this.pair, required this.oneHourK, required this.oneMinuteK, required this.payoutPercent, required this.tunisianLocalTime});
}
