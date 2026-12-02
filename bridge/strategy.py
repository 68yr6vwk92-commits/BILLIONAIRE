"""Pure, read-only strategy calculations for BILLIONAIRE."""
from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Iterable

def stochastic_k(candles: list[dict], period: int = 10) -> float | None:
    if len(candles) < period:
        return None
    window = candles[-period:]
    highest = max(float(c["high"]) for c in window)
    lowest = min(float(c["low"]) for c in window)
    close = float(window[-1]["close"])
    if highest == lowest:
        return 50.0
    return max(0.0, min(100.0, (close - lowest) / (highest - lowest) * 100.0))

def stochastic_d(candles: list[dict], period: int = 10, signal_period: int = 5) -> float | None:
    if len(candles) < period + signal_period - 1:
        return None
    values = [
        stochastic_k(candles[:end], period)
        for end in range(len(candles) - signal_period + 1, len(candles) + 1)
    ]
    if any(value is None for value in values):
        return None
    return sum(values) / signal_period

@dataclass
class PairStrategy:
    pending: str | None = None
    confirmation_active: bool = False

    def evaluate(self, pair: str, k1h: float | None, k1m: float | None,
                 payout: float | None, now_utc: datetime) -> dict:
        local = now_utc.astimezone(timezone.utc).replace(tzinfo=None)
        # Tunisia is UTC+1; use UTC arithmetic, independent of host timezone.
        local_hour = (now_utc.hour + 1) % 24
        local_minute = now_utc.minute
        in_window = 300 <= local_hour * 60 + local_minute < 1320
        if not in_window:
            self.pending = None
            return {"state": "outside_window", "signal": False}
        if k1h is None or k1m is None or payout is None:
            self.confirmation_active = False
            return {"state": "waiting_for_verified_data", "signal": False}
        if self.pending == "upper" and k1h < 94:
            self.pending = None
            self.confirmation_active = False
        elif self.pending == "lower" and k1h > 6:
            self.pending = None
            self.confirmation_active = False
        if self.pending is None:
            if k1h >= 95:
                self.pending = "upper"
            elif k1h <= 5:
                self.pending = "lower"
        if self.pending is None:
            self.confirmation_active = False
            return {"state": "watching", "signal": False}
        if payout < 85:
            self.confirmation_active = False
            return {"state": "payout_below_85", "signal": False, "pending": self.pending}
        confirmed = (self.pending == "upper" and k1m >= 95) or (self.pending == "lower" and k1m <= 5)
        if confirmed and not self.confirmation_active:
            self.confirmation_active = True
            return {"state": "confirmed", "signal": True, "pending": self.pending, "notification": pair}
        if not confirmed:
            self.confirmation_active = False
        return {"state": "confirmed" if confirmed else "waiting_1m_confirmation",
                "signal": False, "pending": self.pending}
