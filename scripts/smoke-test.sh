#!/usr/bin/env bash
# Smoke test HTTP contra un contenedor ya levantado.
# Uso: ./scripts/smoke-test.sh [base-url]
set -euo pipefail

BASE_URL="${1:-http://localhost:8080}"
MAX_ATTEMPTS="${MAX_ATTEMPTS:-30}"
SLEEP_SECONDS="${SLEEP_SECONDS:-2}"

fail() {
  echo "SMOKE TEST FAILED: $*" >&2
  exit 1
}

echo "Smoke test contra ${BASE_URL}"

healthy=""
for ((i = 1; i <= MAX_ATTEMPTS; i++)); do
  if curl -fsS --max-time 5 "${BASE_URL}/healthz" >/dev/null 2>&1; then
    healthy="yes"
    echo "healthz respondió OK tras ${i} intento(s)"
    break
  fi
  sleep "${SLEEP_SECONDS}"
done
[[ -n "${healthy}" ]] || fail "/healthz no respondió tras ${MAX_ATTEMPTS} intentos"

HEALTH_BODY="$(curl -fsS --max-time 5 "${BASE_URL}/healthz")"
[[ "${HEALTH_BODY}" == *ok* ]] || fail "healthz devolvió '${HEALTH_BODY}'"

INDEX_HTML="$(curl -fsS --max-time 10 "${BASE_URL}/")"
[[ "${INDEX_HTML}" == *'<div id="root">'* ]] || fail "index.html no contiene <div id=\"root\">"
[[ "${INDEX_HTML}" == *'/assets/'* ]] || fail "index.html no referencia assets compilados"

ASSET_PATH="$(printf '%s' "${INDEX_HTML}" | grep -oE '/assets/[^"]+\.js' | head -n1 || true)"
[[ -n "${ASSET_PATH}" ]] || fail "no se encontró bundle JS en index.html"
ASSET_STATUS="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "${BASE_URL}${ASSET_PATH}")"
[[ "${ASSET_STATUS}" == "200" ]] || fail "bundle ${ASSET_PATH} devolvió ${ASSET_STATUS}"

SPA_STATUS="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "${BASE_URL}/ruta-inexistente")"
[[ "${SPA_STATUS}" == "200" ]] || fail "SPA fallback devolvió ${SPA_STATUS} (se esperaba 200)"

echo "SMOKE TEST PASSED"
echo "  /healthz        -> ok"
echo "  /               -> 200 con #root"
echo "  ${ASSET_PATH} -> 200"
echo "  /ruta-inexistente -> 200 (SPA fallback)"
