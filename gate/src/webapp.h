#pragma once
// تطبيق الموبايل: صفحة واحدة البوردة بتقدمها. افتحها من كروم وبعدين "إضافة إلى الشاشة الرئيسية"

const char WEBAPP_MANIFEST[] PROGMEM = R"JSON({
 "name":"DoorKit - البوابة","short_name":"البوابة","start_url":"/","display":"standalone",
 "background_color":"#0f172a","theme_color":"#0f172a","dir":"rtl","lang":"ar",
 "icons":[{"src":"/icon.svg","sizes":"any","type":"image/svg+xml","purpose":"any"}]
})JSON";

const char WEBAPP_ICON[] PROGMEM = R"SVG(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96"><rect width="96" height="96" rx="20" fill="#0f172a"/><rect x="26" y="16" width="44" height="66" rx="4" fill="none" stroke="#22c55e" stroke-width="6"/><circle cx="58" cy="50" r="5" fill="#22c55e"/></svg>)SVG";

const char WEBAPP_HTML[] PROGMEM = R"HTML(<!DOCTYPE html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<meta name="theme-color" content="#0f172a"><link rel="manifest" href="/manifest.json">
<link rel="icon" href="/icon.svg"><link rel="apple-touch-icon" href="/icon.svg">
<meta name="apple-mobile-web-app-capable" content="yes">
<title>البوابة</title>
<style>
*{box-sizing:border-box;margin:0;padding:0;-webkit-tap-highlight-color:transparent}
body{font-family:system-ui,Tahoma,sans-serif;background:#0f172a;color:#e2e8f0;min-height:100vh;padding-bottom:76px}
header{padding:16px;display:flex;justify-content:space-between;align-items:center}
header h1{font-size:19px}.muted{color:#94a3b8;font-size:13px}
.card{background:#1e293b;border-radius:14px;padding:16px;margin:0 12px 12px}
.card h2{font-size:16px;margin-bottom:10px}
button{font:inherit;border:0;border-radius:10px;padding:11px 14px;background:#334155;color:#e2e8f0;cursor:pointer}
button.pri{background:#22c55e;color:#052e16;font-weight:700}button.dan{background:#7f1d1d;color:#fecaca}
button:active{transform:scale(.97)}
.big{width:100%;padding:28px;font-size:22px;border-radius:18px;margin-bottom:10px}
input,select{font:inherit;width:100%;padding:11px;border-radius:10px;border:1px solid #334155;background:#0f172a;color:#e2e8f0;margin:4px 0 10px}
label{font-size:13px;color:#94a3b8}
.row{display:flex;gap:8px;align-items:center}.row>*{flex:1}
.item{display:flex;justify-content:space-between;align-items:center;padding:10px 0;border-bottom:1px solid #334155;gap:8px}
.item:last-child{border:0}.item b{display:block}.item small{color:#94a3b8;font-family:monospace}
.item button{padding:8px 10px;font-size:13px;flex:none}
nav{position:fixed;bottom:0;left:0;right:0;display:flex;background:#1e293b;border-top:1px solid #334155}
nav button{flex:1;background:none;border-radius:0;padding:12px 2px;font-size:12px;color:#94a3b8}
nav button.on{color:#22c55e}
.dot{display:inline-block;width:9px;height:9px;border-radius:50%;background:#ef4444;margin-left:6px}.dot.ok{background:#22c55e}
#toast{position:fixed;top:14px;left:50%;transform:translateX(-50%);background:#e2e8f0;color:#0f172a;padding:10px 16px;border-radius:10px;display:none;z-index:9;max-width:90%}
.hide{display:none!important}.chk{width:auto;margin:0 0 0 8px}
.log{font-size:13px;padding:7px 0;border-bottom:1px solid #334155}.log span{color:#94a3b8;font-family:monospace;font-size:11px;display:block}
</style></head><body>
<div id="toast"></div>

<section id="login" class="hide" style="padding-top:12vh">
 <div class="card"><h2>🔐 تسجيل الدخول</h2>
  <label>اسم المستخدم</label><input id="lu" autocomplete="username">
  <label>كلمة السر</label><input id="lp" type="password" autocomplete="current-password">
  <button class="pri" style="width:100%" onclick="login()">دخول</button></div>
 <div class="card"><h2>🔢 معاك كود الباب؟</h2>
  <div class="row"><input id="gc" type="password" inputmode="numeric" pattern="[0-9]*" placeholder="الكود" dir="ltr"><button class="pri" style="flex:none" onclick="guestCode()">افتح</button></div></div>
</section>

<section id="app" class="hide">
 <header><div><h1>🚪 البوابة</h1><div class="muted" id="hdr"></div></div><button onclick="logout()">خروج</button></header>

 <div id="t-home">
  <div class="card">
   <button class="pri big" onclick="openR(1)">🔓 افتح الباب</button>
   <button class="big" id="r2btn" onclick="openR(2)"></button>
  </div>
  <div class="card"><h2>الحالة</h2><div id="st" class="muted"></div></div>
 </div>

 <div id="t-cards" class="hide">
  <div class="card admin"><h2>إضافة كارت</h2>
   <label>اسم صاحب الكارت</label><input id="cn" placeholder="مثلاً: بابا">
   <button class="pri" style="width:100%;margin-bottom:10px" onclick="learn()">📡 قرّب الكارت من القارئ (30 ثانية)</button>
   <label>أو اكتب رقم الكارت (UID)</label>
   <div class="row"><input id="cu" placeholder="A1B2C3D4" dir="ltr"><button onclick="addCard()" style="flex:none">إضافة</button></div>
   <div class="muted" id="lastuid"></div>
  </div>
  <div class="card"><h2>الكروت المسجلة</h2><div id="cl"></div></div>
  <div class="card admin"><h2>📱 موبايلات NFC</h2>
   <div class="muted">موبايلات أندرويد عليها أبلكيشن "مفتاح البوابة". الموبايل بيفتح لما يتقرّب من القارئ زي الكارت.</div><br>
   <label>اسم صاحب الموبايل</label><input id="fn" placeholder="مثلاً: موبايل بابا">
   <button class="pri" style="width:100%;margin-bottom:6px" onclick="phoneLearn()">📡 سجّل موبايل (60 ثانية)</button>
   <div class="muted" id="fstate">في الأبلكيشن اضغط "شغّل وضع التسجيل" وقرّب الموبايل.</div>
   <details style="margin-top:10px"><summary class="muted">أو اكتب الكود السري يدوي</summary>
    <div class="row" style="margin-top:8px"><input id="fk" dir="ltr" placeholder="الكود من الأبلكيشن"><button onclick="addPhone()" style="flex:none">إضافة</button></div></details>
   <div id="fl" style="margin-top:8px"></div></div>
  <div class="card admin"><h2>🔢 أكواد الأرقام</h2>
   <div class="muted">الكود يفتح الباب من صفحة الدخول (من غير حساب) أو لو اتبعت لبوت تليجرام.</div><br>
   <div class="row"><input id="kc" inputmode="numeric" placeholder="الكود (4-8 أرقام)" dir="ltr"><input id="kn" placeholder="الاسم"></div>
   <button class="pri" style="width:100%" onclick="addCode()">إضافة كود</button>
   <div id="kl" style="margin-top:8px"></div></div>
 </div>

 <div id="t-users" class="hide">
  <div class="card"><h2>بياناتي</h2>
   <label>الباسورد الحالي</label><input id="mo" type="password">
   <label>اسم مستخدم جديد (اختياري)</label><input id="mu">
   <label>باسورد جديد (اختياري)</label><input id="mp" type="password">
   <button class="pri" onclick="saveMe()">حفظ</button></div>
  <div class="card"><h2>🔑 مفتاح الاختصارات</h2>
   <p style="opacity:.75;margin:4px 0 8px">يفتح الباب بخطوة واحدة من اختصار آيفون أو ستيكر NFC أو ويدجت، من غير تسجيل دخول. اعمل يوزر لكل جهاز، فلو حاجة ضاعت تمسح يوزرها بس.</p>
   <button onclick="skey(false)">اعرض المفتاح</button> <button onclick="skey(true)">اعمل مفتاح جديد</button>
   <div id="skbox" class="hide" style="margin-top:8px"><label>المفتاح (Header اسمه X-Key على /api/open)</label><input id="skk" readonly dir="ltr" onclick="this.select()">
   <label>لينك الفتح</label><input id="sku" readonly dir="ltr" onclick="this.select()"></div></div>
  <div class="card admin"><h2>إضافة مستخدم</h2>
   <input id="nu" placeholder="اسم المستخدم"><input id="np" type="password" placeholder="الباسورد (6 على الأقل)">
   <label><input type="checkbox" id="na" class="chk">أدمن (يقدر يضيف ويمسح)</label><br><br>
   <button class="pri" onclick="addUser()">إضافة</button></div>
  <div class="card admin"><h2>المستخدمين</h2><div id="ul"></div></div>
 </div>

 <div id="t-set" class="hide">
  <div class="card admin"><h2>واي فاي البيت</h2>
   <div class="row"><select id="ss"></select><button onclick="scan()" style="flex:none">بحث</button></div>
   <label>أو اكتب اسم الشبكة</label><input id="sn" dir="ltr">
   <label>باسورد الشبكة</label><input id="sp" type="password" placeholder="سيبه فاضي لو مش هتغيره">
   <details style="margin-top:8px"><summary class="muted">IP ثابت (اختياري)</summary>
   <div class="row"><div style="flex:1"><label>IP</label><input id="sip" dir="ltr" placeholder="192.168.1.201"></div><div style="flex:1"><label>Gateway</label><input id="sgw" dir="ltr" placeholder="192.168.1.1"></div></div>
   <div class="row"><div style="flex:1"><label>Subnet</label><input id="ssn" dir="ltr" placeholder="255.255.255.0"></div><div style="flex:1"><label>DNS</label><input id="sdns" dir="ltr" placeholder="زي الـ Gateway"></div></div>
   <div class="muted">عشان البوابة تفضل على نفس العنوان حتى لو الكهربا فصلت. سيبه فاضي عشان الراوتر يديها IP لوحده.<br>• اختار رقم بعيد زي .201، وأول 3 أرقام زي الراوتر بالظبط.<br>• الـ Gateway = عنوان الراوتر (غالبًا 192.168.1.1 أو 192.168.0.1).<br>• أضمن حاجة: احجز IP للبوابة من صفحة الراوتر (DHCP Reservation).</div>
   <button onclick="sipFill()" style="margin-top:6px">املاها من الشبكة الحالية</button></details>
   <div class="muted">بعد الحفظ البوردة هتعيد التشغيل وتدخل على الشبكة.</div><br>
   <button class="pri" onclick="saveWifi()">حفظ واتصال</button></div>
  <div class="card admin"><h2>الباب والريلاي</h2>
   <label>مدة الفتح (ملي ثانية)</label><input id="pu" type="number" min="200" max="10000">
   <label><input type="checkbox" id="bz" class="chk">🔔 فيه بازر متوصل (D0)</label><br>
   <label><input type="checkbox" id="r2" class="chk">تشغيل الريلاي التاني</label><br>
   <label>اسم زرار الريلاي التاني</label><input id="r2l">
   <label>باسورد نقطة واي فاي البوردة (8 على الأقل)</label><input id="ap" type="password" placeholder="سيبه فاضي لو مش هتغيره">
   <button class="pri" onclick="saveSet()">حفظ</button></div>
  <div class="card admin"><h2>📡 القارئ البعيد (D1 mini)</h2>
   <div class="muted">لو القارئ بعيد عن البوردة: بوردة D1 mini جنب الباب بتكلم البوردة دي من غير سلك. اكتب اسم، ودوس "اربط"، وبعدين شغّل بوردة القارئ في خلال دقيقة.</div><br>
   <label>اسم القارئ</label><input id="rdn" placeholder="باب العمارة">
   <button onclick="pairReader()">اربط قارئ جديد</button>
   <div id="rds" class="muted" style="margin-top:8px"></div><div id="rdl" style="margin-top:8px"></div></div>
  <div class="card admin"><h2>🏠 أبلكيشن بيتي (MQTT)</h2>
   <div class="muted">عشان البوابة تظهر في أبلكيشن "بيتي" وتفتحها من أي مكان. نفس بيانات السيرفر اللي في الأبلكيشن (HiveMQ مثلاً).</div><br>
   <label><input type="checkbox" id="mqo" class="chk">شغّل MQTT</label><br><br>
   <label>السيرفر</label><input id="mqh" dir="ltr" placeholder="xxxx.s1.eu.hivemq.cloud">
   <div class="row"><div><label>البورت</label><input id="mqp" dir="ltr" type="number" value="8883"></div><div><label><input type="checkbox" id="mqt" class="chk" checked>TLS</label></div></div>
   <label>اليوزر</label><input id="mqu" dir="ltr"><label>الباسورد</label><input id="mqw" dir="ltr" type="password" placeholder="سيبه فاضي لو مش هتغيّره">
   <label>Prefix</label><input id="mqx" dir="ltr" value="smarthome">
   <label><input type="checkbox" id="mqha" class="chk" checked>Home Assistant يشوف البوابة لوحده</label><br><br>
   <label>ntfy topic (إشعارات للموبايل من تطبيق ntfy)</label><input id="nft" dir="ltr" placeholder="فاضي = مقفول"><br>
   <button class="pri" onclick="saveMq()">حفظ</button><div id="mqs" class="muted" style="margin-top:8px"></div></div>
  <div class="card admin"><h2>🤖 بوت تليجرام</h2>
   <div id="tgst" class="muted"></div><br>
   <label>توكن البوت (من BotFather)</label><input id="tgt" dir="ltr" placeholder="123456789:AA...">
   <label><input type="checkbox" id="tge" class="chk">تشغيل البوت</label><br>
   <label><input type="checkbox" id="tgn" class="chk">ابعت للأدمنز لما الباب يتفتح أو كارت غريب يتقرّب</label><br>
   <label><input type="checkbox" id="tgg" class="chk">أي حد يبعت كود صح للبوت يفتح الباب</label><br><br>
   <button class="pri" onclick="saveTg()">حفظ واختبار</button>
   <h2 style="margin-top:18px">ربط موبايل بالبوت</h2>
   <label><input type="checkbox" id="tla" class="chk">الموبايل ده أدمن (يضيف ويمسح من تليجرام)</label><br><br>
   <button onclick="tgLink()">اعمل كود ربط</button>
   <div id="tgl" style="margin-top:10px"></div>
   <div id="tgu" style="margin-top:8px"></div>
   <br><button class="dan" onclick="tgRemove()">شيل البوت من الجهاز ده</button></div>
  <div class="card"><h2>السجل</h2><div id="lg"></div></div>
  <div class="card admin"><button class="dan" onclick="reboot()">إعادة تشغيل البوردة</button></div>
 </div>
</section>

<nav id="nav" class="hide">
 <button data-t="home" class="on">🏠<br>الرئيسية</button>
 <button data-t="cards">💳<br>الكروت</button>
 <button data-t="users">👤<br>المستخدمين</button>
 <button data-t="set">⚙️<br>الإعدادات</button>
</nav>

<script>
let T='',ADM=false,timer=null;
const $=id=>document.getElementById(id);
function store(k,v){try{if(v===undefined)return localStorage.getItem(k);if(v===null)localStorage.removeItem(k);else localStorage.setItem(k,v)}catch(e){return null}}
function toast(m){const t=$('toast');t.textContent=m;t.style.display='block';clearTimeout(t._h);t._h=setTimeout(()=>t.style.display='none',2600)}
async function api(path,data){
 const o={headers:{'X-Token':T}};
 if(data!==undefined){o.method='POST';o.body=JSON.stringify(data);o.headers['Content-Type']='application/json'}
 let r;try{r=await fetch(path,o)}catch(e){toast('البوردة مش بترد');throw e}
 const j=await r.json().catch(()=>({}));
 if(r.status==401){showLogin();throw 0}
 if(!r.ok||j.err){toast(j.err||'حصل خطأ');throw 0}
 return j}
function esc(s){return String(s).replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';')}
function showLogin(){T='';store('t',null);$('login').classList.remove('hide');$('app').classList.add('hide');$('nav').classList.add('hide');clearInterval(timer)}
async function login(){
 try{const j=await api('/api/login',{u:$('lu').value.trim(),p:$('lp').value});T=j.token;store('t',T);$('lp').value='';start()}catch(e){}}
async function logout(){try{await api('/api/logout',{})}catch(e){}showLogin()}
function tab(t){document.querySelectorAll('nav button').forEach(b=>b.classList.toggle('on',b.dataset.t==t));
 ['home','cards','users','set'].forEach(x=>$('t-'+x).classList.toggle('hide',x!=t));
 if(t=='cards'){loadCards();loadPhones();loadCodes()}if(t=='users')loadUsers();if(t=='set')loadSet()}
document.querySelectorAll('nav button').forEach(b=>b.onclick=()=>tab(b.dataset.t));
let LIP='';
async function status(){try{const s=await api('/api/status');ADM=s.admin;LIP=s.wifi?s.ip:'';
 document.querySelectorAll('.admin').forEach(e=>e.classList.toggle('hide',!ADM));
 $('hdr').textContent=s.user+(s.admin?' (أدمن)':'');
 $('r2btn').textContent='🔒 '+s.r2label;$('r2btn').classList.toggle('hide',!s.r2);
 $('st').innerHTML=`<div><span class="dot ${s.wifi?'ok':''}"></span>واي فاي البيت: ${s.wifi?esc(s.ssid)+' — '+s.ip+' ('+s.rssi+' dBm)':'مش متصل'}</div>
 <div><span class="dot ok"></span>نقطة البوردة: ${esc(s.apSsid)} — ${s.apIp}</div>
 <div>الكروت: ${s.cards} • الأكواد: ${s.codes} • الموبايلات: ${s.phones} • الوقت: ${s.time}</div><div>شغال من: ${Math.floor(s.uptime/3600)} ساعة ${Math.floor(s.uptime/60)%60} دقيقة</div>`;
 $('lastuid').textContent=s.learn?'⏳ مستني الكارت...':(s.lastUid?'آخر كارت اتقرا: '+s.lastUid:'');
 }catch(e){}}
async function openR(r){try{await api('/api/open',{relay:r});toast(r==1?'✅ الباب اتفتح':'✅ تم');if(navigator.vibrate)navigator.vibrate(80)}catch(e){}}
async function loadCards(){const l=await api('/api/cards');
 $('cl').innerHTML=l.length?l.map(c=>`<div class="item"><div><b>${esc(c.name)}${c.en?'':' (موقوف)'}</b><small>${c.uid}</small></div>
 ${ADM?`<div class="row" style="flex:none"><button onclick="cardUp('${c.uid}',{en:${!c.en}})">${c.en?'إيقاف':'تشغيل'}</button><button class="dan" onclick="if(confirm('مسح الكارت؟'))cardUp('${c.uid}',{del:true})">مسح</button></div>`:''}</div>`).join(''):'<div class="muted">مفيش كروت لسه</div>'}
async function cardUp(uid,o){try{await api('/api/cards/update',Object.assign({uid},o));loadCards()}catch(e){}}
async function addCard(){try{await api('/api/cards/add',{uid:$('cu').value,name:$('cn').value});$('cu').value='';$('cn').value='';toast('اتضاف');loadCards()}catch(e){}}
async function learn(){try{await api('/api/cards/learn',{name:$('cn').value});toast('قرّب الكارت دلوقتي');let n=0;
 const w=setInterval(async()=>{await status();if(++n>16||!$('lastuid').textContent.startsWith('⏳')){clearInterval(w);$('cn').value='';loadCards()}},2000)}catch(e){}}
async function guestCode(){try{await api('/api/code',{code:$('gc').value});$('gc').value='';toast('✅ الباب اتفتح');if(navigator.vibrate)navigator.vibrate(80)}catch(e){}}
$('gc').addEventListener('keydown',e=>{if(e.key=='Enter')guestCode()});
async function loadCodes(){if(!ADM)return;const l=await api('/api/codes');
 $('kl').innerHTML=l.length?l.map(c=>`<div class="item"><div><b>${esc(c.name)}${c.en?'':' (موقوف)'}</b><small>${esc(c.code)}</small></div>
 <div class="row" style="flex:none"><button onclick="codeUp('${c.code}',{en:${!c.en}})">${c.en?'إيقاف':'تشغيل'}</button><button class="dan" onclick="if(confirm('مسح الكود؟'))codeUp('${c.code}',{del:true})">مسح</button></div></div>`).join(''):'<div class="muted">مفيش أكواد</div>'}
async function codeUp(code,o){try{await api('/api/codes/update',Object.assign({code},o));loadCodes()}catch(e){}}
async function addCode(){try{await api('/api/codes/add',{code:$('kc').value.trim(),name:$('kn').value});$('kc').value=$('kn').value='';toast('اتضاف');loadCodes()}catch(e){}}
async function loadPhones(){if(!ADM)return;const r=await api('/api/phones');
 $('fstate').textContent=r.learn?'⏳ مستني الموبايل... قرّبه من القارئ دلوقتي':'في الأبلكيشن اضغط "شغّل وضع التسجيل" وقرّب الموبايل.';
 $('fl').innerHTML=r.list.length?r.list.map(f=>`<div class="item"><div><b>${esc(f.name)}${f.en?'':' (موقوف)'}</b><small>ID ${esc(f.id)}</small></div>
 <div class="row" style="flex:none"><button onclick="phoneUp('${esc(f.id)}',{en:${!f.en}})">${f.en?'إيقاف':'تشغيل'}</button><button class="dan" onclick="if(confirm('مسح الموبايل؟'))phoneUp('${esc(f.id)}',{del:true})">مسح</button></div></div>`).join(''):'<div class="muted">مفيش موبايلات</div>';return r.learn}
async function phoneUp(id,o){try{await api('/api/phones/update',Object.assign({id},o));loadPhones()}catch(e){}}
async function addPhone(){try{await api('/api/phones/add',{key:$('fk').value.trim(),name:$('fn').value});$('fk').value=$('fn').value='';toast('اتضاف');loadPhones()}catch(e){}}
async function phoneLearn(){try{await api('/api/phones/learn',{name:$('fn').value});toast('قرّب الموبايل دلوقتي');let n=0;
 const w=setInterval(async()=>{let on=false;try{on=await loadPhones()}catch(e){}if(++n>31||!on){clearInterval(w);$('fn').value=''}},2000)}catch(e){}}
async function loadTg(){if(!ADM)return;const t=await api('/api/tg');
 $('tge').checked=t.enabled;$('tgn').checked=t.notify;$('tgg').checked=t.guest;
 $('tgst').innerHTML=!t.hasToken?'مفيش بوت متضاف. اعمل بوت من @BotFather وحط التوكن هنا.':(t.enabled?(t.online?'🟢 شغال':'🟡 بيحاول يتصل (محتاج واي فاي البيت)'):'⚪ متوقف')+(t.bot?' — @'+esc(t.bot):'');
 $('tgl').innerHTML=t.link?`<div class="card" style="margin:0;background:#0f172a">ابعت للبوت من الموبايل الجديد:<div style="font-size:24px;font-weight:700;direction:ltr;text-align:center;margin:8px 0">/link ${esc(t.link)}</div><div class="muted">الكود شغال ${Math.ceil(t.linkLeft/60)} دقايق${t.linkAdmin?' • هيتربط كأدمن':''}</div></div>`:'';
 $('tgu').innerHTML=t.users.length?t.users.map(u=>`<div class="item"><div><b>${esc(u.name)}</b><small>${u.admin?'أدمن':'فتح بس'} • ${esc(u.id)}</small></div><button class="dan" onclick="tgDel('${esc(u.id)}')">شيل</button></div>`).join(''):'<div class="muted">مفيش موبايلات مربوطة</div>'}
async function saveTg(){const o={enabled:$('tge').checked,notify:$('tgn').checked,guest:$('tgg').checked};if($('tgt').value.trim())o.token=$('tgt').value.trim();
 toast('بيختبر البوت...');try{const r=await api('/api/tg',o);$('tgt').value='';toast(r.warn||(r.bot?'✅ البوت شغال: @'+r.bot:'اتحفظ'));loadTg()}catch(e){}}
async function tgLink(){try{await api('/api/tg/link',{admin:$('tla').checked});loadTg()}catch(e){}}
async function tgDel(id){if(!confirm('شيل الموبايل ده من البوت؟'))return;try{await api('/api/tg/del',{id});loadTg()}catch(e){}}
async function tgRemove(){if(!confirm('هيتمسح التوكن وكل الموبايلات المربوطة. متأكد؟'))return;try{await api('/api/tg',{removeToken:true});toast('اتشال');loadTg()}catch(e){}}
async function loadUsers(){if(!ADM)return;const l=await api('/api/users');
 $('ul').innerHTML=l.map(u=>`<div class="item"><div><b>${esc(u.name)}</b><small>${u.admin?'أدمن':'فتح بس'}</small></div><button class="dan" onclick="delUser('${esc(u.name)}')">مسح</button></div>`).join('')}
async function addUser(){try{await api('/api/users/add',{u:$('nu').value,p:$('np').value,admin:$('na').checked});$('nu').value=$('np').value='';toast('اتضاف');loadUsers()}catch(e){}}
async function delUser(n){if(!confirm('مسح '+n+'؟'))return;try{await api('/api/users/del',{u:n});loadUsers()}catch(e){}}
async function skey(n){if(n&&!confirm('المفتاح القديم هيبطل. متأكد؟'))return;try{const r=await api('/api/skey',{new:n});$('skk').value=r.key;$('sku').value=r.url;$('skbox').classList.remove('hide');if(n)toast('اتعمل مفتاح جديد')}catch(e){}}
async function saveMe(){try{await api('/api/me',{old:$('mo').value,newUser:$('mu').value,newPass:$('mp').value});$('mo').value=$('mu').value=$('mp').value='';toast('اتحفظ');status()}catch(e){}}
async function loadReaders(){const r=await api('/api/readers');
 $('rds').textContent=r.pairing?'⏳ مستني القارئ... شغّل بوردة القارئ دلوقتي':(r.list.length?'':'مفيش قارئ بعيد متربط');
 $('rdl').innerHTML=r.list.map(x=>`<div class="item"><div><b>${esc(x.name)}</b><small>${x.online?'🟢 متصل':'⚪ مش متصل'} • ${esc(x.id)}</small></div><button class="dan" onclick="delReader('${esc(x.id)}')">شيل</button></div>`).join('');return r.pairing}
async function pairReader(){try{await api('/api/readers/pair',{name:$('rdn').value});toast('شغّل بوردة القارئ دلوقتي');let n=0;
 const w=setInterval(async()=>{let on=false;try{on=await loadReaders()}catch(e){}if(++n>31||!on){clearInterval(w);$('rdn').value=''}},2000)}catch(e){}}
async function delReader(id){if(!confirm('شيل القارئ ده؟'))return;try{await api('/api/readers/del',{id});loadReaders()}catch(e){}}
async function loadMq(){const m=await api('/api/mqtt');$('mqo').checked=m.on;$('mqh').value=m.host;$('mqp').value=m.port;$('mqt').checked=m.tls;$('mqu').value=m.user;$('mqx').value=m.prefix;$('mqha').checked=m.ha!==false;$('nft').value=m.ntfy||'';
 $('mqs').textContent=m.on?(m.connected?'🟢 متصل. اسم الجهاز في الأبلكيشن: '+m.id:'🟡 بيحاول يتصل (محتاج واي فاي البيت)'):'⚪ مقفول'}
async function saveMq(){const o={on:$('mqo').checked,host:$('mqh').value.trim(),port:+$('mqp').value,tls:$('mqt').checked,user:$('mqu').value.trim(),prefix:$('mqx').value.trim(),ha:$('mqha').checked,ntfy:$('nft').value.trim()};if($('mqw').value)o.pass=$('mqw').value;
 try{await api('/api/mqtt',o);$('mqw').value='';toast('اتحفظ');setTimeout(loadMq,4000)}catch(e){}}
async function loadSet(){const g=await api('/api/log');$('lg').innerHTML=g.map(x=>`<div class="log"><span>${x.t}</span>${esc(x.m)}</div>`).join('')||'<div class="muted">فاضي</div>';
 if(!ADM)return;loadTg();loadReaders();loadMq();const s=await api('/api/settings');$('sn').value=s.ssid;$('sip').value=s.sip||'';$('sgw').value=s.sgw||'';$('ssn').value=s.ssn||'';$('sdns').value=s.sdns||'';$('pu').value=s.pulse;$('r2').checked=s.r2;$('r2l').value=s.r2label;$('bz').checked=!!s.beep}
async function scan(){toast('بيدور على الشبكات...');const l=await api('/api/scan');
 $('ss').innerHTML='<option value="">اختار شبكة</option>'+l.sort((a,b)=>b.rssi-a.rssi).map(n=>`<option>${esc(n.ssid)}</option>`).join('');
 $('ss').onchange=()=>{if($('ss').value)$('sn').value=$('ss').value}}
function sipFill(){const ip=(LIP||'').split('.');if(ip.length!=4)return toast('البوابة لازم تكون متوصلة بواي فاي البيت الأول');const n=ip.slice(0,3).join('.');$('sip').value=n+'.201';$('sgw').value=n+'.1';$('ssn').value='255.255.255.0';$('sdns').value=n+'.1'}
async function saveWifi(){try{await api('/api/settings',{ssid:$('sn').value,wpass:$('sp').value,sip:$('sip').value.trim(),sgw:$('sgw').value.trim(),ssn:$('ssn').value.trim(),sdns:$('sdns').value.trim()});toast('البوردة بتعيد التشغيل... ادخل تاني بعد دقيقة')}catch(e){}}
async function saveSet(){const o={pulse:+$('pu').value,r2:$('r2').checked,r2label:$('r2l').value,beep:$('bz').checked};if($('ap').value)o.apPass=$('ap').value;
 try{await api('/api/settings',o);$('ap').value='';toast('اتحفظ');status()}catch(e){}}
async function reboot(){if(confirm('إعادة تشغيل؟'))try{await api('/api/reboot',{});toast('بتعيد التشغيل')}catch(e){}}
function start(){$('login').classList.add('hide');$('app').classList.remove('hide');$('nav').classList.remove('hide');status();clearInterval(timer);timer=setInterval(status,5000)}
$('lp').addEventListener('keydown',e=>{if(e.key=='Enter')login()});
T=store('t')||'';if(T)start();else showLogin();
</script></body></html>)HTML";
