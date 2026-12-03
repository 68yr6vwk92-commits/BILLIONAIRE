# BILLIONAIRE

[![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/68yr6vwk92-commits/BILLIONAIRE)

A read-only Pocket Option OTC signal companion built with Flutter for Android and iOS.

## Current prototype
- Dark purple and gold dashboard.
- Diagnostics screen.
- Strategy profile displayed in the app.
- GitHub Actions workflow for building an Android release APK.

## Strategy specification
- Stochastic Oscillator: 10 / 1 / 5 on 1H and 1M.
- Intrabar evaluation, not candle-close-only.
- Upper setup: 1H reaches 95 or above, then monitor the same pair on 1M for 95. Cancel if 1H falls below 94 before confirmation.
- Lower setup: 1H reaches 5 or below, then monitor the same pair on 1M for 5. Cancel if 1H rises above 6 before confirmation.
- Monitoring schedule: daily, Tunisia local time, 05:00–22:00.
- Notification text must contain only the pair name.
- The bridge reads Pocket Option quotes with a private server-side SSID secret; the app never stores the SSID and never places trades.

## Data integrity
Pocket Option OTC prices are platform-specific. Other market feeds must not be assumed equivalent. Live alerts must remain disabled until a suitable source is validated against Pocket Option.

## Android build
GitHub Actions runs the Build Android APK workflow on pushes to main, or manually from the Actions tab. Download the APK from the completed workflow run's Artifacts section.

## iOS build
A physical iPhone requires an appropriately signed and provisioned IPA. The Android workflow does not create an installable iOS IPA.

## Read-only OTC data connector
- `lib/data/otcharts_client.dart` implements the documented OTCharts HTTPS endpoints for the Pocket Option OTC catalogue and historical candles.
- The API key is entered by the user and stored with device secure storage; never commit a key or share a Pocket Option password/session token. The current free tier does not provide live streaming, so it is not used for intrabar signals.
- The connector is not an official Pocket Option API. It is a third-party data service and must be compared against the platform before any signals are enabled.

## Unofficial Pocket Option read-only bridge (prototype)
- `bridge/server.py` connects to the unofficial PocketOptionApi WebSocket client using `PO_SSID` as a private server environment secret.
- The bridge discovers the full available OTC catalogue, filters for live payout >= 85%, then attempts up to 70% of a configurable subscription ceiling (default ceiling 100, target 70). The ceiling is a safety setting, not a verified Pocket Option maximum; the number actually subscribed is reported by /health. It loads historical 1-minute and 1-hour candles, incorporates buffered live ticks, and calculates intrabar %K.
- The bridge exposes read-only `/health` and `/v1/market` endpoints only. There are no trade execution routes.
- The bridge runs a one-second server-side scanner task while its process is awake, so strategy evaluation no longer depends on the phone requesting `/v1/market`. Scanner errors clear the cached snapshot so stale data is not served as current.
- The candle aggregator updates a forming candle even when the broker's historical response already includes that candle; unit tests cover same-bucket updates, bucket rollover, and stale ticks.
- Flutter displays %K/%D readings and strategy state while the Data Source screen is open. It polls every two seconds and can issue pair-name-only local notifications while active. iOS can suspend this polling when the app is backgrounded; remote push is not implemented.
- Server-side scanning only lasts while the hosting process is running. Render's free service can sleep when idle, so this is not reliable 24/7 monitoring and does not provide background phone notifications.
- `render.yaml` is an optional free-tier prototype deployment. Free hosting can sleep and is not suitable for guaranteed always-on alerts.
- This protocol is unofficial and can break. Validate each live price against the Pocket Option app. Never put SSID or bridge tokens in source code, commits, chat, or app source.
- Unit tests: `python -m unittest discover -s bridge -p 'test_*.py'`.


Strategy payout filter: only currently available OTC pairs with a live payout of at least 85% are eligible for signals. The bridge re-checks payout and availability on each scan. Subscription headroom defaults to 70% of the configured ceiling (100 by default); this does not imply that the broker supports 100 simultaneous subscriptions. Validate live prices and subscription stability against Pocket Option before relying on alerts.
