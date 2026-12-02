# BILLIONAIRE read-only OTC bridge

This optional Python service uses the unofficial `chema-creator/PocketOptionApi` WebSocket client to read Pocket Option's own OTC asset catalogue, payout and live ticks. It exposes only `/health` and `/v1/market`; there are deliberately no order/trading endpoints.

## Run locally

1. Use a trusted computer/server with Python 3.10+.
2. Install: `pip install -r requirements.txt`
3. Set `PO_SSID`, `BRIDGE_TOKEN`, and optionally `OTC_SYMBOLS` as environment variables. Do not commit `.env`, SSID, or token. The SSID is a live account session credential.
4. Start: `uvicorn server:app --host 127.0.0.1 --port 8765`
5. Send `Authorization: Bearer <BRIDGE_TOKEN>` to `/health` and `/v1/market`.

The default symbol list is five OTC pairs maximum. Confirm each pair and payout against the Pocket Option app. Missing payout/tick or disconnected feed must be treated as unavailable, never inferred. This is unofficial and can break if Pocket Option changes its protocol. The Python client also documents a TLS-verification caveat in its HTTP helper; this bridge relies on its WebSocket market-data methods only.

**Important:** This is a bridge component, not yet connected to the Flutter UI, and a computer/server must stay online for continuous monitoring. Do not expose this service to the public internet without HTTPS, firewalling, and a strong token. Never share SSID in chat or commit it to GitHub.


Strategy update: the payout requirement has been removed. Signals are evaluated using the 1H/1M Stochastic thresholds and verified fresh OTC quotes only. A quote source must still be validated against Pocket Option before live alerts are trusted.
