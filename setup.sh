#!/usr/bin/env bash
# Creates the teashop tenant, namespace and topics. Safe to run repeatedly.
#
# Talks to the admin REST API with curl, so it runs both inside the Pulsar
# container (compose service "setup") and on a host (CI, laptop).
#
#   PULSAR_ADMIN_URL  admin endpoint (default http://localhost:8080)
#   PULSAR_CLUSTER    cluster the tenant may use (default "standalone")
set -euo pipefail

ADMIN="${PULSAR_ADMIN_URL:-http://localhost:8080}/admin/v2"
CLUSTER="${PULSAR_CLUSTER:-standalone}"

TENANT=teashop
NAMESPACE=orders
TOPICS=(events-v1 events-v2)

# put <path> [json-body]: PUT, treat 409 (already exists) as success.
put() {
  local path=$1 body=${2:-}
  local args=(-sS -o /dev/null -w '%{http_code}' -X PUT "$ADMIN$path")
  [[ -n $body ]] && args+=(-H 'Content-Type: application/json' -d "$body")
  local code
  code=$(curl "${args[@]}")
  case $code in
    2??) echo "created  $path" ;;
    409) echo "exists   $path" ;;
    *) echo "FAILED   $path (HTTP $code)" >&2; return 1 ;;
  esac
}

put "/tenants/$TENANT" "{\"allowedClusters\":[\"$CLUSTER\"]}"
put "/namespaces/$TENANT/$NAMESPACE"

# Keep messages for a day even without subscriptions, so a UI that connects
# late still sees recent events. Plain POST, idempotent by nature.
curl -fsS -X POST -H 'Content-Type: application/json' \
  -d '{"retentionTimeInMinutes":1440,"retentionSizeInMB":100}' \
  "$ADMIN/namespaces/$TENANT/$NAMESPACE/retention"
echo "set      /namespaces/$TENANT/$NAMESPACE/retention (1d / 100 MB)"

for topic in "${TOPICS[@]}"; do
  put "/persistent/$TENANT/$NAMESPACE/$topic"
done

echo "topics in $TENANT/$NAMESPACE:"
curl -fsS "$ADMIN/persistent/$TENANT/$NAMESPACE"
echo
