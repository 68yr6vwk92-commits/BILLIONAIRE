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
