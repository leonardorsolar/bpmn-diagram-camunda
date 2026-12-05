#!/usr/bin/env bash
# Inicia uma instância do processo payment-retrieval.
# Uso: ./scripts/start-instance.sh [valor] [item]
set -euo pipefail
CAMUNDA_URL="${CAMUNDA_URL:-http://localhost:8081/engine-rest}"
AMOUNT="${1:-555}"
ITEM="${2:-item-xyz}"
curl -sS -X POST "$CAMUNDA_URL/process-definition/key/payment-retrieval/start" \
  -H "Content-Type: application/json" \
  -d "{\"variables\":{\"amount\":{\"value\":$AMOUNT,\"type\":\"Integer\"},\"item\":{\"value\":\"$ITEM\",\"type\":\"String\"}}}"
echo
