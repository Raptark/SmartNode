'use strict';
// SmartNode - ابلكيشن الموبايل
// بيتصل بسيرفر MQTT ويكتشف كل بوردات SmartNode اللي على نفس الـ prefix ويتحكم فيها.

const $ = id => document.getElementById(id);
const esc = s => String(s == null ? '' : s).replace(/[&<>"']/g, m => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[m]));
const LS = {
  get(k, d) { try { const v = localStorage.getItem(k); return v ? JSON.parse(v) : d; } catch (e) { return d; } },
  set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} }
};

let S = LS.get('sn_settings', null);          // {url,user,pass,prefix}
let events = LS.get('sn_events', []);
let notifyOn = LS.get('sn_notify', false);
let client = null, curTab = 'home', openDev = null, E = null; // E = نسخة الإعدادات اللي بتتعدل
const devices = {};                            // id -> {id, info, online, states, lastEv, cfg}
// جوه الـ APK (Capacitor) بنستخدم إشعارات أندرويد الحقيقية
const NATIVE = !!(window.Capacitor && window.Capacitor.isNativePlatform && window.Capacitor.isNativePlatform());
const LocalNotif = NATIVE && window.Capacitor.Plugins ? window.Capacitor.Plugins.LocalNotifications : null;
const FLASH_URL = window.SN_FLASH_URL !== undefined ? window.SN_FLASH_URL : 'flash/';
let notifSeq = 1;

// ------------------------------------------------------------------ تعريفات المكونات (نفس اللي في الفيرموير)
const TYPES = {
  relay: ['ريلاي (نور / أجهزة / قفل)', ['pin', 'inverted', 'open_drain', 'default_on', 'pulse_ms']],
  button: ['زرار ضغط', ['pin', 'pullup', 'inverted', 'long_ms']],
  switch: ['سويتش حائط', ['pin', 'pullup', 'inverted']],
  pir: ['حساس حركة PIR', ['pin', 'timeout', 'inverted']],
  binary: ['حساس رقمي: باب / مياه / لهب / دخان / اهتزاز', ['pin', 'class', 'pullup', 'inverted']],
  analog: ['حساس أنالوج: ضوء / غاز / تربة / مستوى مياه / مطر', ['pin', 'class', 'invert', 'high', 'low', 'hyst', 'interval']],
  dht: ['حرارة ورطوبة DHT', ['pin', 'model', 'watch', 'high', 'low', 'hyst', 'interval']],
  ds18b20: ['حرارة DS18B20', ['pin', 'high', 'low', 'hyst', 'interval']],
  bh1750: ['شدة إضاءة BH1750', ['sda', 'scl', 'high', 'low', 'interval']],
  ultrasonic: ['مسافة / مستوى خزان', ['trig', 'echo', 'high', 'low', 'interval']],
  dimmer: ['ليد / إضاءة متدرجة', ['pin', 'inverted']],
  buzzer: ['بازر إنذار', ['pin', 'passive', 'freq', 'inverted']],
  rfid: ['قارئ كروت RFID', ['ss', 'rst', 'allowed']]
};
const ALIAS = { ws2812: 'dimmer', servo: 'relay', light: 'relay', motion: 'pir', door: 'binary', reed: 'binary', water: 'binary', flame: 'binary', smoke: 'binary', vibration: 'binary', ldr: 'analog', gas: 'analog', soil: 'analog', water_level: 'analog', rain: 'analog', dht11: 'dht', dht22: 'dht', hcsr04: 'ultrasonic', led: 'dimmer', pwm: 'dimmer', rc522: 'rfid' };
const base = t => ALIAS[t] || t;
const F = { pin: ['GPIO', 'n'], open_drain: ['ريلاي 5V على بوردة 3.3V (Open-drain)', 'b'], inverted: ['عكس الإشارة (Active LOW)', 'b'], default_on: ['يشتغل أول ما الجهاز يفتح', 'b'], pulse_ms: ['يقفل لوحده بعد (ms)', 'n'], pullup: ['Pull-up داخلي', 'b'], long_ms: ['مدة الضغطة الطويلة (ms)', 'n'], timeout: ['يفضل ON بعد آخر حركة (ثانية)', 'n'], class: ['النوع (door, water, flame, smoke, gas, ldr, soil...)', 't'], invert: ['اعكس النسبة', 'b'], high: ['الحد الأعلى ← HIGH', 'n'], low: ['الحد الأدنى ← LOW', 'n'], hyst: ['هامش الرجوع', 'n'], interval: ['يقرا كل (ms)', 'n'], model: ['الموديل (11 أو 22)', 'n'], watch: ['الحدود على: temperature أو humidity', 't'], sda: ['SDA', 'n'], scl: ['SCL', 'n'], trig: ['TRIG', 'n'], echo: ['ECHO', 'n'], passive: ['بازر Passive', 'b'], freq: ['التردد Hz', 'n'], ss: ['SS pin', 'n'], rst: ['RST pin', 'n'], allowed: ['الكروت المسموحة (UID مفصولة بـ ,)', 't'] };
const EV = { relay: ['ON', 'OFF'], button: ['PRESS', 'DOUBLE', 'LONG'], switch: ['ON', 'OFF'], pir: ['ON', 'OFF'], binary: ['ON', 'OFF'], analog: ['HIGH', 'LOW', 'NORMAL'], dht: ['HIGH', 'LOW', 'NORMAL'], ds18b20: ['HIGH', 'LOW', 'NORMAL'], bh1750: ['HIGH', 'LOW', 'NORMAL'], ultrasonic: ['HIGH', 'LOW', 'NORMAL'], dimmer: ['ON', 'OFF'], buzzer: [], rfid: ['GRANTED', 'DENIED', 'CARD'] };
const CMD = { relay: ['ON', 'OFF', 'TOGGLE'], dimmer: ['ON', 'OFF', 'TOGGLE', '25', '50', '100'], buzzer: ['BEEP', 'ALARM', 'ON', 'OFF'] };
const EVN = { ON: 'شغال / مفتوح / في حركة', OFF: 'مقفول / مفيش', PRESS: 'ضغطة', DOUBLE: 'ضغطتين', LONG: 'ضغطة طويلة', HIGH: 'عدّى الحد الأعلى', LOW: 'نزل تحت الحد الأدنى', NORMAL: 'رجع طبيعي', GRANTED: 'كارت مسموح', DENIED: 'كارت مرفوض', CARD: 'أي كارت', '*': 'أي حدث', TOGGLE: 'اعكس الحالة', BEEP: 'صفارة قصيرة', ALARM: 'إنذار متقطع' };
const lbl = k => EVN[k] ? `${EVN[k]} (${k})` : k;
const ICONS = { ws2812: '🌈', servo: '🪟', keypad: '🔢', ir_rx: '📡', ir_tx: '📺', bme280: '🌡️', pzem: '⚡', flow: '🚰', relay: '💡', light: '💡', dimmer: '🔆', button: '🔘', switch: '🎚️', pir: '🚶', door: '🚪', reed: '🚪', water: '💧', flame: '🔥', smoke: '💨', vibration: '📳', gas: '⚠️', ldr: '🌗', soil: '🌱', water_level: '🛢️', rain: '🌧️', dht: '🌡️', ds18b20: '🌡️', bh1750: '☀️', ultrasonic: '📏', buzzer: '🔔', rfid: '💳', binary: '⏺️', analog: '📈' };
const icon = t => ICONS[t] || ICONS[base(t)] || '⚙️';

// مشاريع جاهزة (e = ESP32)
const TPL = {
  light: ['مفتاح نور ذكي', e => ({ c: [{ type: 'relay', id: 'light1', name: 'النور', pin: e ? 26 : 5 }, { type: 'button', id: 'btn1', name: 'زرار النور', pin: e ? 27 : 4, pullup: true }], r: [['btn1', 'PRESS', 'light1', 'TOGGLE']] })],
  motion: ['نور بحساس حركة', e => ({ c: [{ type: 'pir', id: 'pir1', name: 'حساس الحركة', pin: e ? 33 : 14, timeout: 60 }, { type: 'relay', id: 'mlight', name: 'نور الطرقة', pin: e ? 26 : 5 }], r: [['pir1', 'ON', 'mlight', 'ON'], ['pir1', 'OFF', 'mlight', 'OFF']] })],
  gas: ['إنذار غاز', e => ({ c: [{ type: 'gas', id: 'gas1', name: 'حساس الغاز', pin: e ? 34 : 17, high: 40, hyst: 5 }, { type: 'buzzer', id: 'gas_bz', name: 'إنذار الغاز', pin: e ? 25 : 13 }], r: [['gas1', 'HIGH', 'gas_bz', 'ALARM'], ['gas1', 'NORMAL', 'gas_bz', 'OFF']] })],
  leak: ['إنذار تسريب مياه', e => ({ c: [{ type: 'water', id: 'leak1', name: 'حساس المياه', pin: e ? 32 : 12, inverted: true }, { type: 'buzzer', id: 'leak_bz', name: 'إنذار المياه', pin: e ? 25 : 13 }], r: [['leak1', 'ON', 'leak_bz', 'ALARM'], ['leak1', 'OFF', 'leak_bz', 'OFF']] })],
  door: ['قفل باب بالكارت', e => ({ c: [{ type: 'rfid', id: 'rfid1', name: 'قارئ الكروت', ss: e ? 5 : 15, rst: e ? 22 : 16, allowed: [] }, { type: 'relay', id: 'lock1', name: 'القفل', pin: e ? 26 : 5, pulse_ms: 3000 }, { type: 'buzzer', id: 'door_bz', name: 'بازر الباب', pin: e ? 25 : 4 }], r: [['rfid1', 'GRANTED', 'lock1', 'ON'], ['rfid1', 'GRANTED', 'door_bz', 'BEEP'], ['rfid1', 'DENIED', 'door_bz', 'ALARM']] })],
  fan: ['مروحة بالحرارة', e => ({ c: [{ type: 'dht22', id: 'dht1', name: 'الحرارة', pin: e ? 4 : 2, high: 30, hyst: 1 }, { type: 'relay', id: 'fan1', name: 'المروحة', pin: e ? 27 : 5 }], r: [['dht1', 'HIGH', 'fan1', 'ON'], ['dht1', 'NORMAL', 'fan1', 'OFF']] })],
  night: ['نور بالليل (LDR)', e => ({ c: [{ type: 'ldr', id: 'ldr1', name: 'حساس الضوء', pin: e ? 35 : 17, low: 30, hyst: 5 }, { type: 'relay', id: 'nlight', name: 'نور خارجي', pin: e ? 26 : 5 }], r: [['ldr1', 'LOW', 'nlight', 'ON'], ['ldr1', 'NORMAL', 'nlight', 'OFF']] })],
  tank: ['موتور مياه بالخزان', e => ({ c: [{ type: 'ultrasonic', id: 'tank1', name: 'مستوى الخزان', trig: e ? 18 : 12, echo: e ? 19 : 14, high: 80, low: 20 }, { type: 'relay', id: 'pump1', name: 'الموتور', pin: e ? 26 : 5 }], r: [['tank1', 'HIGH', 'pump1', 'ON'], ['tank1', 'LOW', 'pump1', 'OFF']] })]
};

// ------------------------------------------------------------------ عرض القيم
function fmt(c, s) {
  if (!s || !Object.keys(s).length) return '--';
  if (s.error) return 'خطأ في القراءة';
  const t = c.type, b = base(t);
  if (s.temperature != null) return s.temperature + '°' + (s.humidity != null ? ' · ' + s.humidity + '%' : '');
  if (s.distance != null) return s.distance + ' سم';
  if (s.power != null) return s.power + 'W · ' + s.energy + 'kWh';
  if (s.flow != null) return s.flow + ' L/min';
  if (s.angle != null) return s.state === 'ON' ? 'مفتوح' : 'مقفول';
  if (t === 'ir_rx') return s.code || 'وجّه الريموت';
  if (s.lux != null) return s.lux + ' lux';
  if (b === 'analog') return (s.value != null ? s.value + '%' : '--') + (s.zone === 'HIGH' ? ' · عالي' : s.zone === 'LOW' ? ' · واطي' : '');
  if (b === 'dimmer') return s.state === 'ON' ? s.brightness + '%' : 'مقفول';
  if (b === 'rfid') return s.uid ? ({ GRANTED: 'مسموح', DENIED: 'مرفوض', CARD: 'كارت' }[s.state] || s.state) + ' · ' + s.uid : 'مستني كارت';
  if (b === 'buzzer') return { OFF: 'ساكت', ON: 'شغال', BEEP: 'بيصفّر', ALARM: 'إنذار' }[s.mode] || s.mode || '--';
  const ST = { door: ['مفتوح', 'مقفول'], reed: ['مفتوح', 'مقفول'], water: ['في مياه!', 'ناشف'], flame: ['في نار!', 'مفيش'], smoke: ['في دخان!', 'مفيش'], vibration: ['في اهتزاز', 'هادي'], pir: ['في حركة', 'مفيش حركة'], motion: ['في حركة', 'مفيش حركة'], relay: ['شغال', 'مقفول'], light: ['شغال', 'مقفول'], button: ['مضغوط', 'سايب'], switch: ['ON', 'OFF'] };
  const m = ST[t] || ST[b];
  if (m) return s.state === 'ON' ? m[0] : m[1];
  return s.state || '--';
}
function alarmState(type, s) {
  if (!s) return false;
  if ((type === 'gas' || type === 'smoke') && s.zone === 'HIGH') return true;
  if (['smoke', 'flame', 'water', 'vibration'].includes(type) && s.state === 'ON') return true;
  return false;
}
function isAlarmEvent(type, ev) {
  if (type === 'gas' || type === 'smoke') return ev === 'HIGH' || ev === 'ON';
  if (['flame', 'water', 'vibration'].includes(type)) return ev === 'ON';
  if (base(type) === 'rfid') return ev === 'DENIED';
  return false;
}
function evText(type, ev) {
  const M = { gas: { HIGH: 'تسريب غاز!', NORMAL: 'الغاز رجع طبيعي' }, smoke: { ON: 'في دخان!', HIGH: 'في دخان!', OFF: 'الدخان راح' }, flame: { ON: 'في نار!', OFF: 'النار انطفت' }, water: { ON: 'تسريب مياه!', OFF: 'المياه نشفت' }, door: { ON: 'الباب اتفتح', OFF: 'الباب اتقفل' }, reed: { ON: 'اتفتح', OFF: 'اتقفل' }, pir: { ON: 'في حركة', OFF: 'الحركة وقفت' }, relay: { ON: 'اشتغل', OFF: 'اتقفل' }, dimmer: { ON: 'اشتغل', OFF: 'اتقفل' }, rfid: { GRANTED: 'دخول بكارت مسموح', DENIED: 'محاولة دخول بكارت مرفوض!', CARD: 'اتقرا كارت' }, button: { PRESS: 'ضغطة', DOUBLE: 'ضغطتين', LONG: 'ضغطة طويلة' } };
  const b = base(type);
  return (M[type] && M[type][ev]) || (M[b] && M[b][ev]) || lbl(ev);
}
const devName = d => (d.info && d.info.name) || d.id;

// ------------------------------------------------------------------ MQTT
function setConn(st, msg) {
  const map = { on: ['ok', 'متصل'], wait: ['wait', 'بيتصل...'], off: ['', msg || 'مش متصل'] };
  const [cls, txt] = map[st] || map.off;
  $('conn').innerHTML = `<span class="dot ${cls}"></span>${esc(txt)}`;
}
function connect() {
  if (client) { try { client.end(true); } catch (e) {} client = null; }
  if (!S || !S.url) { setConn('off', 'مفيش سيرفر'); return; }
  if (typeof mqtt === 'undefined') { setConn('off', 'مكتبة MQTT مش محمّلة'); return; }
  setConn('wait');
  client = mqtt.connect(S.url, {
    username: S.user || undefined, password: S.pass || undefined,
    clientId: 'snapp-' + Math.random().toString(16).slice(2, 10),
    reconnectPeriod: 4000, connectTimeout: 10000, clean: true
  });
  client.on('connect', () => {
    setConn('on');
    const p = S.prefix;
    client.subscribe([p + '/+/info', p + '/+/status', p + '/+/+/state', p + '/+/event', p + '/+/config', p + '/+/config/result']);
  });
  client.on('reconnect', () => setConn('wait'));
  client.on('offline', () => setConn('off'));
  client.on('error', e => setConn('off', 'خطأ: ' + (e && e.message || e)));
  client.on('message', (t, m) => onMsg(t, m.toString()));
}
function pub(topic, msg, retain) {
  if (!client || !client.connected) { toast('مش متصل بالسيرفر'); return false; }
  client.publish(topic, msg, { retain: !!retain });
  return true;
}
function dev(id) { return devices[id] || (devices[id] = { id, info: null, online: false, states: {}, lastEv: {}, cfg: null }); }

function onMsg(t, m) {
  const p = S.prefix + '/';
  if (!t.startsWith(p)) return;
  const r = t.slice(p.length).split('/');
  const id = r[0];
  if (!m) { // رسالة فاضية = الجهاز اتشال
    if (r[1] === 'info') { delete devices[id]; scheduleRender(); }
    return;
  }
  let j = null; try { j = JSON.parse(m); } catch (e) {}
  const d = dev(id);
  if (r.length === 2 && r[1] === 'info' && j) d.info = j;
  else if (r.length === 2 && r[1] === 'status') d.online = m === 'online';
  else if (r.length === 2 && r[1] === 'event' && j) handleEvent(d, j);
  else if (r.length === 2 && r[1] === 'config' && j) { d.cfg = j; if (openDev === id && E === 'waiting') { E = { components: j.components || [], rules: j.rules || [] }; renderDev(); } }
  else if (r.length === 3 && r[1] === 'config' && r[2] === 'result') toast(m === 'ok' ? 'اتحفظ على الجهاز، وبيعيد التشغيل...' : 'خطأ من الجهاز: ' + m);
  else if (r.length === 3 && r[2] === 'state' && j) d.states[r[1]] = j;
  scheduleRender();
}

function handleEvent(d, j) {
  const comp = ((d.info && d.info.components) || []).find(c => c.id === j.c);
  const type = comp ? comp.type : '';
  d.lastEv[j.c] = j.e;
  if (j.s) d.states[j.c] = j.s;
  const e = { t: Date.now(), d: d.id, dn: devName(d), c: j.c, cn: j.name || j.c, e: j.e, type, alarm: isAlarmEvent(type, j.e) };
  events.unshift(e);
  events = events.slice(0, 150);
  LS.set('sn_events', events);
  if (e.alarm) alarmNotify(e);
}

function alarmNotify(e) {
  const body = `${e.cn}: ${evText(e.type, e.e)}`;
  toast(`⚠️ ${e.dn} · ${body}`, true);
  if (navigator.vibrate) navigator.vibrate([300, 100, 300, 100, 300]);
  if (notifyOn && LocalNotif) {
    LocalNotif.schedule({ notifications: [{ id: notifSeq++, title: 'تنبيه من ' + e.dn, body }] }).catch(() => {});
    return;
  }
  if (notifyOn && 'Notification' in window && Notification.permission === 'granted') {
    const opts = { body, tag: e.d + '-' + e.c, renotify: true, icon: 'icon-192.png', badge: 'icon-192.png' };
    if (navigator.serviceWorker && navigator.serviceWorker.controller) {
      navigator.serviceWorker.ready.then(r => r.showNotification('تنبيه من ' + e.dn, opts)).catch(() => {});
    } else { try { new Notification('تنبيه من ' + e.dn, opts); } catch (x) {} }
  }
}

function send(devId, compId, v) {
  if (pub(`${S.prefix}/${devId}/${compId}/set`, String(v))) {
    if (navigator.vibrate) navigator.vibrate(15);
  }
}

// ------------------------------------------------------------------ واجهة
let rq = 0;
function scheduleRender() { if (rq) return; rq = requestAnimationFrame(() => { rq = 0; render(); }); }
function render() {
  const a = document.activeElement;
  const busy = a && (a.type === 'range' || (openDev && a.closest && a.closest('#devpage') && /INPUT|SELECT|TEXTAREA/.test(a.tagName)));
  if (!busy) {
    if (curTab === 'home') renderHome();
    if (curTab === 'events') renderEvents();
    if (openDev && !(E && E !== 'waiting')) renderDev();   // وقت التعديل منرسمش تاني عشان ميضيعش اللي بتكتبه
  }
}
function go(t) {
  curTab = t;
  document.querySelectorAll('nav button').forEach(b => b.classList.toggle('on', b.dataset.t === t));
  ['home', 'events', 'settings'].forEach(x => $('tab-' + x).hidden = x !== t);
  if (t === 'settings') renderSettings();
  render();
  window.scrollTo(0, 0);
}

function tile(d, c) {
  const s = d.states[c.id] || {}, b = base(c.type);
  const on = s.state === 'ON' || s.state === 'GRANTED';
  const alarm = alarmState(c.type, s);
  const dis = d.online ? '' : 'disabled';
  const head = `<span class="ic">${icon(c.type)}</span><div class="tn">${esc(c.name)}</div><div class="tv">${esc(fmt(c, s))}</div>`;
  const id = `'${esc(d.id)}','${esc(c.id)}'`;
  if (b === 'relay') return `<button class="tile ${on ? 'on' : ''}" ${dis} onclick="send(${id},'TOGGLE')">${head}</button>`;
  if (b === 'dimmer') return `<div class="tile ${on ? 'on' : ''} ${d.online ? '' : 'off'}">${head}<input type="range" min="0" max="100" value="${s.brightness || 0}" ${dis} onchange="send(${id},this.value);this.blur()"></div>`;
  if (b === 'buzzer') return `<div class="tile ${s.mode === 'ALARM' ? 'alarm' : on ? 'on' : ''} ${d.online ? '' : 'off'}">${head}<div class="row"><button class="b s" ${dis} onclick="send(${id},'BEEP')">صفارة</button><button class="b s" ${dis} onclick="send(${id},'OFF')">إسكات</button></div></div>`;
  return `<div class="tile ${alarm ? 'alarm' : on ? 'on' : ''} ${d.online ? '' : 'off'}">${head}</div>`;
}
const devList = () => Object.values(devices).filter(d => d.info).sort((a, b) => devName(a).localeCompare(devName(b), 'ar'));

function renderHome() {
  const el = $('tab-home');
  if (!S || !S.url) {
    el.innerHTML = `<div class="empty"><div style="font-size:48px">🏠</div><h2>أهلاً بيك</h2><p>أول خطوة: اكتب بيانات سيرفر MQTT.</p><button class="b p" onclick="go('settings')">الإعدادات</button></div>`;
    return;
  }
  const list = devList();
  if (!list.length) {
    el.innerHTML = `<div class="empty"><div style="font-size:48px">📡</div><h2>لسه مفيش أجهزة</h2><p>احرق SmartNode على البوردة، واكتب في إعداداتها نفس السيرفر ونفس الـ prefix (<code>${esc(S.prefix)}</code>).</p><button class="b p" onclick="go('settings');setTimeout(()=>$('addguide').scrollIntoView(),50)">إزاي أضيف جهاز؟</button></div>`;
    return;
  }
  el.innerHTML = list.map(d => `<div class="dev"><div class="devh" onclick="openDevice('${esc(d.id)}')"><div><b>${esc(devName(d))}</b><span class="dot ${d.online ? 'ok' : ''}"></span><span class="mut">${d.online ? 'متصل' : 'مش متصل'}</span></div><span class="mut">التفاصيل ‹</span></div><div class="tiles">${(d.info.components || []).map(c => tile(d, c)).join('') || '<p class="mut">مفيش مكونات. افتح التفاصيل وضيف.</p>'}</div></div>`).join('');
}

function renderEvents() {
  const el = $('tab-events');
  if (!events.length) { el.innerHTML = '<div class="empty"><div style="font-size:48px">🔔</div><p>مفيش أحداث لسه.</p></div>'; return; }
  el.innerHTML = '<div class="card">' + events.map(e => {
    const dt = new Date(e.t);
    const tm = dt.toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' }) + ' · ' + dt.toLocaleDateString('ar-EG', { day: 'numeric', month: 'short' });
    return `<div class="ev ${e.alarm ? 'alarm' : ''}"><div style="font-size:22px">${icon(e.type)}</div><div><b>${esc(e.cn)}: ${esc(evText(e.type, e.e))}</b><div class="mut">${esc(e.dn)} · ${tm}</div></div></div>`;
  }).join('') + '</div>';
}

// ------------------------------------------------------------------ صفحة الجهاز + تعديل المكونات من بعيد
function openDevice(id) { openDev = id; E = null; $('devpage').hidden = false; renderDev(); $('devpage').scrollTop = 0; history.pushState({ dev: id }, ''); }
function closeDevice() { history.back(); }   // زرار الرجوع في الموبايل بيعمل نفس الحاجة
window.addEventListener('popstate', () => {
  if (!openDev) return;
  if (E && E !== 'waiting' && E.dirty && !confirm('في تغييرات مش محفوظة. تخرج؟')) { history.pushState({ dev: openDev }, ''); return; }
  openDev = null; E = null; $('devpage').hidden = true; render();
});
function startEdit() {
  E = 'waiting';
  pub(`${S.prefix}/${openDev}/cmd`, 'config');
  renderDev();
  setTimeout(() => { if (E === 'waiting') { E = null; toast('الجهاز مردّش. اتأكد إنه متصل.'); renderDev(); } }, 6000);
}
function renderDev() {
  const d = devices[openDev];
  if (!d) { $('devpage').innerHTML = `<header><button class="b s" onclick="closeDevice()">رجوع</button></header><div class="empty">الجهاز اتشال</div>`; return; }
  const i = d.info || {};
  let h = `<header><button class="b s" onclick="closeDevice()">→ رجوع</button><div><b>${esc(devName(d))}</b><span class="dot ${d.online ? 'ok' : ''}"></span></div></header><main>`;
  const editing = E && E !== 'waiting';
  if (!editing) h += `<div class="tiles" style="padding:0 0 12px">${(i.components || []).map(c => tile(d, c)).join('')}</div>`;
  if (!editing) h += `<div class="card"><h3>معلومات</h3><div class="mut">البوردة: ${esc(i.chip)}<br>السوفت: ${esc(i.fw)}<br>IP: <code>${esc(i.ip)}</code><br>ID: <code>${esc(d.id)}</code></div>
    <div class="row"><button class="b" onclick="pub(S.prefix+'/'+openDev+'/cmd','restart')&&toast('بيعيد التشغيل...')">إعادة تشغيل</button><button class="b d" onclick="removeDevice()">شيل من الابلكيشن</button></div></div>`;
  if (editing) h += `<p class="mut">بتعدّل إعدادات الجهاز. التغييرات مش هتتطبق غير لما تدوس "حفظ على الجهاز".</p>`;
  if (E === null) h += `<div class="card"><h3>المكونات والأوامر التلقائية</h3><p class="mut">ضيف أو شيل مكونات، أو اعمل أوامر تلقائية، من غير ما تكون جنب الجهاز.</p><div class="row"><button class="b p" ${d.online ? '' : 'disabled'} onclick="startEdit()">تعديل</button></div></div>`;
  else if (E === 'waiting') h += `<div class="card"><p class="mut">بيجيب الإعدادات من الجهاز...</p></div>`;
  else h += editorHtml(i.chip !== 'esp8266');
  $('devpage').innerHTML = h + '</main>';
  if (E && E !== 'waiting') { nFields(); rEv(); rCmd(); }
}
function removeDevice() {
  if (!confirm('تشيل الجهاز ده من الابلكيشن؟ (هيرجع تاني لو الجهاز اتصل)')) return;
  pub(`${S.prefix}/${openDev}/info`, '', true);
  pub(`${S.prefix}/${openDev}/status`, '', true);
  delete devices[openDev]; openDev = null; E = null; $('devpage').hidden = true; render(); history.back();
}

function editorHtml(e32) {
  const cs = E.components, opt = list => list.map(c => `<option value="${esc(c.id)}">${esc(c.name)} (${esc(c.id)})</option>`).join('');
  return `<div class="card"><h3>مشاريع جاهزة</h3><div class="row">${Object.entries(TPL).map(([k, v]) => `<button class="b s" onclick="addTpl('${k}',${e32})">${v[0]}</button>`).join('')}</div></div>
  <div class="card"><h3>إضافة مكون</h3>
    <label>النوع</label><select id="ntype" onchange="nFields()">${Object.entries(TYPES).map(([k, v]) => `<option value="${k}">${v[0]}</option>`).join('')}</select>
    <label>المعرّف (إنجليزي)</label><input id="nid" dir="ltr"><label>الاسم</label><input id="nname" placeholder="نور الصالة">
    <div id="nfields"></div><div class="row"><button class="b p" onclick="addComp()">إضافة</button></div></div>
  <div class="card"><h3>المكونات</h3>${cs.length ? cs.map((c, i) => `<div class="item"><div>${icon(c.type)} <b>${esc(c.name || c.id)}</b><span class="tag">${esc(c.id)}</span><div class="mut">${pins(c)}</div></div><button class="b s d" onclick="delComp(${i})">حذف</button></div>`).join('') : '<p class="mut">مفيش</p>'}</div>
  <div class="card"><h3>أمر تلقائي جديد</h3>
    <label>لما</label><select id="rw" onchange="rEv()">${opt(cs)}</select><label>يحصل</label><select id="re"></select>
    <label>نفّذ على</label><select id="rd" onchange="rCmd()">${opt(cs.filter(c => CMD[base(c.type)]))}</select><label>الأمر</label><select id="rc"></select>
    <div class="row"><button class="b p" onclick="addRule()">إضافة</button></div>
    ${E.rules.map((r, i) => `<div class="item"><div>لما <b>${nm(r.when)}</b>: ${lbl(r.event || '*')}<br>← <b>${nm(r.do)}</b>: ${lbl(r.cmd)}</div><button class="b s d" onclick="E.rules.splice(${i},1);E.dirty=1;renderDev()">حذف</button></div>`).join('')}</div>
  <div class="row" style="position:sticky;bottom:0;background:var(--bg);padding:10px 0"><button class="b p" onclick="saveDevCfg()">حفظ على الجهاز</button><button class="b" onclick="E=null;renderDev()">إلغاء</button></div>`;
}
const findC = id => E.components.find(x => x.id === id);
const nm = id => { const c = findC(id); return esc(c ? c.name : id); };
const ctype = id => { const c = findC(id); return c ? base(c.type) : ''; };
const pins = c => ['pin', 'sda', 'scl', 'trig', 'echo', 'ss', 'rst'].filter(k => c[k] != null).map(k => k + ':' + c[k]).join(' ');
function uniq(t) { let i = 1; while (E.components.some(c => c.id === t + i)) i++; return t + i; }
function nFields() {
  const t = $('ntype').value;
  $('nfields').innerHTML = TYPES[t][1].map(f => { const [l, k] = F[f]; return k === 'b' ? `<label><input type="checkbox" id="f_${f}"> ${l}</label>` : `<label>${l}</label><input id="f_${f}" ${k === 'n' ? 'type="number" inputmode="numeric"' : 'dir="ltr"'}>`; }).join('');
  if ($('f_pullup')) $('f_pullup').checked = (t === 'button' || t === 'switch');
  $('nid').value = uniq(t);
}
function addComp() {
  const t = $('ntype').value, id = $('nid').value.trim();
  if (!/^[A-Za-z0-9_]+$/.test(id)) return alert('المعرّف لازم يكون حروف إنجليزي وأرقام و _ بس');
  if (findC(id)) return alert('المعرّف ده موجود');
  const o = { type: t, id, name: $('nname').value.trim() || id };
  for (const f of TYPES[t][1]) {
    const e = $('f_' + f), k = F[f][1];
    if (k === 'b') o[f] = e.checked;
    else if (e.value !== '') o[f] = f === 'allowed' ? e.value.split(',').map(x => x.trim()).filter(Boolean) : (k === 'n' ? Number(e.value) : e.value.trim());
  }
  for (const p of ['pin', 'trig', 'echo']) if (TYPES[t][1].includes(p) && o[p] == null) return alert('لازم تحدد ' + p);
  E.components.push(o); E.dirty = 1; renderDev();
}
function delComp(i) { const id = E.components[i].id; E.components.splice(i, 1); E.rules = E.rules.filter(r => r.when !== id && r.do !== id); E.dirty = 1; renderDev(); }
function rEv() { const t = ctype($('rw').value); $('re').innerHTML = [...(EV[t] || []), '*'].map(e => `<option value="${e}">${lbl(e)}</option>`).join(''); }
function rCmd() { const t = ctype($('rd').value); $('rc').innerHTML = (CMD[t] || []).map(e => `<option value="${e}">${lbl(e)}</option>`).join(''); }
function addRule() {
  if (!$('rw').value || !$('rd').value) return alert('ضيف مكونات الأول');
  E.rules.push({ when: $('rw').value, event: $('re').value, do: $('rd').value, cmd: $('rc').value }); E.dirty = 1; renderDev();
}
function addTpl(k, e32) {
  const t = TPL[k][1](e32);
  for (const c of t.c) if (findC(c.id)) return alert('المكون ' + c.id + ' موجود بالفعل');
  E.components.push(...t.c);
  for (const r of t.r) E.rules.push({ when: r[0], event: r[1], do: r[2], cmd: r[3] });
  E.dirty = 1; renderDev(); toast('اتضاف. راجع البنات وبعدين احفظ.');
}
function saveDevCfg() {
  if (!confirm('الجهاز هيعيد التشغيل عشان يطبّق الإعدادات. تكمل؟')) return;
  if (pub(`${S.prefix}/${openDev}/config/set`, JSON.stringify({ components: E.components, rules: E.rules }))) { E = null; renderDev(); }
}

// ------------------------------------------------------------------ الإعدادات
function renderSettings() {
  const s = S || {};
  $('s_url').value = s.url || ''; $('s_user').value = s.user || ''; $('s_pass').value = s.pass || ''; $('s_prefix').value = s.prefix || 'smarthome';
  $('nbtn').textContent = notifyOn ? 'الإشعارات شغالة · اقفلها' : 'شغّل الإشعارات';
  let host = '', tls = true;
  try { const u = new URL(s.url); host = u.hostname; tls = u.protocol === 'wss:'; } catch (e) {}
  $('addguide').innerHTML = `<h3>إضافة جهاز جديد</h3><ol>
    <li>احرق SmartNode على البوردة من ${FLASH_URL ? `<a href="${esc(FLASH_URL)}" target="_blank" style="color:var(--ac)">صفحة الحرق</a>` : 'صفحة الحرق'} (من Chrome على الكمبيوتر).</li>
    <li>من الموبايل اتصل بشبكة الواي فاي <code>smartnode-xxxxxx</code>، وصفحة الإعداد هتفتح لوحدها.</li>
    <li>في الإعدادات اختار شبكة البيت، واكتب بيانات MQTT دي:<br>
      السيرفر: <code>${esc(host || '...')}</code> · البورت: <code>${tls ? '8883' : '1883'}</code> · TLS: <b>${tls ? 'أيوه' : 'لأ'}</b><br>
      نفس الـ User والباسورد · Prefix: <code>${esc(s.prefix || 'smarthome')}</code></li>
    <li>احفظ، والجهاز هيظهر هنا لوحده.</li></ol>
    <h3 style="margin-top:18px">شارك البيت مع أهلك</h3>
    <p style="color:var(--mut);font-size:13px">اعرض الكود ده: يتمسح من أبلكيشن الأندرويد (الإعدادات ← امسح كود)، أو بكاميرا أي موبايل فيفتح الأبلكيشن ده متظبط. ⚠️ الكود فيه باسورد السيرفر.</p>
    <button class="b" onclick="showHomeQR()" ${host ? '' : 'disabled'}>📱 اعرض كود البيت</button>
    <div id="homeqr" style="margin-top:10px"></div>`;
}
// ---------------------------------------------------------------- كود البيت (QR)
const b64u = t => btoa(unescape(encodeURIComponent(t))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const unb64u = t => { t = t.replace(/-/g, '+').replace(/_/g, '/'); while (t.length % 4) t += '='; return decodeURIComponent(escape(atob(t))); };
function homeLink() {
  let host = '', tls = true;
  try { const u = new URL(S.url); host = u.hostname; tls = u.protocol === 'wss:'; } catch (e) {}
  const j = { v: 1, h: host, p: tls ? 8883 : 1883, t: tls ? 1 : 0, u: S.user || '', k: S.pass || '', x: S.prefix || 'smarthome' };
  return location.origin + location.pathname.replace(/index\.html$/, '') + '#sn=' + b64u(JSON.stringify(j));
}
function loadScript(src) {
  return new Promise((ok, bad) => { const e = document.createElement('script'); e.src = src; e.onload = ok; e.onerror = bad; document.head.appendChild(e); });
}
async function showHomeQR() {
  const box = $('homeqr'), link = homeLink();
  try {
    if (!window.qrcode) await loadScript('https://cdn.jsdelivr.net/npm/qrcode-generator@1.4.4/qrcode.js');
    const q = qrcode(0, 'M'); q.addData(link); q.make();
    box.innerHTML = `<div style="background:#fff;display:inline-block;padding:10px;border-radius:10px">${q.createSvgTag({ cellSize: 4, margin: 2 })}</div>`;
  } catch (e) { box.innerHTML = '<p>مقدرتش أعمل الـ QR (محتاج نت). ابعت اللينك ده بدله:</p>'; }
  box.innerHTML += `<p><button class="b" onclick="navigator.share ? navigator.share({title:'كود البيت', url: homeLink()}).catch(()=>{}) : navigator.clipboard.writeText(homeLink()).then(()=>toast('اتنسخ'))">ابعته كرسالة</button></p>`;
}
function importFromHash() {
  const m = location.hash.match(/[#&]sn=([\w-]+)/);
  if (!m) return;
  history.replaceState(null, '', location.pathname + location.search);
  try {
    const j = JSON.parse(unb64u(m[1]));
    if (!j.h) return;
    // HiveMQ Cloud وأغلب السيرفرات: الويب بيتصل بـ wss على 8884/mqtt
    const url = (j.t === 0 ? 'ws://' : 'wss://') + j.h + (j.t === 0 ? ':8083/mqtt' : ':8884/mqtt');
    if (S && S.url && !confirm('تغيّر بيانات السيرفر الحالية ببيانات البيت ده؟\n' + j.h)) return;
    S = { url, user: j.u || '', pass: j.k || '', prefix: j.x || 'smarthome' };
    LS.set('sn_settings', S);
    for (const k in devices) delete devices[k];
    toast('البيت اتضاف. الأجهزة هتظهر في ثواني');
  } catch (e) { alert('الكود ده مش من أبلكيشن SmartNode'); }
}
function saveSettings() {
  const url = $('s_url').value.trim();
  if (!/^wss?:\/\//.test(url)) return alert('الرابط لازم يبدأ بـ wss:// أو ws://');
  S = { url, user: $('s_user').value.trim(), pass: $('s_pass').value, prefix: ($('s_prefix').value.trim() || 'smarthome').replace(/\/+$/, '') };
  LS.set('sn_settings', S);
  for (const k in devices) delete devices[k];
  connect(); renderSettings(); toast('اتحفظ. بيتصل...');
}
async function toggleNotify() {
  if (notifyOn) { notifyOn = false; }
  else if (LocalNotif) {
    try { const r = await LocalNotif.requestPermissions(); notifyOn = r.display === 'granted'; } catch (e) { notifyOn = false; }
    if (!notifyOn) alert('الإذن اترفض. فعّل الإشعارات للابلكيشن من إعدادات الموبايل.');
  }
  else {
    if (!('Notification' in window)) return alert('الموبايل ده مش بيدعم الإشعارات من المتصفح. على الآيفون لازم تثبّت الابلكيشن على الشاشة الرئيسية الأول.');
    const p = await Notification.requestPermission();
    notifyOn = p === 'granted';
    if (!notifyOn) alert('الإذن اترفض. فعّله من إعدادات المتصفح.');
  }
  LS.set('sn_notify', notifyOn); renderSettings();
}
function clearEvents() { if (!confirm('مسح كل الأحداث؟')) return; events = []; LS.set('sn_events', events); render(); }

// ------------------------------------------------------------------ Toast
function toast(msg, alarm) {
  const d = document.createElement('div');
  d.textContent = msg; if (alarm) d.className = 'alarm';
  $('toast').prepend(d);
  setTimeout(() => d.remove(), alarm ? 8000 : 3000);
}

// ------------------------------------------------------------------ تشغيل
if (!NATIVE && 'serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => {});
if (NATIVE && $('installcard')) $('installcard').hidden = true;
importFromHash();
go('home');
connect();
