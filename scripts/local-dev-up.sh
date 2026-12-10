#!/usr/bin/env sh
set -eu

# Local stack only. The credentials in docker-compose.yml are dev placeholders; never reuse them in AWS.
echo "Starting ShipGate local stack (app + postgres + prometheus + grafana)..."
docker compose up --build --detach

echo ""
echo "App:        http://localhost:8000/docs"
echo "Prometheus: http://localhost:9090"
echo "Grafana:    http://localhost:3000  (login: admin / admin)"
