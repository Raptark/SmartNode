#!/usr/bin/env bash
# يبني النسختين ويحط ملفات .bin جاهزة لصفحة الحرق في flasher/firmware/
# المطلوب: PlatformIO (pip install platformio)
set -euo pipefail
cd "$(dirname "$0")/.."

python3 scripts/embed_webui.py
pio run -e esp32dev -e esp8266 -e esp01

OUT=web/flash/firmware
mkdir -p "$OUT"
B32=.pio/build/esp32dev
BOOT_APP0=$(find ~/.platformio/packages/framework-arduinoespressif32 -name boot_app0.bin | head -n1)
ESPTOOL=$(find ~/.platformio/packages/tool-esptoolpy -name esptool.py 2>/dev/null | head -n1 || true)
if [ -n "$ESPTOOL" ]; then ESP=(python3 "$ESPTOOL"); else pip install -q "esptool<5"; ESP=(python3 -m esptool); fi

# ESP32: نجمع bootloader + partitions + boot_app0 + firmware في ملف واحد يبدأ من 0
"${ESP[@]}" --chip esp32 merge_bin -o "$OUT/smartnode-esp32.bin" \
  0x1000 "$B32/bootloader.bin" \
  0x8000 "$B32/partitions.bin" \
  0xe000 "$BOOT_APP0" \
  0x10000 "$B32/firmware.bin"

# ESP8266: ملف واحد أصلاً
cp .pio/build/esp8266/firmware.bin "$OUT/smartnode-esp8266.bin"
cp .pio/build/esp01/firmware.bin "$OUT/smartnode-esp01.bin"

# ملفات التحديث من صفحة الجهاز (OTA)
cp "$B32/firmware.bin" "$OUT/ota-esp32.bin"
cp .pio/build/esp8266/firmware.bin "$OUT/ota-esp8266.bin"

# البوابة (DoorKit): البوردة الأساسية بنسختين + القارئ البعيد
pio run -d gate -e gate -e gate_cable
pio run -d gate_reader -e reader
cp gate/.pio/build/gate/firmware.bin "$OUT/gate.bin"
cp gate/.pio/build/gate_cable/firmware.bin "$OUT/gate-cable.bin"
cp gate_reader/.pio/build/reader/firmware.bin "$OUT/gate-reader.bin"

echo "Done. ارفع فولدر web/ على GitHub Pages: الابلكيشن على الرابط الرئيسي وصفحة الحرق على /flash"
