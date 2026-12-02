import unittest
from datetime import datetime, timezone
from strategy import PairStrategy, stochastic_k, stochastic_d

class StrategyTests(unittest.TestCase):
    def test_stochastic_k_bounds_and_calculation(self):
        candles = [{"high": 10.0, "low": 0.0, "close": float(i)} for i in range(1, 11)]
        self.assertAlmostEqual(stochastic_k(candles, 10), 100.0)

    def test_stochastic_d_requires_fourteen_bars(self):
        candles = [{"high": 10.0, "low": 0.0, "close": float(i)} for i in range(1, 15)]
        self.assertIsNotNone(stochastic_d(candles, 10, 5))
        self.assertIsNone(stochastic_d(candles[:13], 10, 5))

    def test_requires_history(self):
        self.assertIsNone(stochastic_k([{"high": 1, "low": 0, "close": 1}], 10))

    def test_upper_setup_then_confirmation(self):
        s = PairStrategy()
        now = datetime(2026, 12, 2, 12, 0, tzinfo=timezone.utc)
        self.assertFalse(s.evaluate("EURUSD_otc", 95, 80, 90, now)["signal"])
        result = s.evaluate("EURUSD_otc", 96, 95, 90, now)
        self.assertTrue(result["signal"])
        self.assertEqual(result["notification"], "EURUSD_otc")

    def test_signal_emits_once_until_condition_reenters(self):
        s = PairStrategy()
        now = datetime(2026, 12, 2, 12, 0, tzinfo=timezone.utc)
        self.assertTrue(s.evaluate("EUR/USD OTC", 95, 95, 90, now)["signal"])
        self.assertFalse(s.evaluate("EUR/USD OTC", 95, 96, 90, now)["signal"])
        self.assertFalse(s.evaluate("EUR/USD OTC", 95, 90, 90, now)["signal"])
        self.assertTrue(s.evaluate("EUR/USD OTC", 95, 95, 90, now)["signal"])

    def test_upper_cancel_below_94(self):
        s = PairStrategy()
        now = datetime(2026, 12, 2, 12, 0, tzinfo=timezone.utc)
        s.evaluate("EURUSD_otc", 95, 80, 90, now)
        result = s.evaluate("EURUSD_otc", 93.9, 99, 90, now)
        self.assertFalse(result["signal"])
        self.assertIsNone(s.pending)

    def test_lower_cancel_above_6(self):
        s = PairStrategy()
        now = datetime(2026, 12, 2, 12, 0, tzinfo=timezone.utc)
        s.evaluate("EURUSD_otc", 5, 20, 90, now)
        result = s.evaluate("EURUSD_otc", 6.1, 1, 90, now)
        self.assertFalse(result["signal"])
        self.assertIsNone(s.pending)

    def test_payout_filter(self):
        s = PairStrategy()
        now = datetime(2026, 12, 2, 12, 0, tzinfo=timezone.utc)
        result = s.evaluate("EURUSD_otc", 95, 95, 84.99, now)
        self.assertFalse(result["signal"])
        self.assertEqual(result["state"], "payout_below_85")

    def test_tunisia_window(self):
        s = PairStrategy()
        before = datetime(2026, 12, 2, 3, 59, tzinfo=timezone.utc) # 04:59 Tunisia
        inside = datetime(2026, 12, 2, 4, 0, tzinfo=timezone.utc) # 05:00 Tunisia
        after = datetime(2026, 12, 2, 21, 0, tzinfo=timezone.utc) # 22:00 Tunisia
        self.assertEqual(s.evaluate("X", 95, 95, 90, before)["state"], "outside_window")
        self.assertTrue(s.evaluate("Y", 95, 95, 90, inside)["signal"])
        self.assertEqual(s.evaluate("Z", 95, 95, 90, after)["state"], "outside_window")

if __name__ == "__main__":
    unittest.main()
