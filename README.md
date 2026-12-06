# teashop-infra

Local Apache Pulsar for the teashop demo: Pulsar standalone, plus a one-shot
setup job that creates the tenant, namespace and topics.

| Proto package | Topic |
|---|---|
| `teashop.orders.v1` | `persistent://teashop/orders/events-v1` |
| `teashop.orders.v2` | `persistent://teashop/orders/events-v2` |

The namespace keeps messages for 1 day / 100 MB, so clients that connect late
still see recent events.

## Setup

```bash
brew install lefthook shellcheck
lefthook install
```

## Run

```bash
docker compose up -d
```

`pulsar` becomes healthy after ~20 s; `setup` then runs `setup.sh` and exits.
Podman works too (`podman compose up -d`).

| Port | What |
|---|---|
| 6650 | Pulsar binary protocol (`pulsar://localhost:6650`) for Java and Python |
| 8080 | Admin REST API and WebSocket API for the browser UIs |

`setup.sh` is idempotent and can also run from the host:
`PULSAR_ADMIN_URL=http://localhost:8080 ./setup.sh`.

## WebSocket API (browser UIs)

Enabled by default in standalone mode (`webSocketServiceEnabled=true` in
`conf/standalone.conf`). Payloads are base64 in JSON frames. The UIs should use
the **reader** endpoint, which leaves no durable subscription behind (a stale
UI subscription would block the v1 sunset check in phase 6):

```
ws://localhost:8080/ws/v2/reader/persistent/teashop/orders/events-v1?messageId=earliest
```

The smoke test publishes and reads back one message on a scratch topic:

```bash
uv run scripts/ws-smoke.py
```

## Stop

```bash
docker compose down      # keep data
docker compose down -v   # delete data
```
