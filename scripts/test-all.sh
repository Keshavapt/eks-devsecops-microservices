#!/bin/bash
# Runtime validation: boot each image with its VERSION tag, verify health strings.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

declare -A PORT_PATH=(
  [api-gateway]=8080:/api/gateway/health
  [notification-service]=8081:/api/notifications/health
  [product-service]=8082:/api/products/health
  [payment-service]=8083:/api/payments/health
  [auth-service]=8084:/api/auth/health
)
declare -A EXPECT=(
  [api-gateway]="Gateway is OK"
  [notification-service]="notification-service is OK"
  [product-service]="product-service is OK"
  [payment-service]="payment-service is OK"
  [auth-service]="auth-service is OK"
)

for svc in api-gateway notification-service product-service payment-service auth-service; do
  ver=$(cat "$ROOT/backend/$svc/VERSION")
  port="${PORT_PATH[$svc]%%:*}"
  docker rm -f "chk-$svc" >/dev/null 2>&1 || true
  docker run -d --name "chk-$svc" -p "$port:$port" "robot-shop/$svc:$ver" >/dev/null
  echo "started $svc:$ver on $port"
done

echo 'waiting for Spring Boot services to boot...'
sleep 15
fail=0
for svc in "${!PORT_PATH[@]}"; do
  IFS=: read -r port path <<<"${PORT_PATH[$svc]}"
  resp=$(curl -s -m 5 "http://localhost:$port$path")
  if [ "$resp" == "${EXPECT[$svc]}" ]; then
    echo "PASS $svc -> $resp"
  else
    echo "FAIL $svc -> got: '${resp:-<none>}' expected: '${EXPECT[$svc]}'"; fail=1
  fi
done

for svc in "${!PORT_PATH[@]}"; do docker rm -f "chk-$svc" >/dev/null; done
[ $fail -eq 0 ] && echo 'ALL GREEN ✓' || exit 1
