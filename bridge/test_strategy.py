import unittest
from datetime import datetime, timezone
from strategy import PairStrategy, stochastic_k, stochastic_d


class StrategyTests(unittest.TestCase):
    def setUp(self):
        self.now = datetime(2026, 12, 2, 12, 0, tzinfo=timezone.utc)

    def test_stochastic_calculations(self):
        candles = [{"high": 10.0, "low": 0.0, "close": float(i)} for i in range(1, 15)]
        self.assertIsNotNone(stochastic_k(candles, 10))
        self.assertIsNotNone(stochastic_d(candles, 10, 5))
        self.assertIsNone(stochastic_d(candles[:13], 10, 5))

    def test_upper_setup_and_confirmation_without_payout(self):
        s = PairStrategy()
        self.assertFalse(s.evaluate("EUR/USD OTC", 95, 80, self.now)["signal"])
        result = s.evaluate("EUR/USD OTC", 96, 95, self.now)
        self.assertTrue(result["signal"])
        self.assertEqual(result["notification"], "EUR/USD OTC")

    def test_confirmation_emits_once_until_reentry(self):
        s = PairStrategy()
        self.assertTrue(s.evaluate("EUR/USD OTC", 95, 95, self.now)["signal"])
        self.assertFalse(s.evaluate("EUR/USD OTC", 95, 96, self.now)["signal"])
        self.assertFalse(s.evaluate("EUR/USD OTC", 95, 90, self.now)["signal"])
        self.assertTrue(s.evaluate("EUR/USD OTC", 95, 95, self.now)["signal"])

    def test_upper_cancel_below_94(self):
        s = PairStrategy()
        s.evaluate("EUR/USD OTC", 95, 80, self.now)
        result = s.evaluate("EUR/USD OTC", 93.9, 99, self.now)
        self.assertFalse(result["signal"])
        self.assertIsNone(s.pending)

    def test_lower_cancel_above_6(self):
        s = PairStrategy()
        s.evaluate("EUR/USD OTC", 5, 20, self.now)
        result = s.evaluate("EUR/USD OTC", 6.1, 1, self.now)
        self.assertFalse(result["signal"])
        self.assertIsNone(s.pending)

    def test_tunisia_window(self):
        s = PairStrategy()
        before = datetime(2026, 12, 2, 3, 59, tzinfo=timezone.utc)
        inside = datetime(2026, 12, 2, 4, 0, tzinfo=timezone.utc)
        after = datetime(2026, 12, 2, 21, 0, tzinfo=timezone.utc)
        self.assertEqual(s.evaluate("X", 95, 95, before)["state"], "outside_window")
        self.assertTrue(s.evaluate("Y", 95, 95, inside)["signal"])
        self.assertEqual(s.evaluate("Z", 95, 95, after)["state"], "outside_window")


if __name__ == "__main__":
    unittest.main()
