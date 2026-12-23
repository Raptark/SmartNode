// ملف متولد تلقائي من webui/index.html - متعدلوش بإيدك
#pragma once
#include <Arduino.h>
const char INDEX_HTML[] PROGMEM = R"rawliteral(<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>SmartNode</title>
<style>
:root{--bg:#0f1419;--card:#1a212b;--line:#2a3441;--tx:#e6edf3;--mut:#8b98a5;--ac:#2f9e6f;--bad:#d64545}
*{box-sizing:border-box}body{margin:0;font-family:system-ui,"Segoe UI",Tahoma,sans-serif;background:var(--bg);color:var(--tx)}
header{padding:14px 16px;border-bottom:1px solid var(--line);display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap}
header b{font-size:18px}.mut{color:var(--mut);font-size:13px}
nav{display:flex;gap:4px;padding:8px 12px;overflow-x:auto;border-bottom:1px solid var(--line)}
nav button{background:none;border:0;color:var(--mut);padding:8px 12px;border-radius:8px;font:inherit;cursor:pointer;white-space:nowrap}
nav button.on{background:var(--card);color:var(--tx)}
main{padding:12px;max-width:900px;margin:auto}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(200px,1fr));gap:10px}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:12px}
.card h3{margin:0 0 4px;font-size:15px}.val{font-size:22px;margin:6px 0}.card.on .val{color:var(--ac)}
button.b,select,input,textarea{font:inherit;color:var(--tx);background:#0b0f14;border:1px solid var(--line);border-radius:8px;padding:8px}
button.b{cursor:pointer;background:#243041}button.p{background:var(--ac);border-color:var(--ac);color:#fff}button.d{background:none;color:var(--bad);border-color:#5a2a2a}
.row{display:flex;gap:6px;flex-wrap:wrap;margin-top:8px;align-items:center}
label{display:block;margin:8px 0 4px;color:var(--mut);font-size:13px}
input,select,textarea{width:100%}input[type=checkbox]{width:auto}
.item{display:flex;justify-content:space-between;align-items:center;gap:8px;padding:10px 0;border-bottom:1px solid var(--line)}
.tag{font-size:12px;background:#243041;border-radius:6px;padding:2px 6px;margin-inline-start:6px}
.bar{position:sticky;bottom:0;background:var(--bg);padding:10px 0;border-top:1px solid var(--line);margin-top:16px}
.dot{display:inline-block;width:8px;height:8px;border-radius:50%;margin-inline-end:4px;background:var(--bad)}.dot.ok{background:var(--ac)}
.mt{margin-top:10px}
.guide{border:1px solid var(--line);border-radius:12px;padding:10px;margin:8px 0;background:rgba(47,158,111,.08)}code{font-size:13px}
</style></head><body>
<header><div><b id="hn">SmartNode</b> <span class="mut" id="hi"></span></div><div class="mut" id="hs"></div></header>
<nav><button data-t="st" class="on">الحالة</button><button data-t="cp">المكونات</button><button data-t="ru">الأوامر التلقائية</button><button data-t="sc">المواعيد</button><button data-t="se">الإعدادات</button><button data-t="up">تحديث</button></nav>
<main>
<section id="st"><div class="row" id="allbar" hidden style="margin:0 0 10px"><button class="b p" onclick="fetch('/api/all?v=ON').then(poll)">تشغيل الكل</button><button class="b" onclick="fetch('/api/all?v=OFF').then(poll)">إطفاء الكل</button></div><div class="grid" id="cards"></div>
<p class="mut" style="margin-top:14px">ضبط المصنع من غير شاشة: اضغط زرار FLASH (أو BOOT) اللي على البوردة 5 ثواني، والإعدادات هتتمسح.</p></section>
<section id="cp" hidden>
<div class="card"><h3>مشاريع جاهزة</h3><p class="mut">دوس على مشروع يضيف المكونات والأوامر بتاعته على البنات المقترحة. لو هتجمع أكتر من مشروع راجع البنات عشان متتكررش.</p><div class="row" id="tpls"></div></div>
<div class="card mt"><h3>إضافة مكون</h3>
<label>النوع</label><select id="ntype"></select>
<div class="row"><div style="flex:1"><label>المعرّف (إنجليزي بدون مسافات)</label><input id="nid" dir="ltr"></div><div style="flex:1"><label>الاسم</label><input id="nname" placeholder="نور الصالة"></div></div>
<div id="nfields"></div><div class="row"><button class="b p" onclick="addComp()">إضافة</button></div></div>
<div class="card mt"><h3>المكونات الحالية</h3><div id="clist"></div></div>
<details class="card mt"><summary>متقدم: المكونات والأوامر كـ JSON</summary><textarea id="raw" rows="12" dir="ltr"></textarea><div class="row"><button class="b" onclick="rawLoad()">تطبيق</button></div></details>
</section>
<section id="ru" hidden>
<div class="card"><h3>أمر جديد</h3><p class="mut">لما يحصل حدث في مكون، الجهاز ينفّذ أمر على مكون تاني لوحده، حتى لو النت فاصل.</p>
<label>لما</label><select id="rw" onchange="rEv()"></select><label>يحصل</label><select id="re"></select>
<div id="irbox" hidden><label>كود زرار الريموت (وجّه الريموت على المستقبل ودوس الزرار، والكود هيظهر في الحالة)</label><input id="ircode" dir="ltr" placeholder="0x20DF10EF"></div>
<label>نفّذ على</label><select id="rd" onchange="rCmd()"></select><label>الأمر</label><select id="rc"></select>
<label>بعد كام ثانية؟ (0 = على طول). مثال: النور يطفي بعد 60 ثانية من ما الحركة تقف</label><input id="rdl" type="number" value="0" min="0">
<div class="row"><button class="b p" onclick="addRule()">إضافة</button></div></div>
<div class="card mt"><h3>الأوامر الحالية</h3><div id="rlist"></div></div>
</section>
<section id="sc" hidden>
<div class="card"><h3>ميعاد جديد</h3><p class="mut">الجهاز بينفّذ الأمر في الميعاد ده كل يوم من الأيام اللي هتختارها. محتاج نت عشان يعرف الساعة.</p>
<label>الساعة</label><input id="st_t" type="time" value="18:30">
<label>الأيام</label><div class="row" id="st_d"></div>
<label>نفّذ على</label><select id="st_do" onchange="sCmd()"></select><label>الأمر</label><select id="st_c"></select>
<div class="row"><button class="b p" onclick="addSched()">إضافة</button></div></div>
<div class="card mt"><h3>المواعيد الحالية</h3><div id="slist"></div></div>
</section>
<section id="se" hidden><div class="card">
<label>اسم الجهاز</label><input id="s_name">
<h3 class="mt">الواي فاي</h3>
<label>اسم الشبكة</label><div class="row" style="margin:0"><input id="s_ssid" list="nets" style="flex:1"><button class="b" onclick="scan()">بحث</button></div><datalist id="nets"></datalist>
<label>الباسورد</label><input id="s_wpass" type="password">
<details style="margin-top:8px"><summary class="mut">IP ثابت (اختياري)</summary>
<div class="row"><div style="flex:1"><label>IP</label><input id="s_ip" dir="ltr" placeholder="192.168.1.50"></div><div style="flex:1"><label>Gateway</label><input id="s_gw" dir="ltr" placeholder="192.168.1.1"></div></div>
<div class="row"><div style="flex:1"><label>Subnet</label><input id="s_sn" dir="ltr"></div><div style="flex:1"><label>DNS</label><input id="s_dns" dir="ltr"></div></div>
<p class="mut">سيب الـ IP فاضي عشان الراوتر يدّي الجهاز IP لوحده.<br>• اختار رقم بعيد عن اللي الراوتر بيوزعه، زي <span dir="ltr">192.168.1.200</span> (أول 3 أرقام زي الراوتر بالظبط).<br>• الـ Gateway = عنوان الراوتر (مكتوب ورا الراوتر، غالبًا <span dir="ltr">192.168.1.1</span> أو <span dir="ltr">192.168.0.1</span>).<br>• أضمن من ده: من صفحة الراوتر احجز IP للجهاز (DHCP Reservation) وسيب ده فاضي.<br>• التحكم من الموبايل ماشي بـ MQTT، فالـ IP بيفرق بس لما تفتح الصفحة دي.</p><button class="b" type="button" onclick="sipFill()">املاها من الشبكة الحالية</button></details>
<label>باسورد نقطة الواي فاي بتاعة الجهاز (8 حروف أو أكتر، أو سيبها فاضية)</label><input id="s_appass" type="password">
<h3 class="mt">MQTT (للتحكم من الموبايل من أي مكان)</h3>
<div class="guide"><b>مش عارف تختار سيرفر؟</b> دوس على واحد وهو يملا الخانات:
<div class="row" style="flex-wrap:wrap;margin:6px 0"><button class="b p" type="button" onclick="preset('hq')">HiveMQ Cloud (أنصح بيه)</button><button class="b" type="button" onclick="preset('pub')">مجاني عام للتجربة</button><button class="b" type="button" onclick="preset('emqx')">EMQX عام</button><button class="b" type="button" onclick="preset('home')">سيرفر البيت</button></div>
<p class="mut" id="pguide">• <b>HiveMQ Cloud:</b> مجاني وخاص بيك، بيوزر وباسورد ومشفّر. اعمل حساب على console.hivemq.cloud ← Create Cluster (Free) ← انسخ الـ URL هنا ← Access Management ← اعمل يوزر وباسورد.<br>• <b>العام:</b> شغال على طول من غير حساب، بس أي حد يعرف الـ Prefix بتاعك يقدر يتحكم. اختار Prefix محدش يخمنه (زرار 🎲).<br>• <b>سيرفر البيت:</b> لو عندك Home Assistant أو Mosquitto في البيت. اكتب الـ IP بتاعه.</p></div>
<label>السيرفر</label><input id="s_mhost" dir="ltr" placeholder="broker.example.com">
<div class="row"><div style="flex:1"><label>Port</label><input id="s_mport" type="number"></div><div style="flex:1"><label>Prefix</label><div class="row" style="margin:0"><input id="s_mpre" dir="ltr" style="flex:1" oninput="topics()"><button class="b" type="button" title="اسم عشوائي" onclick="rndPrefix()">🎲</button></div></div></div>
<div class="row"><div style="flex:1"><label>User</label><input id="s_muser" dir="ltr"></div><div style="flex:1"><label>Password</label><input id="s_mpass" type="password"></div></div>
<label><input type="checkbox" id="s_mtls"> اتصال مشفّر TLS (مطلوب لسيرفرات زي HiveMQ Cloud، والبورت غالبًا 8883)</label>
<label><input type="checkbox" id="s_ha"> Home Assistant يشوف الجهاز لوحده (MQTT Discovery على نفس السيرفر)</label>
<details class="mt" id="tbox" ontoggle="topics()"><summary><b>📋 الأوامر (Topics) لأي أبلكيشن MQTT</b></summary>
<p class="mut">أبلكيشن بيتي بيعرف الجهاز لوحده ومش محتاج الكلام ده. ده لو عايز تستخدم IoT MQTT Panel أو MQTT Dash أو أي أبلكيشن تاني: السيرفر والبورت زي اللي فوق، والـ Client ID اكتب أي اسم بس <b>مختلف في كل موبايل</b>.</p>
<div id="tlist"></div>
<p class="mut">• الحالة بترجع JSON زي {"state":"ON"}: في IoT MQTT Panel علّم على "Payload is JSON Data" واكتب في JsonPath: <span dir="ltr">$.state</span><br>• مفتاح "الكل" حالته بترجع ON أو OFF عادي (من غير JSON).<br>• رسايل التشغيل: ON و OFF و TOGGLE (كابيتال أحسن).</p></details>
<label>ntfy topic: إشعارات الإنذارات للموبايل من تطبيق ntfy (فاضي = مقفول)</label><input id="s_ntfy" dir="ltr" placeholder="smartnode-xxxxxx">
<h3 class="mt">بوت تليجرام</h3>
<p class="mut">من تليجرام كلّم @BotFather وابعتله /newbot، وانسخ التوكن هنا. وبعدين ابعت /start للبوت بتاعك، هيرد عليك بالـ Chat ID، حطه في "المسموحين".</p>
<label>Bot Token</label><input id="s_tgt" dir="ltr" placeholder="123456:ABC-...">
<label>المسموحين (Chat IDs مفصولة بـ ,)</label><input id="s_tgc" dir="ltr" placeholder="123456789, 987654321">
<label>التنبيهات</label><select id="s_tga"><option value="alarms">الإنذارات بس (غاز، مياه، نار، دخول مرفوض)</option><option value="all">كل الأحداث</option></select>
<h3 class="mt">الحماية</h3><label>باسورد صفحة الجهاز (اسم المستخدم admin) - سيبه فاضي لو مش عايز</label><input id="s_apass" type="password">
<div class="row"><button class="b" onclick="act('restart')">إعادة تشغيل</button><button class="b d" onclick="if(confirm('مسح كل الإعدادات؟'))act('reset')">ضبط المصنع</button></div>
</div></section>
<section id="up" hidden><div class="card"><h3>تحديث السوفت</h3><p class="mut">ارفع ملف firmware.bin الجديد. الإعدادات مش هتتمسح.</p><input type="file" id="fw" accept=".bin"><div class="row"><button class="b p" onclick="upload()">رفع</button><span id="upst" class="mut"></span></div></div></section>
<div class="bar" id="savebar" hidden><button class="b p" onclick="save()">حفظ وإعادة تشغيل</button> <span class="mut" id="savest">في تغييرات مش محفوظة</span></div>
</main>
<script>
const $=id=>document.getElementById(id);
let cfg=null,chip='esp32',dirtyCfg=false;
const TYPES={
relay:['ريلاي (نور / أجهزة / قفل)',['pin','inverted','open_drain','default_on','pulse_ms']],
button:['زرار ضغط Push button',['pin','pullup','inverted','long_ms']],
switch:['سويتش حائط On/Off',['pin','pullup','inverted']],
pir:['حساس حركة PIR / RCWL',['pin','timeout','inverted']],
binary:['حساس رقمي: باب / تسريب مياه / لهب / دخان / اهتزاز',['pin','class','pullup','inverted']],
analog:['حساس أنالوج: ضوء LDR / غاز MQ / رطوبة تربة / مستوى مياه / مطر',['pin','class','invert','high','low','hyst','interval']],
dht:['حرارة ورطوبة DHT11 / DHT22',['pin','model','watch','high','low','hyst','interval']],
ds18b20:['حرارة DS18B20',['pin','high','low','hyst','interval']],
bh1750:['شدة إضاءة BH1750 (I2C)',['sda','scl','high','low','interval']],
ultrasonic:['مسافة / مستوى خزان HC-SR04',['trig','echo','high','low','interval']],
dimmer:['ليد / إضاءة متدرجة PWM',['pin','inverted']],
buzzer:['بازر إنذار',['pin','passive','freq','inverted']],
rfid:['قارئ كروت RFID RC522',['ss','rst','allowed']],
ws2812:['شريط ليد RGB (WS2812)',['pin','count']],
servo:['موتور سيرفو',['pin','open','close','pulse_ms']],
keypad:['كيباد بكود',['rows','cols','codes']],
ir_rx:['مستقبل ريموت IR',['pin']],
ir_tx:['مرسل IR (تكييف / تلفزيون)',['pin']],
bme280:['حرارة + رطوبة + ضغط BME280',['sda','scl','high','low','interval']],
pzem:['عداد كهربا PZEM-004T',['rx','tx','high','interval']],
flow:['حساس تدفق مياه YF-S201',['pin','factor','high','interval']]
};
const ALIAS={light:'relay',motion:'pir',door:'binary',reed:'binary',water:'binary',flame:'binary',smoke:'binary',vibration:'binary',ldr:'analog',gas:'analog',soil:'analog',water_level:'analog',rain:'analog',dht11:'dht',dht22:'dht',hcsr04:'ultrasonic',led:'dimmer',pwm:'dimmer',rc522:'rfid'};
const base=t=>ALIAS[t]||t;
const F={count:['عدد الليدات','n'],open:['زاوية الفتح','n'],close:['زاوية القفل','n'],rows:['رجول الصفوف (4 أرقام مفصولة بـ ,)','t'],cols:['رجول الأعمدة (3 أو 4)','t'],codes:['الأكواد المسموحة (مفصولة بـ ,) - بتكتب الكود وبعدين #','t'],rx:['RX (من TX بتاع الحساس)','n'],tx:['TX (لـ RX بتاع الحساس)','n'],factor:['معامل الحساس (YF-S201 = 7.5)','n'],pin:['GPIO','n'],open_drain:['ريلاي 5V على بوردة 3.3V (Open-drain) - فعّلها لو الريلاي مش بيقفل','b'],inverted:['عكس الإشارة (Active LOW)','b'],default_on:['يشتغل أول ما الجهاز يفتح','b'],pulse_ms:['يقفل لوحده بعد (ملي ثانية) - فاضي = لأ','n'],pullup:['Pull-up داخلي','b'],long_ms:['مدة الضغطة الطويلة (ms)','n'],timeout:['يفضل ON بعد آخر حركة (ثانية)','n'],class:['النوع (door, water, flame, smoke, gas, ldr, soil...)','t'],invert:['اعكس النسبة (100 - القيمة)','b'],high:['الحد الأعلى ← حدث HIGH','n'],low:['الحد الأدنى ← حدث LOW','n'],hyst:['هامش الرجوع (Hysteresis)','n'],interval:['يقرا كل (ms)','n'],model:['الموديل (11 أو 22)','n'],watch:['الحدود على: temperature أو humidity','t'],sda:['SDA','n'],scl:['SCL','n'],trig:['TRIG','n'],echo:['ECHO','n'],passive:['بازر Passive (بيحتاج تردد)','b'],freq:['التردد Hz','n'],ss:['SS / SDA pin','n'],rst:['RST pin','n'],allowed:['الكروت المسموحة (UID مفصولة بـ ,) - فاضي = وضع تعلّم','t']};
const EV={ws2812:['ON','OFF'],servo:['OPEN','CLOSE'],keypad:['GRANTED','DENIED','CODE'],ir_rx:[],bme280:['HIGH','LOW','NORMAL'],pzem:['HIGH','LOW','NORMAL'],flow:['HIGH','LOW','NORMAL'],relay:['ON','OFF'],button:['PRESS','DOUBLE','LONG'],switch:['ON','OFF'],pir:['ON','OFF'],binary:['ON','OFF'],analog:['HIGH','LOW','NORMAL'],dht:['HIGH','LOW','NORMAL'],ds18b20:['HIGH','LOW','NORMAL'],bh1750:['HIGH','LOW','NORMAL'],ultrasonic:['HIGH','LOW','NORMAL'],dimmer:['ON','OFF'],buzzer:[],rfid:['GRANTED','DENIED','CARD']};
const CMD={ws2812:['ON','OFF','TOGGLE','RAINBOW','#FFFFFF','#FF0000','#00FF00','#0000FF','#FFB050'],servo:['OPEN','CLOSE','TOGGLE','90'],ir_tx:['NEC:0x20DF10EF'],relay:['ON','OFF','TOGGLE'],dimmer:['ON','OFF','TOGGLE','25','50','100'],buzzer:['BEEP','ALARM','ON','OFF']};
let lastState=[],devId='',lastIp='';
const PRE={hq:['',8883,1,'xxxx.s1.eu.hivemq.cloud'],pub:['broker.hivemq.com',1883,0],emqx:['broker.emqx.io',1883,0],home:['',1883,0,'192.168.1.10 أو homeassistant.local']};
function sipFill(){const ip=(lastIp||'').split('.');if(ip.length!=4||ip[0]=='192'&&ip[2]=='4'&&ip[3]=='1')return alert('الجهاز لازم يكون متوصل بواي فاي البيت الأول');$('s_ip').value=ip.slice(0,3).join('.')+'.200';$('s_gw').value=ip.slice(0,3).join('.')+'.1';$('s_sn').value='255.255.255.0';$('s_dns').value=ip.slice(0,3).join('.')+'.1';markDirty();}
function preset(k){const p=PRE[k];$('s_mhost').value=p[0];if(p[3])$('s_mhost').placeholder=p[3];$('s_mport').value=p[1];$('s_mtls').checked=!!p[2];
if((k=='pub'||k=='emqx')&&(!$('s_mpre').value||$('s_mpre').value=='smarthome'))rndPrefix();if(!p[0])$('s_mhost').focus();markDirty();topics();}
function rndPrefix(){const a='abcdefghjkmnpqrstuvwxyz23456789';let r='home-';for(let i=0;i<6;i++)r+=a[Math.floor(Math.random()*a.length)];$('s_mpre').value=r;markDirty();topics();alert('الـ Prefix الجديد: '+r+'\nاكتب نفس الكلمة دي في إعدادات أبلكيشن بيتي وفي كل أجهزتك اللي على نفس السيرفر.');}
function cp(t,el){const x=document.createElement('textarea');x.value=t;document.body.appendChild(x);x.select();try{document.execCommand('copy');el.textContent='✓';setTimeout(()=>el.textContent='نسخ',1200);}catch(e){prompt('انسخ:',t);}x.remove();}
function trow(lbl,t){return `<div class="item"><div style="min-width:0"><div class="mut">${lbl}</div><code dir="ltr" style="word-break:break-all">${esc(t)}</code></div><button class="b" type="button" onclick="cp('${t.replace(/'/g,'')}',this)">نسخ</button></div>`;}
function topics(){if(!$('tbox')||!$('tbox').open)return;const b=($('s_mpre').value.trim()||'smarthome')+'/'+(devId||'ID');const cs=(cfg&&cfg.components)||lastState||[];let h='';
for(const c of cs){const t=base(c.type),ctl=['relay','dimmer','buzzer','servo','ws2812','ir_tx'].includes(t);h+=`<h4 style="margin:10px 0 4px">${esc(c.name||c.id)} <span class="tag">${esc(c.id)}</span></h4>`+(ctl?trow('يبعت عليه (Topic)',b+'/'+c.id+'/set'):'')+trow('يقرا منه الحالة (Subscribe)',b+'/'+c.id+'/state');}
if(cs.some(c=>base(c.type)=='relay'))h+='<h4 style="margin:10px 0 4px">🔘 الكل (كل الريلايهات)</h4>'+trow('يبعت عليه ON أو OFF',b+'/all/set')+trow('يقرا منه الحالة',b+'/all/state');
h+='<h4 style="margin:10px 0 4px">⚙️ أوامر الجهاز</h4>'+trow('RESTART أو ALL_ON أو ALL_OFF',b+'/cmd')+trow('متصل ولا لأ (online / offline)',b+'/status');
$('tlist').innerHTML=h||'<p class="mut">ضيف مكونات الأول.</p>';}
const EVN={OPEN:'اتفتح',CLOSE:'اتقفل',CODE:'كود اتكتب',RAINBOW:'ألوان قوس قزح',ON:'شغال / مفتوح / في حركة',OFF:'مقفول / مفيش',PRESS:'ضغطة',DOUBLE:'ضغطتين',LONG:'ضغطة طويلة',HIGH:'عدّى الحد الأعلى',LOW:'نزل تحت الحد الأدنى',NORMAL:'رجع طبيعي',GRANTED:'كارت مسموح',DENIED:'كارت مرفوض',CARD:'أي كارت','*':'أي حدث',TOGGLE:'اعكس الحالة',BEEP:'صفارة قصيرة',ALARM:'إنذار متقطع'};
const lbl=k=>EVN[k]?`${EVN[k]} (${k})`:k;
const esc=s=>String(s==null?'':s).replace(/[&<>"']/g,m=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[m]));
// مشاريع جاهزة: e = ESP32 ولا ESP8266
const TPL={
light:['مفتاح نور ذكي',e=>({c:[{type:'relay',id:'light1',name:'النور',pin:e?26:5},{type:'button',id:'btn1',name:'زرار النور',pin:e?27:4,pullup:true}],r:[['btn1','PRESS','light1','TOGGLE']]})],
motion:['نور بحساس حركة',e=>({c:[{type:'pir',id:'pir1',name:'حساس الحركة',pin:e?33:14,timeout:60},{type:'relay',id:'mlight',name:'نور الطرقة',pin:e?26:5}],r:[['pir1','ON','mlight','ON'],['pir1','OFF','mlight','OFF']]})],
gas:['إنذار تسريب غاز',e=>({c:[{type:'gas',id:'gas1',name:'حساس الغاز',pin:e?34:17,high:40,hyst:5},{type:'buzzer',id:'gas_bz',name:'إنذار الغاز',pin:e?25:13}],r:[['gas1','HIGH','gas_bz','ALARM'],['gas1','NORMAL','gas_bz','OFF']]})],
leak:['إنذار تسريب مياه',e=>({c:[{type:'water',id:'leak1',name:'حساس المياه',pin:e?32:12,inverted:true},{type:'buzzer',id:'leak_bz',name:'إنذار المياه',pin:e?25:13}],r:[['leak1','ON','leak_bz','ALARM'],['leak1','OFF','leak_bz','OFF']]})],
door:['قفل باب بالكارت RFID',e=>({c:[{type:'rfid',id:'rfid1',name:'قارئ الكروت',ss:e?5:15,rst:e?22:16,allowed:[]},{type:'relay',id:'lock1',name:'القفل',pin:e?26:5,pulse_ms:3000},{type:'buzzer',id:'door_bz',name:'بازر الباب',pin:e?25:4}],r:[['rfid1','GRANTED','lock1','ON'],['rfid1','GRANTED','door_bz','BEEP'],['rfid1','DENIED','door_bz','ALARM']]})],
fan:['مروحة بالحرارة',e=>({c:[{type:'dht22',id:'dht1',name:'الحرارة',pin:e?4:2,high:30,hyst:1},{type:'relay',id:'fan1',name:'المروحة',pin:e?27:5}],r:[['dht1','HIGH','fan1','ON'],['dht1','NORMAL','fan1','OFF']]})],
night:['نور يفتح بالليل (LDR)',e=>({c:[{type:'ldr',id:'ldr1',name:'حساس الضوء',pin:e?35:17,low:30,hyst:5},{type:'relay',id:'nlight',name:'نور خارجي',pin:e?26:5}],r:[['ldr1','LOW','nlight','ON'],['ldr1','NORMAL','nlight','OFF']]})],
tank:['موتور مياه بمستوى الخزان',e=>({c:[{type:'ultrasonic',id:'tank1',name:'مستوى الخزان',trig:e?18:12,echo:e?19:14,high:80,low:20},{type:'relay',id:'pump1',name:'الموتور',pin:e?26:5}],r:[['tank1','HIGH','pump1','ON'],['tank1','LOW','pump1','OFF']]})]
};
document.querySelectorAll('nav button').forEach(b=>b.onclick=()=>{
document.querySelectorAll('nav button').forEach(x=>x.classList.toggle('on',x==b));
document.querySelectorAll('section').forEach(s=>s.hidden=s.id!=b.dataset.t);
if(b.dataset.t!='st'&&b.dataset.t!='up')loadCfg();});
// ---------- الحالة
function fmt(c){if(c.error)return 'خطأ في القراءة';const b=base(c.type);
if(c.temperature!=null)return c.temperature+'°C'+(c.humidity!=null?' · '+c.humidity+'%':'');
if(c.distance!=null)return c.distance+' cm';if(c.lux!=null)return c.lux+' lux';
if(b=='analog')return (c.value!=null?c.value:'--')+'%';
if(b=='dimmer')return c.state=='ON'?c.brightness+'%':'OFF';
if(b=='rfid')return c.uid?c.state+' · '+c.uid:'مستني كارت';
if(b=='buzzer')return c.mode;
if(c.power!=null)return c.power+'W · '+c.voltage+'V · '+c.energy+'kWh';
if(c.flow!=null)return c.flow+' L/min · '+c.liters+' L';
if(c.angle!=null)return c.angle+'°';
if(b=='ws2812')return c.state=='ON'?(c.effect=='RAINBOW'?'🌈 ':'')+c.brightness+'%':'OFF';
if(b=='ir_rx')return c.code||'وجّه الريموت ودوس';
if(b=='ir_tx')return c.last||'--';
if(b=='keypad')return c.state;
if(b=='bh1750'||b=='ds18b20'||b=='dht'||b=='ultrasonic')return '--';
return c.state||'--';}
function card(c){const b=base(c.type),on=c.state=='ON'||c.state=='GRANTED';let ctl='';
if(b=='relay')ctl=`<div class="row"><button class="b ${on?'p':''}" onclick="cmd('${c.id}','TOGGLE')">${on?'اقفل':'شغّل'}</button></div>`;
if(b=='dimmer')ctl=`<div class="row"><input type="range" min="0" max="100" value="${c.brightness||0}" onchange="cmd('${c.id}',this.value);this.blur()"></div>`;
if(b=='buzzer')ctl=`<div class="row"><button class="b" onclick="cmd('${c.id}','BEEP')">صفارة</button><button class="b" onclick="cmd('${c.id}','ALARM')">إنذار</button><button class="b" onclick="cmd('${c.id}','OFF')">إيقاف</button></div>`;
return `<div class="card ${on?'on':''}"><h3>${esc(c.name)}</h3><div class="mut">${esc(c.id)} · ${TYPES[b]?TYPES[b][0]:esc(c.type)}</div><div class="val">${esc(fmt(c))}</div>${ctl}</div>`;}
async function poll(){try{const s=await (await fetch('/api/state')).json();lastState=s.components;chip=s.chip;devId=s.id;lastIp=s.ap?'':s.ip;
$('hn').textContent=s.name;$('hi').textContent=`${s.chip} · ${s.ip} · v${s.fw}`;
$('hs').innerHTML=`<span class="dot ${s.mqtt?'ok':''}"></span>MQTT ${s.mqtt?'متصل':'مش متصل'} · ${s.ap?'وضع الإعداد':'WiFi '+s.rssi+' dBm'}`;
if(document.activeElement&&document.activeElement.type=='range')return;
$('allbar').hidden=s.components.filter(c=>base(c.type)=='relay').length<2;
$('cards').innerHTML=s.components.length?s.components.map(card).join(''):'<p class="mut">مفيش مكونات لسه. روح لـ "المكونات" وضيف أو اختار مشروع جاهز.</p>';
}catch(e){$('hs').textContent='مفيش اتصال بالجهاز';}}
async function cmd(id,v){await fetch(`/api/cmd?c=${encodeURIComponent(id)}&v=${encodeURIComponent(v)}`);poll();}
// ---------- الإعدادات
async function loadCfg(){if(cfg)return;try{cfg=await (await fetch('/api/config')).json();renderSettings();renderCfg();nFields();}catch(e){alert('مقدرتش أقرا الإعدادات');}}
function markDirty(){dirtyCfg=true;$('savebar').hidden=false;}
function renderCfg(){renderComps();renderRules();renderSched();$('raw').value=JSON.stringify({components:cfg.components,rules:cfg.rules},null,2);}
function nFields(){const t=$('ntype').value;
$('nfields').innerHTML=TYPES[t][1].map(f=>{const [l,k]=F[f];return k=='b'?`<label><input type="checkbox" id="f_${f}"> ${l}</label>`:`<label>${l}</label><input id="f_${f}" ${k=='n'?'type="number"':'dir="ltr"'}>`;}).join('');
if($('f_pullup'))$('f_pullup').checked=(t=='button'||t=='switch');
$('nid').value=uniq(t);}
function uniq(t){let i=1;while(cfg&&cfg.components.some(c=>c.id==t+i))i++;return t+i;}
function addComp(){const t=$('ntype').value,id=$('nid').value.trim();
if(!/^[A-Za-z0-9_]+$/.test(id))return alert('المعرّف لازم يكون حروف إنجليزي وأرقام و _ بس');
if(cfg.components.some(c=>c.id==id))return alert('المعرّف ده موجود');
const o={type:t,id,name:$('nname').value.trim()||id};
for(const f of TYPES[t][1]){const e=$('f_'+f),k=F[f][1];
if(k=='b'){o[f]=e.checked;}
else if(e.value!==''){if(f=='rows'||f=='cols')o[f]=e.value.split(',').map(x=>Number(x.trim())).filter(x=>!isNaN(x));else if(f=='codes')o[f]=e.value.split(',').map(x=>x.trim()).filter(Boolean);else if(f=='allowed')o[f]=e.value.split(',').map(x=>x.trim()).filter(Boolean);else o[f]=k=='n'?Number(e.value):e.value.trim();}}
for(const p of ['pin','trig','echo'])if(TYPES[t][1].includes(p)&&o[p]==null)return alert('لازم تحدد '+p);
cfg.components.push(o);$('nname').value='';nFields();markDirty();renderCfg();}
function pins(c){return ['pin','sda','scl','trig','echo','ss','rst'].filter(k=>c[k]!=null).map(k=>k+':'+c[k]).join(' ');}
function renderComps(){$('clist').innerHTML=cfg.components.length?cfg.components.map((c,i)=>`<div class="item"><div><b>${esc(c.name||c.id)}</b><span class="tag">${esc(c.id)}</span><div class="mut">${TYPES[base(c.type)]?TYPES[base(c.type)][0]:esc(c.type)} · ${pins(c)}</div></div><button class="b d" onclick="delComp(${i})">حذف</button></div>`).join(''):'<p class="mut">مفيش</p>';}
function delComp(i){const id=cfg.components[i].id;cfg.components.splice(i,1);cfg.rules=cfg.rules.filter(r=>r.when!=id&&r.do!=id);markDirty();renderCfg();}
const findC=id=>cfg.components.find(x=>x.id==id);
const nm=id=>{const c=findC(id);return esc(c?c.name:id);};
const ctype=id=>{const c=findC(id);return c?base(c.type):'';};
function renderRules(){const cs=cfg.components;
$('rw').innerHTML=cs.map(c=>`<option value="${esc(c.id)}">${esc(c.name)} (${esc(c.id)})</option>`).join('');rEv();
$('rd').innerHTML=cs.filter(c=>CMD[base(c.type)]).map(c=>`<option value="${esc(c.id)}">${esc(c.name)} (${esc(c.id)})</option>`).join('');rCmd();
$('rlist').innerHTML=cfg.rules.length?cfg.rules.map((r,i)=>`<div class="item"><div>لما <b>${nm(r.when)}</b>: ${lbl(r.event||'*')}<br>نفّذ على <b>${nm(r.do)}</b>: ${lbl(r.cmd)}${r.delay?` بعد ${r.delay} ثانية`:''}</div><button class="b d" onclick="cfg.rules.splice(${i},1);markDirty();renderCfg()">حذف</button></div>`).join(''):'<p class="mut">مفيش</p>';}
function rEv(){const t=ctype($('rw').value);$('irbox').hidden=t!='ir_rx';const lc=(lastState.find(c=>c.id==$('rw').value)||{}).code;if(t=='ir_rx'&&lc&&!$('ircode').value)$('ircode').value=lc;$('re').innerHTML=[...(EV[t]||[]),'*'].map(e=>`<option value="${e}">${lbl(e)}</option>`).join('');}
function rCmd(){const t=ctype($('rd').value);$('rc').innerHTML=(CMD[t]||[]).map(e=>`<option value="${e}">${lbl(e)}</option>`).join('');}
function addRule(){if(!$('rw').value||!$('rd').value)return alert('ضيف مكونات الأول');
const r={when:$('rw').value,event:ctype($('rw').value)=='ir_rx'&&$('ircode').value.trim()?$('ircode').value.trim():$('re').value,do:$('rd').value,cmd:$('rc').value};const dl=+$('rdl').value;if(dl>0)r.delay=dl;cfg.rules.push(r);markDirty();renderCfg();}
// ---------- المواعيد
const DAYS=['الحد','الاتنين','التلات','الأربع','الخميس','الجمعة','السبت'];
function renderSched(){if(!cfg.schedules)cfg.schedules=[];
if(!$('st_d').children.length)$('st_d').innerHTML=DAYS.map((d,i)=>`<label style="margin:0"><input type="checkbox" value="${i}" checked> ${d}</label>`).join('');
$('st_do').innerHTML=cfg.components.filter(c=>CMD[base(c.type)]).map(c=>`<option value="${esc(c.id)}">${esc(c.name)} (${esc(c.id)})</option>`).join('');sCmd();
$('slist').innerHTML=cfg.schedules.length?cfg.schedules.map((x,i)=>`<div class="item"><div><b>${esc(x.time)}</b> · ${x.days.length==7?'كل يوم':x.days.split('').map(d=>DAYS[d]).join('، ')}<br>${nm(x.do)}: ${lbl(x.cmd)}</div><button class="b d" onclick="cfg.schedules.splice(${i},1);markDirty();renderSched()">حذف</button></div>`).join(''):'<p class="mut">مفيش</p>';}
function sCmd(){const t=ctype($('st_do').value);$('st_c').innerHTML=(CMD[t]||[]).map(e=>`<option value="${e}">${lbl(e)}</option>`).join('');}
function addSched(){if(!$('st_do').value)return alert('ضيف مكونات الأول');const days=[...$('st_d').querySelectorAll('input:checked')].map(x=>x.value).join('');if(!days)return alert('اختار يوم واحد على الأقل');
cfg.schedules.push({time:$('st_t').value,days,do:$('st_do').value,cmd:$('st_c').value});markDirty();renderSched();}
function addTpl(k){const t=TPL[k][1](chip=='esp32');
for(const c of t.c)if(cfg.components.some(x=>x.id==c.id))return alert('المكون '+c.id+' موجود بالفعل');
cfg.components.push(...t.c);for(const r of t.r)cfg.rules.push({when:r[0],event:r[1],do:r[2],cmd:r[3]});
markDirty();renderCfg();alert('اتضاف. راجع أرقام البنات وبعدين اضغط حفظ.');}
const S=[['s_tgt',['telegram','token']],['s_tgc',['telegram','chats']],['s_tga',['telegram','alerts']],['s_name',['name']],['s_ssid',['wifi','ssid']],['s_wpass',['wifi','pass']],['s_mhost',['mqtt','host']],['s_mport',['mqtt','port']],['s_mpre',['mqtt','prefix']],['s_muser',['mqtt','user']],['s_mpass',['mqtt','pass']],['s_apass',['admin','pass']],['s_ip',['wifi','ip']],['s_gw',['wifi','gateway']],['s_sn',['wifi','subnet']],['s_dns',['wifi','dns']],['s_appass',['ap','pass']],['s_mtls',['mqtt','tls'],1],['s_ha',['ha','on'],1],['s_ntfy',['ntfy','topic']]];
function renderSettings(){for(const [id,p,b] of S){let v=cfg;for(const k of p)v=v?v[k]:'';if(b){$(id).checked=id=='s_ha'?v!==false:!!v;$(id).onchange=markDirty;}else{$(id).value=v==null?'':v;$(id).oninput=markDirty;}}}
function readSettings(){for(const [id,p,b] of S){let o=cfg;for(let i=0;i<p.length-1;i++)o=o[p[i]]=o[p[i]]||{};let v=b?$(id).checked:$(id).value;if(id=='s_mport')v=Number(v)||($('s_mtls').checked?8883:1883);o[p[p.length-1]]=v;}}
async function scan(){$('s_ssid').placeholder='بيدوّر...';try{const l=await (await fetch('/api/scan')).json();$('nets').innerHTML=l.map(n=>`<option value="${esc(n.ssid)}">${n.rssi} dBm</option>`).join('');$('s_ssid').placeholder=l.length+' شبكة';$('s_ssid').focus();}catch(e){$('s_ssid').placeholder='فشل البحث';}}
async function save(){readSettings();const ap=cfg.ap&&cfg.ap.pass;if(ap&&ap.length<8)return alert('باسورد نقطة الواي فاي لازم يبقى 8 حروف أو أكتر');$('savest').textContent='بيحفظ...';
const r=await fetch('/api/config',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(cfg)});
if(r.ok){dirtyCfg=false;$('savest').textContent='اتحفظ. الجهاز بيعيد التشغيل...';setTimeout(()=>location.reload(),7000);}
else $('savest').textContent='خطأ: '+await r.text();}
async function act(a){await fetch('/api/'+a,{method:'POST'});alert('تم. الجهاز بيعيد التشغيل');}
function rawLoad(){try{const o=JSON.parse($('raw').value);if(o.components)cfg.components=o.components;if(o.rules)cfg.rules=o.rules;markDirty();renderCfg();}catch(e){alert('JSON غلط: '+e.message);}}
async function upload(){const f=$('fw').files[0];if(!f)return;const fd=new FormData();fd.append('update',f,f.name);$('upst').textContent='بيرفع... متقفلش الصفحة';
try{const r=await fetch('/update',{method:'POST',body:fd});$('upst').textContent=r.ok?'تم. الجهاز بيعيد التشغيل...':'فشل التحديث';}catch(e){$('upst').textContent='فشل الاتصال';}}
$('ntype').innerHTML=Object.entries(TYPES).map(([k,v])=>`<option value="${k}">${v[0]}</option>`).join('');
$('ntype').onchange=nFields;nFields();
$('tpls').innerHTML=Object.entries(TPL).map(([k,v])=>`<button class="b" onclick="addTpl('${k}')">${v[0]}</button>`).join('');
window.onbeforeunload=()=>dirtyCfg?'':undefined;
poll();setInterval(poll,2500);
</script></body></html>)rawliteral";
