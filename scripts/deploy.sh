#!/usr/bin/env bash
# Faz o deploy do payment.bpmn no Camunda (equivalente ao botão "Deploy" do Modeler).
set -euo pipefail
CAMUNDA_URL="${CAMUNDA_URL:-http://localhost:8081/engine-rest}"
cd "$(dirname "$0")/.."
curl -sS -X POST "$CAMUNDA_URL/deployment/create" \
  -F deployment-name="Payment Retrieval" \
  -F deploy-changed-only=true \
  -F payment.bpmn=@payment.bpmn
echo
