"""Pure candle aggregation helpers shared by the OTC bridge and unit tests."""


def add_tick(history: dict, forming: dict, symbol: str, timestamp: float,
             price: float, period: int) -> None:
    """Update the current candle, including when history contains its bucket."""
    key = (symbol, period)
    bucket = int(timestamp // period) * period
    rows = history.setdefault(key, [])
    candle = forming.get(key)

    if candle is None:
        if rows and bucket < rows[-1]["time"]:
            return
        if rows and bucket == rows[-1]["time"]:
            candle = rows.pop()
            forming[key] = candle

    if candle is None or bucket > candle["time"]:
        if candle is not None:
            rows.append(candle)
            history[key] = rows[-80:]
        forming[key] = {
            "time": bucket, "open": price, "high": price,
            "low": price, "close": price,
        }
        return

    if bucket < candle["time"]:
        return
    candle["high"] = max(candle["high"], price)
    candle["low"] = min(candle["low"], price)
    candle["close"] = price


def current_candles(history: dict, forming: dict, symbol: str,
                    period: int) -> list[dict]:
    rows = list(history.get((symbol, period), []))
    live = forming.get((symbol, period))
    if live is not None:
        rows.append(live)
    return rows


def tick_is_fresh(server_native_now: float, tick_native_time: float | None,
                  max_age_seconds: float = 15.0) -> bool:
    """Compare Pocket Option native-clock tick timestamps in the same clock domain."""
    return (tick_native_time is not None and
            0 <= server_native_now - tick_native_time <= max_age_seconds)


def native_to_utc_timestamp(native_timestamp: float | None,
                            native_utc_offset: float) -> float | None:
    """Convert a broker-native tick epoch to UTC for display/API consumers."""
    if native_timestamp is None:
        return None
    return native_timestamp - native_utc_offset
