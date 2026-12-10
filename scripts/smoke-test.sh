#!/usr/bin/env sh
set -eu

: "${TARGET_URL:?TARGET_URL env var must be set, e.g. http://my-alb-dns-name/health}"
MAX_ATTEMPTS=10
SLEEP_SECONDS=6

# "ECS reports stable" and "ALB serves /health" are different claims; only the HTTP check
# matches what users actually hit.
attempt=1
while [ "${attempt}" -le "${MAX_ATTEMPTS}" ]; do
    echo "Smoke test attempt ${attempt}/${MAX_ATTEMPTS}: ${TARGET_URL}"
    # On connection failure curl already prints 000 and the || echo adds another, so status_code
    # reads 000000. Harmless, since only 200 passes.
    status_code=$(curl -s -o /dev/null -w "%{http_code}" "${TARGET_URL}" || echo "000")
    if [ "${status_code}" = "200" ]; then
        echo "Smoke test passed (HTTP 200)."
        exit 0
    fi
    echo "Got HTTP ${status_code}, retrying in ${SLEEP_SECONDS}s..."
    sleep "${SLEEP_SECONDS}"
    attempt=$((attempt + 1))
done

echo "Smoke test FAILED after ${MAX_ATTEMPTS} attempts."
exit 1
