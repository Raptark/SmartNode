#!/usr/bin/env bash
# تحديث كل الأبلكيشنات لآخر إصدار (الإعدادات والبيانات زي ما هي)
set -euo pipefail
cd "$(dirname "$0")/.."
ARGS=(); while read -r p; do [[ -n "$p" ]] && ARGS+=(--profile "$p"); done < .profiles
docker compose "${ARGS[@]}" pull
docker compose "${ARGS[@]}" up -d --remove-orphans
[[ -f immich/docker-compose.yml ]] && (cd immich && docker compose pull && docker compose up -d)
docker image prune -f
echo "✔ اتحدّث"
