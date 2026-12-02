"""Read-only Pocket Option OTC bridge. Never exposes order/trading methods."""
import os
import time
from contextlib import asynccontextmanager
from typing import Any

from fastapi import FastAPI, Header, HTTPException
from pocketoptionapi import PocketOption

SSID = os.environ.get("PO_SSID", "").strip()
BRIDGE_TOKEN = os.environ.get("BRIDGE_TOKEN", "").strip()
SYMBOLS = [s.strip() for s in os.environ.get("OTC_SYMBOLS", "EURUSD_otc,GBPUSD_otc,USDJPY_otc").split(",") if s.strip()][:5]
client: PocketOption | None = None

@asynccontextmanager
async def lifespan(app: FastAPI):
    global client
    if not SSID or not BRIDGE_TOKEN:
        raise RuntimeError("Set PO_SSID and BRIDGE_TOKEN as environment secrets; never put them in source code.")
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
    assets = client.get_assets() or {}
    for symbol in SYMBOLS:
        info = assets.get(symbol)
        if not symbol.lower().endswith("_otc") or not info or not info.get("is_available"):
            continue
        client.subscribe(symbol, period=60)
    yield
    if client:
        client.disconnect_websocket()
        client = None

app = FastAPI(title="BILLIONAIRE Read-only OTC Bridge", lifespan=lifespan)

def authorize(authorization: str | None) -> None:
    if not BRIDGE_TOKEN or authorization != f"Bearer {BRIDGE_TOKEN}":
        raise HTTPException(status_code=401, detail="Unauthorized")

@app.get("/health")
def health(authorization: str | None = Header(default=None)):
    authorize(authorization)
    return {"connected": bool(client and client.check_connect()), "time_synced": bool(client and client.is_time_synced())}

@app.get("/v1/market")
def market(authorization: str | None = Header(default=None)) -> dict[str, Any]:
    authorize(authorization)
    if not client or not client.check_connect() or not client.is_time_synced():
        raise HTTPException(status_code=503, detail="Market feed unavailable")
    assets = client.get_assets() or {}
    result = []
    for symbol in SYMBOLS:
        if not symbol.lower().endswith("_otc"):
            continue
        info = assets.get(symbol)
        if not info or not info.get("is_available"):
            continue
        ticks = client.get_realtime_ticks(symbol, limit=1) or []
        last_tick = ticks[-1] if ticks else None
        result.append({"symbol": symbol, "name": info.get("name"), "payout": info.get("payout"), "available": bool(info.get("is_available")), "tick": ({"time": last_tick[0], "price": last_tick[1]} if last_tick else None)})
    return {"source": "Pocket Option OTC WebSocket", "read_only": True, "instruments": result}

# Deliberately no buy/order endpoints. Do not add trade execution to this bridge.
