#!/usr/bin/env bash
# Usage: scripts/smoke-test.sh https://short.example.com
# Fails (exit 1) if health, create or redirect don't work.
set -euo pipefail
BASE="${1:?base URL}"

echo "health..."
for i in $(seq 1 20); do
  curl -fsS "$BASE/health" > /dev/null && break
  sleep 6
  [ "$i" = 20 ] && { echo "health check never passed"; exit 1; }
done

echo "create..."
CODE=$(curl -fsS -X POST "$BASE/links" -H 'content-type: application/json' \
  -d '{"url":"https://example.com/smoke-test"}' | python3 -c 'import json,sys; print(json.load(sys.stdin)["code"])')

echo "redirect..."
LOCATION=$(curl -sS -o /dev/null -w '%{redirect_url}' "$BASE/$CODE")
[ "$LOCATION" = "https://example.com/smoke-test" ] || { echo "bad redirect: $LOCATION"; exit 1; }

echo "smoke test passed"
