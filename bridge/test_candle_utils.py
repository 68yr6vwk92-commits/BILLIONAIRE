import unittest

from candle_utils import add_tick, current_candles, tick_is_fresh, native_to_utc_timestamp


class CandleAggregationTests(unittest.TestCase):
    def setUp(self):
        self.history = {}
        self.forming = {}

    def test_broker_native_clock_freshness_and_utc_conversion(self):
        utc_now = 1_800_000_000.0
        native_offset = 7200.0
        native_now = utc_now + native_offset
        fresh_native_tick = native_now - 4
        self.assertTrue(tick_is_fresh(native_now, fresh_native_tick, 15))
        self.assertFalse(tick_is_fresh(native_now, native_now - 16, 15))
        self.assertFalse(tick_is_fresh(native_now, native_now + 1, 15))
        self.assertAlmostEqual(native_to_utc_timestamp(fresh_native_tick, native_offset), utc_now - 4)
        self.assertIsNone(native_to_utc_timestamp(None, native_offset))

    def test_tick_updates_existing_current_historical_candle(self):
        self.history[("EURUSD_otc", 60)] = [
            {"time": 120, "open": 1.1, "high": 1.2, "low": 1.0, "close": 1.15}
        ]
        add_tick(self.history, self.forming, "EURUSD_otc", 145, 1.25, 60)
        rows = current_candles(self.history, self.forming, "EURUSD_otc", 60)
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["time"], 120)
        self.assertEqual(rows[0]["high"], 1.25)
        self.assertEqual(rows[0]["close"], 1.25)
        self.assertEqual(self.history[("EURUSD_otc", 60)], [])

    def test_new_bucket_closes_previous_candle_and_starts_next(self):
        add_tick(self.history, self.forming, "EURUSD_otc", 61, 1.10, 60)
        add_tick(self.history, self.forming, "EURUSD_otc", 89, 1.15, 60)
        add_tick(self.history, self.forming, "EURUSD_otc", 121, 1.12, 60)
        rows = current_candles(self.history, self.forming, "EURUSD_otc", 60)
        self.assertEqual(len(rows), 2)
        self.assertEqual(rows[0]["time"], 60)
        self.assertEqual(rows[0]["high"], 1.15)
        self.assertEqual(rows[0]["close"], 1.15)
        self.assertEqual(rows[1]["time"], 120)
        self.assertEqual(rows[1]["open"], 1.12)

    def test_old_tick_does_not_rewrite_newer_candle(self):
        add_tick(self.history, self.forming, "EURUSD_otc", 121, 1.12, 60)
        add_tick(self.history, self.forming, "EURUSD_otc", 61, 1.10, 60)
        rows = current_candles(self.history, self.forming, "EURUSD_otc", 60)
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["time"], 120)
        self.assertEqual(rows[0]["close"], 1.12)


if __name__ == "__main__":
    unittest.main()
