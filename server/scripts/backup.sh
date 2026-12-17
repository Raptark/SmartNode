#!/usr/bin/env bash
# نسخة احتياطية للإعدادات وقواعد البيانات (من غير الأفلام والصور وتسجيلات الكاميرات)
# الاستخدام: sudo ./scripts/backup.sh [فولدر النسخ، مثلاً هارد خارجي]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-./backups}"; mkdir -p "$OUT"
F="$OUT/smarthome-$(date +%Y%m%d-%H%M).tar.gz"
ARGS=(); while read -r p; do [[ -n "$p" ]] && ARGS+=(--profile "$p"); done < .profiles
docker compose "${ARGS[@]}" stop
tar czf "$F" --exclude='./media' --exclude='./backups' --exclude='./immich/library' --exclude='./data/jellyfin/cache' .
docker compose "${ARGS[@]}" start
ls -t "$OUT"/smarthome-*.tar.gz | tail -n +8 | xargs -r rm   # بيسيب آخر 7 نسخ
echo "✔ $F"
