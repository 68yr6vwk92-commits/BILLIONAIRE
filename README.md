# BILLIONAIRE

A read-only Pocket Option OTC signal companion built with Flutter for Android and iOS.

## Current prototype
- Dark purple and gold dashboard.
- Diagnostics screen.
- Strategy profile displayed in the app.
- GitHub Actions workflow for building an Android release APK.
- Live signals intentionally disabled until a trustworthy Pocket Option OTC quote and payout source is validated.

## Strategy specification
- Stochastic Oscillator: 10 / 1 / 5 on 1H and 1M.
- Intrabar evaluation, not candle-close-only.
- Upper setup: 1H reaches 95 or above, then monitor the same pair on 1M for 95. Cancel if 1H falls below 94 before confirmation.
- Lower setup: 1H reaches 5 or below, then monitor the same pair on 1M for 5. Cancel if 1H rises above 6 before confirmation.
- Minimum payout: 85%.
- Monitoring schedule: daily, Tunisia local time, 05:00–22:00.
- Notification text must contain only the pair name.
- No Pocket Option login, credentials, or automatic trade execution.

## Data integrity
Pocket Option OTC prices and payout values are platform-specific. Other market feeds must not be assumed equivalent. Live alerts must remain disabled until a suitable source is validated against Pocket Option.

## Android build
GitHub Actions runs the Build Android APK workflow on pushes to main, or manually from the Actions tab. Download the APK from the completed workflow run's Artifacts section.

## iOS build
A physical iPhone requires an appropriately signed and provisioned IPA. The Android workflow does not create an installable iOS IPA.

## Read-only OTC data connector
- `lib/data/otcharts_client.dart` implements the documented OTCharts HTTPS endpoints for the Pocket Option OTC catalogue and historical candles.
- The API key is entered by the user and stored with device secure storage; never commit a key or share a Pocket Option password/session token.
- The connector is not an official Pocket Option API. It is a third-party data service and must be compared against the platform before any signals are enabled.
- OTCharts currently documents a free tier limited to one book, five instruments, 200 requests in the first month, no live streaming and no payout percentages. This is insufficient for the requested all-pairs live scanner. A successful catalogue test is not proof of live data or payout compatibility.
- BILLIONAIRE must fail closed: missing/stale data, unavailable payout, closed pair, or an unverified feed must never produce a signal.
