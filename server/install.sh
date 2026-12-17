#!/usr/bin/env bash
# سيرفر البيت الذكي الكامل لـ SmartNode
# التركيب بأمر واحد على Mini PC، أو كمبيوتر أو لابتوب قديم، أو Raspberry Pi 4 و 5 (Ubuntu / Debian / Raspberry Pi OS 64-bit):
#   curl -fsSL https://raptark.github.io/SmartNode/downloads/install.sh | sudo bash
# أو من جوه الفولدر:  sudo ./install.sh        (--all = كل حاجة من غير أسئلة)
set -euo pipefail

REPO_TAR="https://github.com/Raptark/SmartNode/archive/refs/heads/main.tar.gz"
DEST="/opt/smarthome"
ALL=0; [[ "${1:-}" == "--all" ]] && ALL=1

say()  { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m✔ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m✘ %s\033[0m\n' "$*"; exit 1; }
# الأسئلة بتتقري من الكيبورد حتى لو السكريبت جاي من curl
TTY=/dev/tty; [[ -r $TTY ]] || ALL=1
ask()  { local q="$1" def="$2" a; if (( ALL )); then echo "$def"; return; fi; read -r -p "$q [$def]: " a <"$TTY" || true; echo "${a:-$def}"; }
yes_no() { local a; a=$(ask "$1 (y/n)" "$2"); [[ "$a" =~ ^[yYنأا] ]]; }   # y أو ن (نعم) أو أيوه
rand() { openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c "${1:-20}"; }
setenv() { # setenv KEY VALUE  (في .env)
  if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=${2//|/\\|}|" .env; else echo "$1=$2" >> .env; fi; }
getenv() { grep "^$1=" .env | head -1 | cut -d= -f2-; }

[[ $EUID -eq 0 ]] || die "شغّله بـ sudo"
[[ "$(uname -m)" =~ ^(x86_64|aarch64|arm64)$ ]] || die "محتاج نظام 64-bit. على Raspberry Pi سطّب Raspberry Pi OS (64-bit)، وعلى الكمبيوتر القديم Ubuntu Server (64-bit). الأجهزة 32-bit خالص مش هتنفع."

# ------------------------------------------------------------------ الملفات
SRC="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo /nonexistent)"
if [[ -f "$SRC/docker-compose.yml" ]]; then
  cd "$SRC"
else
  say "بنزّل ملفات السيرفر في $DEST"
  command -v curl >/dev/null || { apt-get update -qq && apt-get install -y -qq curl; }
  mkdir -p "$DEST"; tmp=$(mktemp -d)
  curl -fsSL "$REPO_TAR" | tar xz -C "$tmp"
  cp -rn "$tmp"/SmartNode-main/server/. "$DEST"/; rm -rf "$tmp"
  cd "$DEST"
fi
ok "الفولدر: $(pwd)"

# ------------------------------------------------------------------ Docker
if ! command -v docker >/dev/null; then
  say "بنركّب Docker"
  curl -fsSL https://get.docker.com | sh
fi
docker compose version >/dev/null 2>&1 || die "docker compose مش موجود"
command -v openssl >/dev/null || apt-get install -y -qq openssl
ok "Docker جاهز"

# ------------------------------------------------------------------ الإعدادات (.env)
FIRST=0
if [[ ! -f .env ]]; then
  FIRST=1; cp env.example .env
  ip=$(hostname -I 2>/dev/null | awk '{print $1}')
  setenv SERVER_IP "${ip:-127.0.0.1}"
  setenv MQTT_PASSWORD "$(rand 16)"; setenv ADMIN_PASSWORD "$(rand 14)"
  setenv DB_PASSWORD "$(rand 24)";   setenv APP_SECRET "$(rand 40)"
  chmod 600 .env
fi
if (( FIRST )); then
  say "الإعدادات"
  setenv SERVER_IP     "$(ask 'IP السيرفر على شبكة البيت' "$(getenv SERVER_IP)")"
  setenv MQTT_USER     "$(ask 'يوزر MQTT (هتكتبه في أبلكيشن بيتي والأجهزة)' "$(getenv MQTT_USER)")"
  setenv MQTT_PASSWORD "$(ask 'باسورد MQTT' "$(getenv MQTT_PASSWORD)")"
  setenv ADMIN_PASSWORD "$(ask 'باسورد الأدمن للأبلكيشنات (Paperless و Nextcloud)' "$(getenv ADMIN_PASSWORD)")"
fi
set -a; . ./.env; set +a

# ------------------------------------------------------------------ الجهاز: يشيل إيه؟
say "بنشوف الجهاز"
RAM_GB=$(awk '/MemTotal/ {printf "%d", ($2/1024/1024)+0.5}' /proc/meminfo)
CORES=$(nproc 2>/dev/null || echo 1)
MODEL=$( { tr -d '\0' < /proc/device-tree/model; } 2>/dev/null || true)
ROOTDEV=$(findmnt -no SOURCE / 2>/dev/null | sed 's#/dev/##; s#[0-9]*$##; s#p$##')
ROT=$(cat /sys/block/$ROOTDEV/queue/rotational 2>/dev/null || echo 0)
LAPTOP=0; ls /sys/class/power_supply/BAT* >/dev/null 2>&1 && LAPTOP=1
echo "الرام: ${RAM_GB} جيجا · الأنوية: ${CORES}${MODEL:+ · $MODEL}"
# الافتراضي على قد الجهاز: الكاميرات والصور تقال
DEF_APPS=y; DEF_CAM=y; DEF_IMMICH=y
if (( RAM_GB < 4 )); then
  warn "الرام أقل من 4 جيجا: هنشغّل الأساسي و Zigbee بس. الأبلكيشنات والكاميرات والصور هتبقى تقيلة."
  DEF_APPS=n; DEF_CAM=n; DEF_IMMICH=n
elif (( RAM_GB < 8 )); then
  warn "الرام ${RAM_GB} جيجا: الأساسي والأبلكيشنات الخفيفة تمام، والكاميرات والصور الافتراضي ليهم لأ."
  DEF_CAM=n; DEF_IMMICH=n
elif (( RAM_GB < 12 || CORES < 4 )); then
  DEF_CAM=n
fi
[[ "$ROT" == "1" ]] && warn "السيستم على هارد عادي (مش SSD): هيشتغل، بس أبطأ. لو تقدر ركّب SSD حتى لو صغير."
[[ "$ROOTDEV" == mmcblk* ]] && warn "السيستم على كارت ميموري: الكارت بيبوظ من كتر الكتابة مع الوقت. الأحسن SSD بوصلة USB، واعمل نسخة احتياطية (scripts/backup.sh)."
if (( LAPTOP )); then
  say "ده لابتوب"
  echo "بطاريته بتشتغل كأنها UPS لما الكهربا تقطع. بس لازم قفل الغطا مايعملش Sleep."
  if yes_no "أخلّي قفل الغطا والخمول مايوقفوش الجهاز؟" y; then
    mkdir -p /etc/systemd/logind.conf.d
    printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\nHandleLidSwitchDocked=ignore\nIdleAction=ignore\n' > /etc/systemd/logind.conf.d/smarthome-lid.conf
    systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target >/dev/null 2>&1 || true
    systemctl restart systemd-logind 2>/dev/null || true
    ok "تمام: اقفل الغطا عادي والسيرفر هيفضل شغال"
  fi
fi

# ------------------------------------------------------------------ المستويات
say "هتشغّل إيه؟ (المستوى 3 = كله)"
PROFILES=(core)
yes_no "Zigbee2MQTT (محتاج دونجل Zigbee متوصل)" y && PROFILES+=(zigbee)
yes_no "ESPresense (مين في أنهي أوضة)" y && PROFILES+=(presence)
yes_no "Frigate (كاميرات مراقبة بذكاء اصطناعي)" $DEF_CAM && PROFILES+=(cameras)
yes_no "أبلكيشنات الحياة اليومية (AdGuard، باسوردات، أفلام، أوراق، مطبخ، مصروف، ملفات، n8n، ntfy)" $DEF_APPS && PROFILES+=(apps)
IMMICH=0; yes_no "Immich (صور العيلة بدل Google Photos)" $DEF_IMMICH && IMMICH=1
if yes_no "Tailscale (توصل لكل ده من بره البيت)" y; then
  [[ -z "${TS_AUTHKEY:-}" ]] && setenv TS_AUTHKEY "$(ask 'مفتاح Tailscale (من login.tailscale.com/admin/settings/keys، سيبه فاضي لو مش دلوقتي)' '')"
  set -a; . ./.env; set +a
  [[ -n "${TS_AUTHKEY:-}" ]] && PROFILES+=(remote) || warn "Tailscale اتأجل: حط TS_AUTHKEY في .env وشغّل install.sh تاني"
fi
if (( ! ALL )) && [[ -z "${CLOUD_MQTT_HOST:-}" ]] && yes_no "تربط السيرفر بسيرفر MQTT على النت (عشان أبلكيشن بيتي يشتغل من بره)" n; then
  setenv CLOUD_MQTT_HOST "$(ask 'عنوان سيرفر النت (مثال xxxx.s1.eu.hivemq.cloud)' '')"
  setenv CLOUD_MQTT_PORT "$(ask 'البورت' 8883)"
  setenv CLOUD_MQTT_USER "$(ask 'اليوزر' '')"
  setenv CLOUD_MQTT_PASSWORD "$(ask 'الباسورد' '')"
  set -a; . ./.env; set +a
fi

mkdir -p data media/movies media/series media/frigate

# ------------------------------------------------------------------ Mosquitto
say "Mosquitto"
docker run --rm -v "$(pwd)/mosquitto/config:/mosquitto/config" eclipse-mosquitto:2 \
  sh -c "rm -f /mosquitto/config/passwd && touch /mosquitto/config/passwd && mosquitto_passwd -b /mosquitto/config/passwd '$MQTT_USER' '$MQTT_PASSWORD' && chown mosquitto:mosquitto /mosquitto/config/passwd && chmod 0700 /mosquitto/config/passwd"
rm -f mosquitto/config/conf.d/bridge.conf
if [[ -n "${CLOUD_MQTT_HOST:-}" ]]; then
  sed -e "s|\${CLOUD_MQTT_HOST}|$CLOUD_MQTT_HOST|" -e "s|\${CLOUD_MQTT_PORT}|${CLOUD_MQTT_PORT:-8883}|" \
      -e "s|\${CLOUD_MQTT_USER}|$CLOUD_MQTT_USER|" -e "s|\${CLOUD_MQTT_PASSWORD}|$CLOUD_MQTT_PASSWORD|" \
      mosquitto/bridge.conf.template > mosquitto/config/conf.d/bridge.conf
  chmod 600 mosquitto/config/conf.d/bridge.conf
  ok "الربط بـ $CLOUD_MQTT_HOST"
fi

# ------------------------------------------------------------------ ESPresense
if [[ ! -f espresense/config.yaml ]]; then
  sed -e "s|__MQTT_USER__|$MQTT_USER|" -e "s|__MQTT_PASSWORD__|$MQTT_PASSWORD|" espresense/config.yaml.template > espresense/config.yaml
fi

# ------------------------------------------------------------------ Zigbee
if [[ " ${PROFILES[*]} " == *" zigbee "* ]]; then
  dev=$(ls /dev/serial/by-id/* 2>/dev/null | head -1 || true)
  if [[ -n "$dev" ]]; then
    setenv ZIGBEE_DEVICE "$dev"
    [[ "$dev" == *EFR32* || "$dev" == *ZBDongle-E* || "$dev" == *SkyConnect* ]] && setenv ZIGBEE_ADAPTER ember
    ok "دونجل Zigbee: $dev"
  else
    warn "مفيش دونجل Zigbee متوصل، فـ Zigbee2MQTT مش هيشتغل دلوقتي. وصّله وشغّل install.sh تاني."
    PROFILES=("${PROFILES[@]/zigbee}")
  fi
  [[ -f zigbee2mqtt/configuration.yaml ]] || cat > zigbee2mqtt/configuration.yaml <<'EOF'
homeassistant:
  enabled: true
frontend:
  enabled: true
  port: 8080
mqtt:
  base_topic: zigbee2mqtt
serial:
  port: /dev/zigbee
advanced:
  network_key: GENERATE
  pan_id: GENERATE
  ext_pan_id: GENERATE
EOF
fi

# ------------------------------------------------------------------ AdGuard و بورت 53
if [[ " ${PROFILES[*]} " == *" apps "* ]] && systemctl is-active --quiet systemd-resolved 2>/dev/null \
   && ss -lunp 2>/dev/null | grep -q '127.0.0.53:53'; then
  say "بنفضّي بورت 53 عشان AdGuard"
  mkdir -p /etc/systemd/resolved.conf.d
  printf '[Resolve]\nDNS=1.1.1.1\nDNSStubListener=no\n' > /etc/systemd/resolved.conf.d/adguard.conf
  ln -sf /run/systemd/resolve/resolv.conf /etc/resolv.conf
  systemctl restart systemd-resolved
fi

# ------------------------------------------------------------------ التشغيل
set -a; . ./.env; set +a
ARGS=(); for p in "${PROFILES[@]}"; do [[ -n "$p" ]] && ARGS+=(--profile "$p"); done
printf '%s\n' "${PROFILES[@]}" | grep -v '^$' > .profiles
say "بنشغّل: ${PROFILES[*]}"
docker compose "${ARGS[@]}" pull
docker compose "${ARGS[@]}" up -d --remove-orphans

if (( IMMICH )); then
  say "Immich"
  mkdir -p immich && cd immich
  if [[ ! -f docker-compose.yml ]]; then
    curl -fsSL -o docker-compose.yml https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml
    curl -fsSL -o .env https://github.com/immich-app/immich/releases/latest/download/example.env
    sed -i -e "s|^UPLOAD_LOCATION=.*|UPLOAD_LOCATION=../media/photos|" \
           -e "s|^DB_PASSWORD=.*|DB_PASSWORD=$(rand 24)|" \
           -e "s|^# TZ=.*|TZ=${TZ:-Africa/Cairo}|" .env
  fi
  docker compose up -d
  cd ..
fi

# ------------------------------------------------------------------ الملخص
IP="$SERVER_IP"
has() { [[ " ${PROFILES[*]} " == *" $1 "* ]]; }
say "خلصنا"
cat <<EOF
صفحة البداية (فيها كل حاجة):  http://$IP

أجهزة SmartNode والبوابة وأبلكيشن بيتي (جوه البيت):
  السيرفر:   $IP      البورت: 1883      TLS: لأ
  اليوزر:    $MQTT_USER
  الباسورد:  $MQTT_PASSWORD
  (نسخة الويب: WebSocket على البورت 9001)

Home Assistant:  http://$IP:8123
  أول مرة: اعمل حساب، وبعدين الإعدادات ← الأجهزة والخدمات ← أضف MQTT:
  السيرفر 127.0.0.1، البورت 1883، ونفس اليوزر والباسورد اللي فوق.
EOF
has zigbee   && echo "Zigbee2MQTT:     http://$IP:8080"
has presence && echo "ESPresense:      http://$IP:8267"
has cameras  && echo "Frigate:         https://$IP:8971  (الباسورد الأول في: docker logs frigate | grep -i password)"
has apps     && cat <<EOF
AdGuard Home:    http://$IP:3000 (أول إعداد) ← وبعدين خلي الراوتر يستخدم $IP كـ DNS
Vaultwarden:     http://$IP:8222   Jellyfin: http://$IP:8096   Paperless: http://$IP:8000
Mealie:          http://$IP:9925   Grocy: http://$IP:9283 (admin/admin)   Actual: http://$IP:5006
n8n:             http://$IP:5678   Nextcloud: http://$IP:8081   ntfy: http://$IP:8090
  يوزر Paperless و Nextcloud: ${ADMIN_USER:-admin} / $ADMIN_PASSWORD
EOF
(( IMMICH )) && echo "Immich:          http://$IP:2283"
has remote   && echo "Tailscale:       نزّل Tailscale على الموبايل، وادخل على كل ده باسم smarthome من أي مكان"
echo
echo "الباسوردات كلها محفوظة في $(pwd)/.env  — للتحديث: sudo ./scripts/update.sh   للنسخة الاحتياطية: sudo ./scripts/backup.sh"
exit 0
