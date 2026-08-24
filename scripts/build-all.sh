#!/bin/bash
# Build components using the shared tag-resolution policy (common/image-tag.sh).
# Usage:
#   scripts/build-all.sh                  # all 6
#   scripts/build-all.sh auth-service     # single component
# Env:
#   ALIAS_LATEST=1   additionally tag each image :latest (local convenience only)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=/dev/null
source "$ROOT/common/image-tag.sh"

targets="${*:-api-gateway auth-service product-service payment-service notification-service web-ui}"
for name in $targets; do
  if   [ -d "$ROOT/backend/$name" ];  then dir="$ROOT/backend/$name"
  elif [ -d "$ROOT/frontend/$name" ]; then dir="$ROOT/frontend/$name"
  else echo "unknown component: $name"; exit 1; fi

  TAG=$(resolve_tag "$dir")            # local run: no git tag/sha -> VERSION or latest
  echo "===== BUILD robot-shop/$name:$TAG ====="
  docker build -t "robot-shop/$name:$TAG" "$dir" \
    && echo "OK   robot-shop/$name:$TAG" \
    || { echo "FAIL $name"; exit 1; }

  if [ "${ALIAS_LATEST:-0}" == "1" ] && [ "$TAG" != "latest" ]; then
    docker tag "robot-shop/$name:$TAG" "robot-shop/$name:latest"
    echo "alias robot-shop/$name:latest -> $TAG"
  fi
done
echo "===== ALL DONE ====="
