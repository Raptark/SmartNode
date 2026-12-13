#!/usr/bin/env bash
# ينسخ المصمم (designer/) لمكانين: صفحة الويب (web/designer) وأبلكيشن فلاتر (smartnode_app_v2/assets/designer)
# شغّله بعد أي تعديل في designer/ أو لما تضيف صور في designer/photos
set -euo pipefail
cd "$(dirname "$0")/.."
for dst in web/designer smartnode_app_v2/assets/designer; do
  rm -rf "$dst"; mkdir -p "$dst"
  cp -r designer/. "$dst/"
done
echo "designer copied to web/designer and smartnode_app_v2/assets/designer"
