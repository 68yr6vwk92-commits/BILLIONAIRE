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
