#!/usr/bin/env bash
# ينسخ المصمم (designer/) لمكانين: صفحة الويب (web/designer) وأبلكيشنات فلاتر (smartnode_app_v2 و v3)
# شغّله بعد أي تعديل في designer/ أو لما تضيف صور في designer/photos
set -euo pipefail
cd "$(dirname "$0")/.."
for dst in web/designer smartnode_app_v2/assets/designer smartnode_app_v3/assets/designer smartnode_app_v4/assets/designer smartnode_app_v5/assets/designer smartnode_app_v6/assets/designer smartnode_app_v7/assets/designer smartnode_app_v8/assets/designer smartnode_app_v9/assets/designer; do
  rm -rf "$dst"; mkdir -p "$dst"
  cp -r designer/. "$dst/"
done
echo "designer copied to web/designer and smartnode_app_v2/assets/designer"
