# /// script
# requires-python = ">=3.12"
# dependencies = ["websockets>=15"]
# ///
"""Smoke test for the Pulsar WebSocket API, the path the browser UIs use.

Publishes one message through /ws/v2/producer, reads it back through
/ws/v2/reader (non-durable: leaves no subscription behind) and deletes the
scratch topic. Sends an Origin header like a browser on a Vite dev server.

    uv run scripts/ws-smoke.py [http://localhost:8080]
"""

import asyncio
import base64
import json
import sys
import urllib.request
import uuid

from websockets.asyncio.client import connect

BASE = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8080"
WS = BASE.replace("http", "ws", 1)
TOPIC = "persistent/teashop/orders/ws-smoke"
ORIGIN = "http://localhost:5173"


async def main() -> None:
    payload = f"ws-smoke {uuid.uuid4()}".encode()

    async with connect(f"{WS}/ws/v2/producer/{TOPIC}", origin=ORIGIN) as ws:
        await ws.send(json.dumps({"payload": base64.b64encode(payload).decode()}))
        ack = json.loads(await ws.recv())
        assert ack.get("result") == "ok", ack
        print(f"produced  messageId={ack['messageId']}")

    url = f"{WS}/ws/v2/reader/{TOPIC}?messageId=earliest"
    async with connect(url, origin=ORIGIN) as ws:
        while True:
            msg = json.loads(await asyncio.wait_for(ws.recv(), timeout=10))
            got = base64.b64decode(msg["payload"])
            await ws.send(json.dumps({"messageId": msg["messageId"]}))
            if got == payload:
                print(f"read back {got.decode()!r} (base64 in transit)")
                break

    req = urllib.request.Request(
        f"{BASE}/admin/v2/{TOPIC}?force=true", method="DELETE"
    )
    urllib.request.urlopen(req).close()
    print("deleted scratch topic\nWebSocket API OK")


asyncio.run(main())
