# سيرفر البيت الذكي الكامل (المستوى 3)

جهاز واحد في البيت شغّال 24 ساعة، عليه كل حاجة: Home Assistant، وسيرفر MQTT لأجهزة SmartNode، وحساسات Zigbee، وكاميرات Frigate، و ESPresense، وأبلكيشنات الحياة اليومية. وفيه صفحة بداية واحدة بتوديك لكل حاجة.

## هتحتاج

| الحاجة | الأنسب | ملاحظات |
| --- | --- | --- |
| الجهاز | Mini PC بمعالج Intel N100 و 16 جيجا رام و SSD 512 | Raspberry Pi 5 بـ 8 جيجا يشيل المستوى 2 والأبلكيشنات، بس Frigate و Immich هيبقوا تقال عليه |
| النظام | Ubuntu Server 24.04 أو Debian 12 أو Raspberry Pi OS 64-bit | |
| Zigbee | Sonoff ZBDongle-P أو ZBDongle-E | وصّله بكابل USB تمديد بعيد عن الجهاز |
| الكاميرات | أي كاميرا IP بتدعم RTSP | Google Coral USB بيخلّي Frigate أخف بكتير |
| هارد | هارد كبير للأفلام والصور وتسجيلات الكاميرات | حط مكانه في MEDIA_DIR جوه .env |

**ينفع جهاز قديم:** أي كمبيوتر أو لابتوب قديم 64-bit، أو Raspberry Pi 4 أو 5. السكريبت بيشوف الرام والهارد ويقترح تشغّل إيه، ولو لابتوب بيخلّي قفل الغطا مايوقفوش.

| الرام | يشيل إيه |
| --- | --- |
| أقل من 4 جيجا | الأساسي: Home Assistant، سيرفر MQTT، Zigbee |
| 4 لـ 8 جيجا | الأساسي + أغلب الأبلكيشنات اليومية |
| 8 جيجا وأكتر | كله، ومعاه الكاميرات والصور |

- التسطيب بيمسح الهارد: انقل ملفاتك الأول.
- في الـ BIOS خلي "Restore on AC Power Loss" على Power On.
- SSD بدل الهارد العادي، وعلى Raspberry بدل كارت الميموري.

خلي الراوتر يدي السيرفر IP ثابت (DHCP reservation).

## التركيب

```bash
curl -fsSL https://raptark.github.io/SmartNode/downloads/install.sh | sudo bash
```

السكريبت بيركّب Docker، ويسألك تشغّل إيه، ويعمل باسوردات قوية ويحفظها في `/opt/smarthome/.env`، وفي الآخر بيطبعلك كل اللينكات وبيانات MQTT.

`sudo bash install.sh --all` = كل حاجة من غير أسئلة.

## بعد التركيب

1. **أجهزة SmartNode والبوابة:** من صفحة الجهاز ← MQTT: السيرفر = IP السيرفر، البورت 1883، من غير TLS، واليوزر والباسورد اللي السكريبت طبعهم.
2. **أبلكيشن بيتي:** الإعدادات ← السيرفر: نفس البيانات. ولو عايزه يشتغل من بره البيت: يا إما Tailscale على الموبايل، يا إما الربط بسيرفر MQTT على النت (السكريبت بيسألك عليه).
3. **Home Assistant** (`http://IP:8123`): اعمل حساب ← الإعدادات ← الأجهزة والخدمات ← أضف MQTT (السيرفر 127.0.0.1). أجهزة SmartNode هتظهر لوحدها.
4. **أوامر SmartNode الجاهزة في Home Assistant:** الإعدادات ← الأجهزة والخدمات ← Helpers، واكتب "SmartNode":
   - قناة ntfy: إنذارات الغاز والدخان والحريق والمياه والكارت المرفوض، وتنبيه لو جهاز فصل 10 دقايق.
   - توبيك محبس المياه: يتقفل لوحده لو حصل تسريب.
   - توبيك نور بره: يولّع 3 دقايق لما Frigate يشوف شخص بالليل.
5. **AdGuard:** `http://IP:3000` للإعداد الأول، وبعدين اكتب IP السيرفر كـ DNS في الراوتر، فكل أجهزة البيت تتحمي من الإعلانات.
6. **Frigate:** عدّل `frigate/config.yml` بلينك الكاميرا، وخلي `enabled: true`.
7. **ESPresense:** احرق البوردات من المصمم، وعدّل الأوض في `espresense/config.yaml` أو من الواجهة.

## المستويات

| profile | فيه | البورتات |
| --- | --- | --- |
| core | Mosquitto، Home Assistant، Node-RED، صفحة البداية، Uptime Kuma | 1883، 9001، 8123، 1880، 80، 3001 |
| zigbee | Zigbee2MQTT | 8080 |
| presence | ESPresense Companion | 8267 |
| cameras | Frigate | 8971، 8554، 8555 |
| apps | AdGuard، ntfy، Vaultwarden، Jellyfin، Paperless، Mealie، Grocy، Actual، n8n، Nextcloud | 53، 3000، 8083، 8090، 8222، 8096، 8000، 9925، 9283، 5006، 5678، 8081 |
| remote | Tailscale | — |
| (immich) | Immich من ملفه الرسمي | 2283 |

## صيانة

- تحديث كل حاجة: `sudo ./scripts/update.sh`
- نسخة احتياطية (الإعدادات وقواعد البيانات، من غير الأفلام والصور): `sudo ./scripts/backup.sh /mnt/hdd/backups`. خليها تشتغل كل يوم: `sudo crontab -e` ← `0 4 * * * /opt/smarthome/scripts/backup.sh /mnt/hdd/backups`

## ملاحظات

- Vaultwarden و Actual محتاجين HTTPS عشان يشتغلوا من المتصفح على جهاز غير السيرفر. أسهل حل: Tailscale ثم `tailscale serve`، أو استخدم أبلكيشن Bitwarden على الموبايل.
- Grocy أول دخول admin / admin، غيّره فورًا.
- اقفل التسجيل في Vaultwarden بعد ما العيلة تعمل حساباتها (`SIGNUPS_ALLOWED: "false"` في docker-compose.yml).
