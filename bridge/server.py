"""Read-only Pocket Option OTC bridge with an independent server-side scanner."""
import asyncio
import os
import time
import uuid
import math
from collections import defaultdict, deque
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from typing import Any

from fastapi import FastAPI, Header, HTTPException
from pocketoptionapi import PocketOption
from strategy import PairStrategy, stochastic_k, stochastic_d
from candle_utils import add_tick, current_candles, tick_is_fresh, native_to_utc_timestamp

SSID = os.environ.get("PO_SSID", "").strip()
BRIDGE_TOKEN = os.environ.get("BRIDGE_TOKEN", "").strip()
SUBSCRIPTION_CAPACITY = max(1, int(os.environ.get("MAX_SUBSCRIPTION_CAPACITY", "100")))
UTILIZATION_RATIO = min(1.0, max(0.1, float(os.environ.get("SUBSCRIPTION_UTILIZATION", "0.70"))))
PAYOUT_MIN = max(0.0, float(os.environ.get("PAYOUT_MIN", "85")))
TARGET_SUBSCRIPTIONS = max(1, math.floor(SUBSCRIPTION_CAPACITY * UTILIZATION_RATIO))
SYMBOLS: list[str] = []
SUBSCRIBED_SYMBOLS: list[str] = []
client: PocketOption | None = None
history: dict[tuple[str, int], list[dict]] = {}
forming: dict[tuple[str, int], dict] = {}
strategies: dict[str, PairStrategy] = defaultdict(PairStrategy)
seen_tick_order: dict[str, deque] = defaultdict(lambda: deque(maxlen=2000))
seen_tick_set: dict[str, set[tuple[float, float]]] = defaultdict(set)
latest_snapshot: dict[str, Any] | None = None
last_scan_utc: str | None = None
scanner_error: str | None = None
pending_notifications: dict[str, dict[str, Any]] = {}


def display_pair(symbol: str) -> str:
    raw = symbol.removesuffix("_otc").replace("/", "").upper()
    if len(raw) == 6:
        return f"{raw[:3]}/{raw[3:]} OTC"
    return symbol.replace("_", " ").upper()


def payout_percent(value: Any) -> float:
    try:
        number = float(value)
        return number * 100.0 if 0 < number <= 1 else number
    except (TypeError, ValueError):
        return 0.0


def authorize(authorization: str | None) -> None:
    if not BRIDGE_TOKEN or authorization != f"Bearer {BRIDGE_TOKEN}":
        raise HTTPException(status_code=401, detail="Unauthorized")


def collect_market_snapshot() -> dict[str, Any]:
    """One serialized scanner pass. Called by the background worker, not the app."""
    global latest_snapshot, last_scan_utc, scanner_error
    if not client or not client.check_connect() or not client.is_time_synced():
        raise RuntimeError("Market WebSocket is disconnected or time is not synchronized.")

    assets = client.get_assets() or {}
    server_now_utc = float(client.get_server_timestamp())
    server_now_native = float(client.api.time_sync.get_server_native_time())
    native_utc_offset = server_now_native - server_now_utc
    now = datetime.now(timezone.utc)
    result = []

    for symbol in SUBSCRIBED_SYMBOLS:
        info = assets.get(symbol) or {}
        current_payout = payout_percent(info.get("payout"))
        if not info.get("is_available") or current_payout < PAYOUT_MIN:
            # Keep the stream subscription, but never signal on a pair that
            # has become unavailable or dropped below the payout threshold.
            continue

        ticks = client.get_realtime_ticks(symbol, limit=500) or []
        ticks = sorted(ticks, key=lambda item: float(item[0]))
        latest = ticks[-1] if ticks else None

        for tick_time, tick_price in ticks:
            ts, price = float(tick_time), float(tick_price)
            tick_key = (ts, price)
            if tick_key in seen_tick_set[symbol]:
                continue
            order = seen_tick_order[symbol]
            if len(order) == order.maxlen:
                seen_tick_set[symbol].discard(order[0])
            order.append(tick_key)
            seen_tick_set[symbol].add(tick_key)
            add_tick(history, forming, symbol, ts, price, 60)
            add_tick(history, forming, symbol, ts, price, 3600)

        c1m = current_candles(history, forming, symbol, 60)
        c1h = current_candles(history, forming, symbol, 3600)
        k1m = stochastic_k(c1m, 10)
        k1h = stochastic_k(c1h, 10)
        d1m = stochastic_d(c1m, 10, 5)
        d1h = stochastic_d(c1h, 10, 5)

        tick_time_native = float(latest[0]) if latest else None
        tick_time_utc = native_to_utc_timestamp(tick_time_native, native_utc_offset)
        tick_price_value = float(latest[1]) if latest else None
        # updateStream timestamps are server-native (often UTC+2), while
        # get_server_timestamp() is UTC. Compare in the same clock domain.
        tick_fresh = tick_is_fresh(server_now_native, tick_time_native, 15)
        if tick_fresh:
            state = strategies[symbol].evaluate(display_pair(symbol), k1h, k1m, now)
        else:
            state = {"state": "stale_or_missing_tick", "signal": False}
            # Never deliver an old confirmation after its quote has gone stale.
            for event_id, event in list(pending_notifications.items()):
                if event["symbol"] == symbol:
                    pending_notifications.pop(event_id, None)

        # Keep each confirmed event available until the app acknowledges it.
        if state.get("signal") and not any(
            event["symbol"] == symbol for event in list(pending_notifications.values())
        ):
            event_id = uuid.uuid4().hex
            pending_notifications[event_id] = {
                "symbol": symbol,
                "pair": display_pair(symbol),
                "created_at": now.timestamp(),
            }
        for event_id, event in list(pending_notifications.items()):
            if now.timestamp() - event["created_at"] > 300:
                pending_notifications.pop(event_id, None)
        pending_event = next(
            ((event_id, event) for event_id, event in list(pending_notifications.items())
             if tick_fresh and event["symbol"] == symbol),
            None,
        )
        if pending_event is not None:
            event_id, event = pending_event
            state = {
                **state,
                "signal": True,
                "notification": event["pair"],
                "notification_event_id": event_id,
            }

        result.append({
            "symbol": symbol,
            "name": info.get("name"),
            "available": bool(info.get("is_available")),
            "payout": current_payout,
            "tick": ({"time": tick_time_utc, "price": tick_price_value} if latest else None),
            "stochastic": {
                "one_hour_k": k1h, "one_minute_k": k1m,
                "one_hour_d": d1h, "one_minute_d": d1m,
            },
            "strategy": state,
            "history_ready": len(c1h) >= 14 and len(c1m) >= 14,
            "tick_fresh": tick_fresh,
        })

    snapshot = {
        "source": "Pocket Option OTC WebSocket",
        "read_only": True,
        "observed_at_utc": now.isoformat(),
        "scanner": "running",
        "subscription_capacity": SUBSCRIPTION_CAPACITY,
        "utilization_ratio": UTILIZATION_RATIO,
        "target_subscriptions": TARGET_SUBSCRIPTIONS,
        "subscribed_count": len(SUBSCRIBED_SYMBOLS),
        "instruments": result,
    }
    latest_snapshot = snapshot
    last_scan_utc = now.isoformat()
    scanner_error = None
    return snapshot


async def scanner_loop() -> None:
    """Keep processing ticks even when no phone is currently requesting /v1/market."""
    global latest_snapshot, scanner_error
    while True:
        try:
            await asyncio.to_thread(collect_market_snapshot)
        except asyncio.CancelledError:
            raise
        except Exception as exc:
            # Fail closed: never keep serving a snapshot after a scanner error.
            latest_snapshot = None
            scanner_error = type(exc).__name__
        await asyncio.sleep(1)


@asynccontextmanager
async def lifespan(app: FastAPI):
    global client, latest_snapshot
    if not BRIDGE_TOKEN:
        raise RuntimeError("Set BRIDGE_TOKEN as a private environment secret.")

    # Allow the free bridge service to deploy before the user has safely
    # configured their private Pocket Option session secret in Render.
    # No market feed or signals are started in this mode.
    if not SSID:
        latest_snapshot = None
        yield
        return

    client = PocketOption(SSID)
    ok, error = client.connect()
    if not ok:
        client = None
        raise RuntimeError(f"Pocket Option connection failed: {error}")

    deadline = time.time() + 30
    while time.time() < deadline and not (client.check_connect() and client.is_time_synced()):
        time.sleep(0.25)
    if not (client.check_connect() and client.is_time_synced()):
        client.disconnect_websocket()
        client = None
        raise RuntimeError("WebSocket connected but server time did not synchronize.")

    global SYMBOLS, SUBSCRIBED_SYMBOLS
    assets = {}
    asset_deadline = time.time() + 30
    while time.time() < asset_deadline:
        assets = client.get_assets() or {}
        if assets:
            break
        time.sleep(0.25)

    eligible = []
    for symbol, info in assets.items():
        if not symbol.lower().endswith("_otc") or not info.get("is_available"):
            continue
        payout = payout_percent(info.get("payout"))
        if payout >= PAYOUT_MIN:
            eligible.append((symbol, payout))

    # This is a configurable safety ceiling, not a verified broker maximum.
    eligible.sort(key=lambda item: item[1], reverse=True)
    SYMBOLS = [symbol for symbol, _ in eligible]
    candidates = SYMBOLS[:TARGET_SUBSCRIPTIONS]
    subscribed_symbols = []
    for symbol in candidates:
        try:
            if client.subscribe(symbol, period=60):
                subscribed_symbols.append(symbol)
        except Exception:
            continue

    SUBSCRIBED_SYMBOLS = subscribed_symbols
    subscribed_count = len(subscribed_symbols)

    for symbol in subscribed_symbols:
        tick_deadline = time.time() + 8
        while time.time() < tick_deadline and not client.get_realtime_ticks(symbol, limit=1):
            time.sleep(0.1)

    for symbol in subscribed_symbols:
        server_now_native = float(client.api.time_sync.get_server_native_time())
        for period in (60, 3600):
            try:
                candles = client.get_historical_candles(symbol, period, offset=9000) or []
                rows = [
                    {
                        "time": int(c["time"]), "open": float(c["open"]),
                        "high": float(c["high"]), "low": float(c["low"]),
                        "close": float(c["close"]),
                    }
                    for c in candles
                    if all(k in c for k in ("time", "open", "high", "low", "close"))
                ]
                rows.sort(key=lambda candle: candle["time"])
                current_bucket = int(server_now_native // period) * period
                if rows and rows[-1]["time"] >= current_bucket:
                    forming[(symbol, period)] = rows.pop()
                history[(symbol, period)] = rows[-80:]
            except Exception:
                history[(symbol, period)] = []

    if subscribed_count == 0:
        raise RuntimeError("No configured OTC pair is currently available from the broker.")

    scanner_task = asyncio.create_task(scanner_loop())
    try:
        yield
    finally:
        scanner_task.cancel()
        try:
            await scanner_task
        except asyncio.CancelledError:
            pass
        if client:
            client.disconnect_websocket()
            client = None
        latest_snapshot = None

app = FastAPI(title="BILLIONAIRE Read-only OTC Bridge", lifespan=lifespan)


@app.get("/health")
def health(authorization: str | None = Header(default=None)):
    authorize(authorization)
    return {
        "configured": bool(SSID),
        "status": "waiting_for_private_ssid" if not SSID else "connecting_or_scanning",
        "connected": bool(client and client.check_connect()),
        "time_synced": bool(client and client.is_time_synced()),
        "scanner_running": latest_snapshot is not None,
        "last_scan_utc": last_scan_utc,
        "scanner_error": scanner_error,
        "payout_min": PAYOUT_MIN,
        "subscription_capacity": SUBSCRIPTION_CAPACITY,
        "utilization_ratio": UTILIZATION_RATIO,
        "target_subscriptions": TARGET_SUBSCRIPTIONS,
        "eligible_otc_count": len(SYMBOLS),
        "subscribed_count": len(SUBSCRIBED_SYMBOLS),
        "read_only": True,
    }


@app.get("/v1/market")
def market(authorization: str | None = Header(default=None)) -> dict[str, Any]:
    authorize(authorization)
    if not client or not client.check_connect() or not client.is_time_synced():
        raise HTTPException(status_code=503, detail="Market feed unavailable")
    if latest_snapshot is None:
        raise HTTPException(status_code=503, detail="Scanner is starting or waiting for market data")
    return latest_snapshot


@app.post("/v1/notifications/{event_id}/ack")
def acknowledge_notification(event_id: str, authorization: str | None = Header(default=None)):
    authorize(authorization)
    acknowledged = pending_notifications.pop(event_id, None) is not None
    if acknowledged and latest_snapshot is not None:
        for instrument in latest_snapshot.get("instruments", []):
            state = instrument.get("strategy", {})
            if state.get("notification_event_id") == event_id:
                state["signal"] = False
                state.pop("notification", None)
                state.pop("notification_event_id", None)
    return {"acknowledged": acknowledged}


# Deliberately no buy/order endpoints.
