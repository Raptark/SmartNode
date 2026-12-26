'use strict';
// ===================================================================== واجهة المصمم
const $ = id => document.getElementById(id);
const esc = s => String(s == null ? '' : s).replace(/[&<>"']/g, m => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[m]));
// جوه أبلكيشن فلاتر: قناة SmartNodeApp بتوصّل للأبلكيشن
const APP = typeof window.SmartNodeApp !== 'undefined' ? window.SmartNodeApp : null;
const toApp = (action, data) => APP && APP.postMessage(JSON.stringify(Object.assign({ action }, data)));
// لينك صفحة الحرق: الأبلكيشن بيحطه في window.SN_FLASH_URL، وفي الويب الصفحة جنب المصمم
const flashUrl = () => window.SN_FLASH_URL !== undefined ? window.SN_FLASH_URL : '../flash/';

const S = { screen: 'project', project: null, board: null, ans: {}, qi: 0, tab: 'bom', step: 0 };

function allQuestions() { return S.project ? PROJECTS[S.project].questions.concat(COMMON_QUESTIONS) : []; }
function withDefaults() {
  const a = Object.assign({}, S.ans);
  allQuestions().forEach(q => { if (a[q.id] === undefined) a[q.id] = Array.isArray(q.def) ? q.def.slice() : q.def; });
  a._needBuzzer = !!PROJECTS[S.project].needBuzzer;
  Object.assign(a, PROJECTS[S.project].fixedAns || {});   // إجابات ثابتة (السوفت الخاص محتاجها كده)
  return a;
}
function qlist() {
  if (!S.project || !S.board) return [];
  const a = withDefaults(), b = BOARDS[S.board];
  let pre = { hasRelay: false };
  try {
    const rp = PROJECTS[S.project].build({ board: b, ans: a }).parts.find(p => p.key === 'relays');
    pre.hasRelay = !!rp; pre.relayCount = rp ? (rp.used || 1) : 0;
  } catch (e) {}
  const fixed = PROJECTS[S.project].fixedAns || {};
  return allQuestions().filter(q => !(q.id in fixed) && (!q.when || q.when(a, b, pre)));
}

function setProgress() {
  if (S.screen === 'guide') { $('progbar').style.width = '100%'; $('stepinfo').textContent = 'دليل'; return; }
  const qs = qlist(), total = 2 + qs.length + 1;
  const pos = S.screen === 'project' ? 0 : S.screen === 'board' ? 1 : S.screen === 'q' ? 2 + S.qi : total;
  $('progbar').style.width = Math.round(pos / total * 100) + '%';
  $('stepinfo').textContent = S.screen === 'result' ? 'المشروع جاهز' : `خطوة ${pos + 1} من ${total}`;
}

function render() {
  setProgress();
  const P = PROJECTS[S.project];
  const r = S.screen !== 'project' && P && P.guide ? rGuide : { project: rProject, board: rBoard, q: rQuestion, result: rResult }[S.screen];
  $('app').innerHTML = r();
  window.scrollTo(0, 0);
  if (S.screen === 'result') afterResult();
}

const nav = (backOk, nextOk, nextLabel = 'التالي') =>
  `<div class="nav">${backOk ? '<button class="b" onclick="back()">رجوع</button>' : ''}<button class="b p" onclick="next()" ${nextOk ? '' : 'disabled'}>${nextLabel}</button></div>`;

// ------------------------------------------------------------------ تصنيف المشاريع ومستواها
const CATS = { all: 'الكل', security: '🛡️ الأمان', home: '🏠 البيت', kitchen: '🍳 المطبخ', garden: '🌱 الزرع والمية', energy: '⚡ الكهربا', work: '🏪 شغل ومحلات', fun: '🌈 إضاءة وترفيه' };
const META = { gate: ['security', 2], lights: ['home', 1], motion: ['security', 1], gas: ['kitchen', 1], leak: ['security', 1], climate: ['home', 1], night: ['home', 1], tank: ['garden', 2], rgb: ['fun', 1], energy: ['energy', 2], ir: ['home', 2], window: ['security', 1], doorkit: ['security', 3], parking: ['home', 2], irrigation: ['garden', 1], laser: ['security', 1], bin: ['fun', 1], custom: ['all', 3], wled: ['fun', 1], espresense: ['home', 2], meter: ['energy', 2] };
const LEVELS = { 1: ['سهل', '~ ساعة', '#16c062'], 2: ['متوسط', '~ 2-3 ساعات', '#ffc83d'], 3: ['متقدم', '~ يوم', '#ff7a45'] };
const pcat = k => PROJECTS[k].cat || (META[k] || [])[0] || 'home';
const plevel = k => PROJECTS[k].level || (META[k] || [])[1] || 1;
S.cat = 'all';

// مشاريعي: آخر المشاريع اللي اتعملت، محفوظة في المتصفح (وجوه الأبلكيشن)
const MY_KEY = 'sn_my_projects';
const myList = () => { try { return JSON.parse(localStorage.getItem(MY_KEY) || '[]'); } catch (e) { return []; } };
function saveMy() {
  if (!S.project || !S.board || PROJECTS[S.project].guide) return;
  const l = myList().filter(x => !(x.p === S.project && x.b === S.board));
  l.unshift({ p: S.project, b: S.board, ans: S.ans, t: Date.now() });
  try { localStorage.setItem(MY_KEY, JSON.stringify(l.slice(0, 20))); } catch (e) {}
  const P = PROJECTS[S.project];
  toApp('projectSaved', { project: S.project, name: P.name, icon: P.icon, board: S.board, boardName: BOARDS[S.board].name, ext: P.group === 'ext' });
}
function openMy(i) { const x = myList()[i]; if (!x || !PROJECTS[x.p] || !BOARDS[x.b]) return; S.project = x.p; S.board = x.b; S.ans = x.ans || {}; S.screen = 'result'; S.tab = 'bom'; S.step = 0; render(); }
function delMy(i, ev) { ev.stopPropagation(); const l = myList(); l.splice(i, 1); try { localStorage.setItem(MY_KEY, JSON.stringify(l)); } catch (e) {} render(); }

function projCard(k, p) {
  const lv = LEVELS[plevel(k)], g = p.group || '';
  const badge = p.guide ? '<span class="lvl" style="--c:#7cc4ff">دليل</span>' : `<span class="lvl" style="--c:${lv[2]}">${lv[0]} · ${lv[1]}</span>`;
  return `<button class="opt ${S.project === k ? 'sel' : ''}" data-c="${g ? g : pcat(k)}" data-s="${esc((p.name + ' ' + p.desc).toLowerCase())}" onclick="pick('project','${k}')"><span class="ic">${p.icon}</span>${badge}<b>${p.name}</b><span class="d">${p.desc}</span></button>`;
}
function filterGrid() {
  const q = ($('psearch') ? $('psearch').value : '').trim().toLowerCase();
  document.querySelectorAll('#plist .opt').forEach(el => {
    const c = el.dataset.c, okCat = S.cat === 'all' || c === S.cat || c === 'all';
    el.style.display = okCat && (!q || q.split(/\s+/).every(w => el.dataset.s.includes(w))) ? '' : 'none';
  });
  document.querySelectorAll('#plist section').forEach(sec => { sec.style.display = [...sec.querySelectorAll('.opt')].some(e => e.style.display !== 'none') ? '' : 'none'; });
  const n = [...document.querySelectorAll('#plist .opt')].filter(e => e.style.display !== 'none').length;
  if ($('pempty')) $('pempty').style.display = n ? 'none' : '';
}
function setCat(c) { S.cat = c; document.querySelectorAll('.catbar button').forEach(b => b.classList.toggle('on', b.dataset.c === c)); filterGrid(); }

function rProject() {
  const my = myList().filter(x => PROJECTS[x.p] && BOARDS[x.b]);
  const groups = [['', 'مشاريع SmartNode', 'سوفت واحد لكل المشاريع، وبيتحكم من أبلكيشن بيتي و Home Assistant.'], ['ext', 'مشاريع بسوفت جاهز من مشاريع مفتوحة مشهورة', 'توصيل وقايمة شرا من هنا، والسوفت من صفحة المشروع نفسه.'], ['guide', 'أنظمة وأجهزة جاهزة تتربط ببيتي', 'أدلة خطوة بخطوة.']];
  setTimeout(filterGrid, 0);
  return `<div class="hero"><h2>عايز تعمل إيه؟ ✨</h2><p>اختار المشروع، وهسألك كام سؤال بسيط، وبعدين أجهزلك كل حاجة.</p>
  <div class="steps"><span>🛒 قايمة الشرا بصور حقيقية</span><span>🔌 التوصيل خطوة بخطوة</span><span>⚡ الحرق من المتصفح</span><span>📱 التحكم من الموبايل</span></div><p style="margin-top:10px"><a href="https://raptark.github.io/SmartNode/guide/" target="_blank" rel="noopener" style="color:#7cc4ff;font-weight:700">📖 دليل البيت الذكي: الأنظمة والأبلكيشنات وربطها بـ Home Assistant</a><br><a href="https://raptark.github.io/SmartNode/downloads/SmartNode_Guide.pdf" target="_blank" rel="noopener" style="color:#7cc4ff;font-weight:700">📘 دليل SmartNode الكامل للمبتدئين (PDF)</a><br><a href="https://raptark.github.io/SmartNode/videos/" target="_blank" rel="noopener" style="color:#7cc4ff;font-weight:700">🎬 فيديوهات الشرح</a></p></div>
  ${my.length ? `<section class="fambox"><h3>📁 مشاريعي</h3><p class="mut" style="margin:6px 0 0">آخر المشاريع اللي عملتها. افتحها تاني بنفس الإجابات.</p><div class="mylist">${my.map((x, i) => { const P = PROJECTS[x.p]; return `<div class="myitem" role="button" tabindex="0" onclick="openMy(${myList().indexOf(x)})"><span class="ic">${P.icon}</span><div><b>${P.name}</b><span class="d">${BOARDS[x.b].name} · ${new Date(x.t).toLocaleDateString('ar-EG')}</span></div><button class="x" title="امسح" onclick="delMy(${myList().indexOf(x)},event)">✕</button></div>`; }).join('')}</div></section>` : ''}
  <div class="finder"><input id="psearch" type="search" placeholder="🔍 دوّر على مشروع: غاز، باب، زرع، نور..." oninput="filterGrid()" autocomplete="off">
  <div class="catbar">${Object.entries(CATS).map(([k, l]) => `<button data-c="${k}" class="${S.cat === k ? 'on' : ''}" onclick="setCat('${k}')">${l}</button>`).join('')}<button data-c="ext" class="${S.cat === 'ext' ? 'on' : ''}" onclick="setCat('ext')">🧩 سوفت جاهز</button><button data-c="guide" class="${S.cat === 'guide' ? 'on' : ''}" onclick="setCat('guide')">📖 أدلة</button></div></div>
  <div id="plist">${groups.map(([g, t, d]) => `<section class="fambox"><h3>${t}</h3><p class="mut" style="margin:6px 0 0">${d}</p>
  <div class="grid">${Object.entries(PROJECTS).filter(([k, p]) => !p.hidden && (p.group || '') === g).map(([k, p]) => projCard(k, p)).join('')}</div></section>`).join('')}
  <p id="pempty" class="mut" style="display:none;text-align:center;padding:20px">مفيش مشروع بالاسم ده. جرّب كلمة تانية، أو اختار "مشروع على مزاجك" وركّب اللي إنت عايزه.</p></div>
  ${nav(false, !!S.project)}`;
}
function rBoard() {
  return `<div class="hero"><h2>نوع البوردة؟</h2><p>البوردات متقسمة حسب الشريحة اللي جواها. ولو لسه مشترتش: NodeMCU هي الأرخص وفيها واي فاي، و KinCony لو عايز حاجة جاهزة للوحة الكهربا.</p></div>
  ${FAMILIES.map(f => ({ ...f, boards: f.boards.filter(k => PROJECTS[S.project].boards ? PROJECTS[S.project].boards.includes(k) : !BOARDS[k].special) })).filter(f => f.boards.length).map(f => `<section class="fambox"><h3>${f.name} <span class="chip">${f.tag}</span><span class="chip b">${f.chipNote}</span></h3><p class="mut" style="margin:6px 0 0">${f.desc}</p>
  <div class="grid">${f.boards.map(k => { const b = BOARDS[k]; return `<button class="opt ${S.board === k ? 'sel' : ''}" onclick="pick('board','${k}')">${boardThumb(k)}<b>${b.name}</b>${b.aka ? `<span class="d" style="display:block">${b.aka}</span>` : ''}<span class="d">${b.desc}</span>${b.kincony ? `<div class="chips"><span>${b.relays.length} ريلاي</span><span>${b.allDins || 0} مدخل</span><span>${b.use.analog.length} أنالوج</span>${b.buzzer != null ? '<span>بازر</span>' : ''}</div>` : ''}</button>`; }).join('')}</div>
  ${(f.info || []).map(i => `<div class="infocard">${i.photo ? `<img src="${i.photo}" alt="" loading="lazy" referrerpolicy="no-referrer" onerror="this.remove()">` : '<span style="font-size:30px">ℹ️</span>'}<div><b style="color:var(--tx)">${i.name}</b><br>${i.text}</div></div>`).join('')}</section>`).join('')}
  ${nav(true, !!S.board)}`;
}
function rQuestion() {
  const q = qlist()[S.qi];
  if (!q) { S.screen = 'result'; return rResult(); }
  const a = withDefaults(), v = S.ans[q.id] !== undefined ? S.ans[q.id] : a[q.id];
  let opts;
  if (q.type === 'yesno') opts = [{ v: 'yes', label: 'أيوه' }, { v: 'no', label: 'لأ' }];
  else opts = q.options;
  const sel = o => q.type === 'multi' ? (v || []).includes(o.v) : v === o.v;
  return `<h2>${q.q}</h2>
  ${q.help ? `<div class="help"><b>فايدته:</b> ${q.help}</div>` : ''}
  <div class="grid">${opts.map(o => `<button class="opt ${sel(o) ? 'sel' : ''}" onclick="answer('${q.id}','${o.v}')"><b>${o.label}</b>${o.help ? `<span class="d">${o.help}</span>` : ''}</button>`).join('')}</div>
  ${nav(true, true, S.qi === qlist().length - 1 ? 'جهّز المشروع' : 'التالي')}`;
}

function pick(k, v) { S[k] = v; if (k === 'project') S.ans = {}; if (k === 'project' || k === 'board') next(); else render(); }   // الاختيار بينقلك للخطوة اللي بعدها على طول
function answer(id, v) {
  const q = allQuestions().find(x => x.id === id);
  if (q.type === 'multi') {
    const cur = (S.ans[id] || withDefaults()[id] || []).slice();
    const i = cur.indexOf(v); i >= 0 ? cur.splice(i, 1) : cur.push(v);
    S.ans[id] = cur;
  } else S.ans[id] = v;
  render();
}
function next() {
  if (S.screen === 'project') S.screen = PROJECTS[S.project].guide ? 'guide' : 'board';
  else if (S.screen === 'board') { S.screen = qlist().length ? 'q' : 'result'; S.qi = 0; }
  else if (S.screen === 'q') { const qs = qlist(); const q = qs[S.qi]; if (q && S.ans[q.id] === undefined) S.ans[q.id] = withDefaults()[q.id]; if (S.qi < qs.length - 1) S.qi++; else { S.screen = 'result'; S.tab = 'bom'; S.step = 0; } }
  render();
}
function back() {
  if (S.screen === 'guide' || S.screen === 'board') S.screen = 'project';
  else if (S.screen === 'q') { if (S.qi > 0) S.qi--; else S.screen = 'board'; }
  else if (S.screen === 'result') { const n = qlist().length; if (n) { S.screen = 'q'; S.qi = n - 1; } else S.screen = 'board'; }
  render();
}

// ------------------------------------------------------------------ النتيجة
let R = null;
// مشروع البوابة بقارئ بعيد ليه وحدتين: الأساسية ووحدة القارئ (D1 mini)
function hasUnit2() { const p = PROJECTS[S.project]; return !!(p && p.unit2 && p.unit2(withDefaults())); }
function compute() {
  const u2 = hasUnit2() && S.unit === 'reader' ? PROJECTS[S.project].unit2(withDefaults()) : null;
  const plan = allocate(buildPlan(u2 ? u2.project : S.project, u2 ? u2.board : S.board, withDefaults()));
  if (plan.errors.length) return { plan, errors: plan.errors };
  const L = layout(plan), cfg = toConfig(plan);
  return { plan, L, steps: makeSteps(plan, L), bom: makeBom(plan), cfg, sketch: plan.board.wifi ? null : genSketch(plan, cfg) };
}
function rResult() {
  R = compute();
  const p = PROJECTS[S.project], b = BOARDS[S.board];
  const chips = qlist().map(q => {
    const v = withDefaults()[q.id];
    const lab = q.type === 'yesno' ? (v === 'yes' ? 'أيوه' : 'لأ') : q.type === 'multi' ? (v || []).map(x => (q.options.find(o => o.v === x) || {}).label).join('، ') || 'ولا حاجة' : ((q.options || []).find(o => o.v === v) || {}).label;
    return `<span>${q.q.replace('؟', '')}: <b>${lab}</b></span>`;
  }).join('');
  let h = `<h2>${p.icon} ${p.name}</h2><div class="mut">على ${b.name} · ${familyOf(S.board).name}</div><details style="margin-top:6px"><summary class="mut">إجاباتك (${qlist().length})</summary><div class="chips">${chips}</div></details>`;
  if (p.tips && !R.errors) h += `<div class="tipbox"><b>💡 نصايح قبل ما تبدأ</b><ul>${p.tips.map(t => `<li>${t}</li>`).join('')}</ul></div>`;
  if (R.errors) return h + R.errors.map(e => `<div class="err">${e}</div>`).join('') + `<div class="nav"><button class="b" onclick="back()">رجوع للأسئلة</button><button class="b p" onclick="S.screen='board';render()">غيّر البوردة</button></div>`;
  const tabs = [['bom', '🛒 القطع'], ['wire', '🔌 التوصيل'], ['table', '📋 الأسلاك'], ['box', '📦 العلبة'], ['sim', '🔬 جرّبه'], ['code', '💻 التشغيل']];
  if (hasUnit2()) h += `<div class="units"><button class="${S.unit !== 'reader' ? 'on' : ''}" onclick="S.unit='main';S.step=0;render()">🏠 الوحدة الأساسية<small>${b.name} + الريلاي (جوه)</small></button><button class="${S.unit === 'reader' ? 'on' : ''}" onclick="S.unit='reader';S.step=0;render()">📡 وحدة القارئ<small>D1 mini + القارئ (جنب الباب)</small></button></div>`;
  h += `<div class="tabs">${tabs.map(([k, l]) => `<button class="${S.tab === k ? 'on' : ''}" onclick="S.tab='${k}';render()">${l}</button>`).join('')}</div><div id="tab"></div>`;
  h += `<div class="nav"><button class="b" onclick="back()">عدّل الإجابات</button><button class="b p" onclick="S={screen:'project',project:null,board:null,ans:{},qi:0,tab:'bom',step:0};render()">مشروع جديد</button></div>`;
  return h;
}
function afterResult() {
  if (!R || R.errors) return;
  if (S._saved !== S.project + S.board + JSON.stringify(S.ans)) { S._saved = S.project + S.board + JSON.stringify(S.ans); saveMy(); }
  const t = $('tab');
  if (S.tab === 'bom') t.innerHTML = rBom();
  if (S.tab === 'wire') { t.innerHTML = rWire(); showStep(); }
  if (S.tab === 'table') t.innerHTML = rTable();
  if (S.tab === 'code') t.innerHTML = rCode();
  if (S.tab === 'box') { t.innerHTML = rBox(); boxView(); }
  if (S.tab === 'sim') { t.innerHTML = rSim(); simStart(); }
}

function rBom() {
  const main = R.bom.filter(x => !x.extra), extra = R.bom.filter(x => x.extra);
  return `<p class="mut">اعرض الشاشة دي على البياع، أو انسخله الاسم الإنجليزي. صورة البوردة حقيقية، وجنب كل قطعة زرار "📷 صور حقيقية" بيوريك شكلها في المحلات.</p>
  <div class="bom">${main.map(x => `<div class="item"><div class="ph">${x.art()}${x.photo && !BOARDS[x.photo] ? `<img src="photos/${x.photo}.jpg" alt="" onerror="this.remove()">` : ''}</div>
    <div class="in"><span class="qty">× ${x.qty}</span><b>${esc(x.name)}</b><div class="shopname">${esc(x.shop)}</div><p class="mut" style="margin:8px 0 0">${x.desc}</p>
    <div class="links">${imgLinks(x.shop)}</div></div></div>`).join('')}</div>
  <h3>وكمان</h3><div class="extras">${extra.map(x => `<div><span>${esc(x.name)}<div class="shopname" style="display:inline-block;margin:4px 0 0">${esc(x.shop)}</div><div class="links">${imgLinks(x.shop)}</div></span><b>${esc(x.qty)}</b></div>`).join('')}</div>`;
}

// صور حقيقية من جوجل + سعرها في مصر (بتفتح في المتصفح، أو جوه الأبلكيشن)
function imgLinks(shop) {
  const q = encodeURIComponent(shop.replace(/\(.*?\)/g, '').trim());
  return `<a class="b s" href="https://www.google.com/search?tbm=isch&q=${q}" target="_blank" rel="noopener" onclick="return openExt(this.href)">📷 صور حقيقية</a>` +
    `<a class="b s" href="https://www.google.com/search?q=${encodeURIComponent('سعر ')}${q}${encodeURIComponent(' مصر')}" target="_blank" rel="noopener" onclick="return openExt(this.href)">🛒 سعرها في مصر</a>`;
}

function rWire() {
  return `<p class="mut">دوس <b>التالي</b>، وهتشوف كل سلك وهو بيتمد من مكانه لمكانه. اللون اللي في الرسمة هو اللون المقترح لكل سلك، عشان تعرف تراجع بسهولة.</p>
  <div class="bench"><div class="bh"><span class="n" id="snum"></span><b id="sttl"></b></div>
  <div class="zoomhint">اسحب الرسمة يمين وشمال، أو لف الموبايل بالعرض</div>
  <div class="stage">${renderBench(R.plan, R.L)}</div>
  <div class="txt" id="stxt"></div>
  <div class="ctl"><button class="b s" onclick="stepGo(-1)">السابق</button><button class="b s p" style="flex:none" onclick="stepGo(1)">التالي</button><button class="b s" id="playb" onclick="togglePlay()">▶ تشغيل تلقائي</button><button class="b s" onclick="S.step=R.steps.length-1;showStep()">الكل</button><span id="pos"></span></div></div>`;
}
let playT = null;
function stepGo(d) { S.step = Math.max(0, Math.min(R.steps.length - 1, S.step + d)); showStep(); }
function togglePlay() {
  if (playT) { clearInterval(playT); playT = null; $('playb').textContent = '▶ تشغيل تلقائي'; return; }
  if (S.step >= R.steps.length - 1) S.step = 0;
  showStep(); $('playb').textContent = '⏸ إيقاف';
  playT = setInterval(() => { if (S.step >= R.steps.length - 1) return togglePlay(); stepGo(1); }, 3500);
}
function showStep() {
  if (!$('sttl')) { if (playT) { clearInterval(playT); playT = null; } return; }
  S.step = Math.max(0, Math.min(S.step, R.steps.length - 1));
  const st = R.steps[S.step], keysUpTo = new Set(R.steps.slice(0, S.step + 1).map(s => s.key).filter(Boolean));
  const allShown = S.step === R.steps.length - 1;
  $('snum').textContent = `${S.step + 1} / ${R.steps.length}`;
  $('sttl').textContent = st.title;
  $('pos').textContent = st.part || '';
  $('stxt').innerHTML = st.lines.map(l => `<p>${l}</p>`).join('') + (st.notes || []).map(n => `<p class="note">⚠️ ${n}</p>`).join('');
  document.querySelectorAll('.benchsvg .part').forEach(g => {
    const k = g.dataset.key;
    g.classList.toggle('hid', !allShown && !keysUpTo.has(k));
    g.classList.toggle('cur', k === st.key);
  });
  document.querySelectorAll('.benchsvg .wire').forEach(g => {
    const k = g.dataset.key, on = allShown || keysUpTo.has(k);
    g.classList.toggle('on', on);
    g.classList.toggle('dim', on && !allShown && st.key && k !== st.key);
  });
  // خلي القطعة الحالية في النص لو الشاشة صغيرة
  const cur = document.querySelector('.benchsvg .part.cur'), stage = document.querySelector('.stage');
  if (cur && stage.scrollWidth > stage.clientWidth) {
    const r = cur.getBoundingClientRect(), sr = stage.getBoundingClientRect();
    stage.scrollBy({ left: (r.left + r.width / 2) - (sr.left + sr.width / 2), behavior: 'smooth' });
  }
}

function rTable() {
  return `<table><thead><tr><th>القطعة</th><th>رجل القطعة</th><th>في البوردة</th><th>السلك</th></tr></thead><tbody>${R.L.wires.map(w => `<tr><td>${esc(w.it.inst.label)}</td><td><code>${w.c.pin}</code></td><td><code>${w.c.label}</code></td><td><span class="sw" style="background:${w.color}"></span> ${w.cname}</td></tr>`).join('')}</tbody></table>
  ${R.plan.parts.map(p => PARTS[p.pid]).filter(P => P.note || (R.plan.board.wifi && P.noteEsp)).map(P => `<p class="mut">⚠️ <b>${P.name}:</b> ${[P.note, R.plan.board.wifi ? P.noteEsp : ''].filter(Boolean).join(' ')}</p>`).join('')}`;
}

function rCode() {
  const b = R.plan.board;
  if (R.plan.proj.firmware) return rFirmwareCode(R.plan);
  if (b.wifi) {
    const json = JSON.stringify(R.cfg, null, 2);
    return `<div class="card"><h3 style="margin-top:0">الكود: SmartNode (واحد لكل المشاريع)</h3>
    <p>البوردة بتتحرق بسوفت SmartNode، وده نفس السوفت لكل المشاريع. اللي بيفرق من مشروع لمشروع هو ملف الإعدادات اللي تحت، وفيه المكونات والرجول والأوامر التلقائية.</p>
    ${APP ? `<div class="card" style="border-color:#16c062;margin:10px 0"><h3 style="margin-top:0">⚡ احرق وجهّز من الموبايل</h3><p class="mut">وصّل البوردة بالموبايل بكابل OTG، والأبلكيشن هيحرق SmartNode ويبعتله المشروع والواي فاي والسيرفر، فيشتغل على طول من غير كمبيوتر ومن غير ما تتصل بنقطة الواي فاي بتاعته.</p><button class="b p" style="flex:none" onclick="flashFromApp()">📲 احرق وجهّز البوردة</button></div>` : ''}
    ${APP ? '<p class="mut" style="margin-bottom:0">أو من غير كابل OTG، بالكمبيوتر:</p>' : ''}
    <ol>
      <li><b>احرق SmartNode:</b> وصّل البوردة بالكمبيوتر، وافتح ${flashUrl() ? `<a href="${esc(flashUrl())}" target="_blank" style="color:#6fd3a5" onclick="return openExt(this.href)">صفحة الحرق</a>` : 'صفحة الحرق (حط اللينك بتاعها في إعدادات الأبلكيشن)'} من Chrome، ودوس "احرق".</li>
      <li><b>وصّل الواي فاي:</b> من الموبايل اتصل بشبكة <code>smartnode-xxxxxx</code>، وصفحة الإعداد هتفتح لوحدها. من "الإعدادات" اختار شبكة البيت وسيرفر MQTT.</li>
      <li><b>حط الإعدادات:</b> ${APP ? 'دوس "ابعت للجهاز" تحت، واختار الجهاز، وهو هيتظبط لوحده.' : 'في صفحة الجهاز روح لـ "المكونات"، وبعدين "متقدم"، والصق الإعدادات دي، ودوس "تطبيق" وبعدين "حفظ".'}</li>
      ${R.plan.parts.some(p => p.pid === 'rc522') ? '<li><b>سجّل الكروت:</b> المس كل كارت للقارئ، وهيظهر الـ UID بتاعه في صفحة الحالة. ضيفه في "الكروت المسموحة" بتاعة قارئ الكروت. ولحد ما تضيف أول كارت، أي كارت بيطلّع "CARD" بس، ومش بيفتح.</li>' : ''}
    </ol>
    <div class="row" style="display:flex;gap:8px;flex-wrap:wrap">${APP ? '<button class="b" style="flex:none" onclick="sendToDevice()">📡 ابعت لجهاز شغال (من غير كابل)</button>' : ''}<button class="b" onclick="copyText(document.getElementById('cfgpre').textContent)">نسخ</button><button class="b" onclick="saveFile('smartnode-${S.project}.json', document.getElementById('cfgpre').textContent)">حفظ كملف</button></div></div>
    ${CAN_FLASH ? flashCard() : (!APP ? '<p class="mut">💡 لو فتحت الصفحة دي من Chrome أو Edge على الكمبيوتر، هتقدر تحرق البوردة وتبعتلها الإعدادات من هنا مباشرة.</p>' : '')}
    <pre id="cfgpre">${esc(json)}</pre>`;
  }
  const libs = [];
  if (R.plan.parts.some(p => p.pid === 'rc522')) libs.push('<b>MFRC522</b> (by GithubCommunity)');
  if (R.plan.parts.some(p => p.pid === 'dht22')) libs.push('<b>DHT sensor library</b> (by Adafruit)، ووافق لما يطلب يسطّب Adafruit Unified Sensor معاها');
  return `<div class="card"><h3 style="margin-top:0">كود Arduino جاهز للرفع</h3>
  <ol>
    <li>نزّل <b>Arduino IDE</b> من موقع arduino.cc وسطّبه.</li>
    ${libs.length ? `<li>من <b>Tools ← Manage Libraries</b> دوّر على المكتبات دي وسطّبها: ${libs.join('، ')}.</li>` : ''}
    <li>انسخ الكود أو احفظه كملف، وافتحه في Arduino IDE.</li>
    <li><b>Tools ← Board</b> واختار ${b.name}، وبعدين <b>Tools ← Port</b> واختار البورت بتاعها، ودوس <b>Upload</b> (السهم).</li>
    <li>افتح <b>Serial Monitor</b> على 9600، وهتشوف كل حاجة بتحصل.${R.plan.parts.some(p => p.pid === 'rc522') ? ' المس الكارت هتلاقي الـ UID بتاعه، انسخه في سطر <code>ALLOWED</code> في الكود وارفع تاني.' : ''}</li>
  </ol>
  <div style="display:flex;gap:8px;flex-wrap:wrap"><button class="b" onclick="copyText(document.getElementById('sk').textContent)">نسخ الكود</button><button class="b p" style="flex:none" onclick="saveFile('smartnode_${S.project}.ino', document.getElementById('sk').textContent)">حفظ كملف .ino</button></div></div>
  <pre id="sk">${esc(R.sketch)}</pre>`;
}

// ------------------------------------------------------------------ الحرق والإعداد بالكابل (Chrome / Edge على الكمبيوتر)
const CAN_FLASH = !APP && 'serial' in navigator && /^https?:/.test(location.protocol);
const DEV_FIELDS = [['ssid', 'اسم شبكة الواي فاي'], ['wpass', 'باسورد الواي فاي', 'password'], ['mhost', 'سيرفر MQTT (اختياري)'], ['mport', 'Port', 'number'], ['muser', 'MQTT User'], ['mpass', 'MQTT Password', 'password'], ['mpre', 'Prefix'], ['tgt', 'توكن بوت تليجرام (اختياري)'], ['tgc', 'Chat IDs المسموحين']];
function devVals() { try { return JSON.parse(localStorage.getItem('sn_dev') || '{}'); } catch (e) { return {}; } }
function saveDevVals() {
  const v = {}; DEV_FIELDS.forEach(([k]) => v[k] = ($('dv_' + k) || {}).value || ''); v.tls = !!($('dv_tls') || {}).checked;
  try { localStorage.setItem('sn_dev', JSON.stringify(v)); } catch (e) {}
  return v;
}
function fullConfig() {
  const v = saveDevVals(), cfg = JSON.parse(JSON.stringify(R.cfg));
  cfg.name = S.project + '-node';
  if (v.ssid) cfg.wifi = { ssid: v.ssid, pass: v.wpass, ip: '', gateway: '', subnet: '255.255.255.0', dns: '8.8.8.8' };
  if (v.mhost) cfg.mqtt = { host: v.mhost, port: +v.mport || (v.tls ? 8883 : 1883), user: v.muser, pass: v.mpass, prefix: v.mpre || 'smarthome', tls: v.tls };
  if (v.tgt) cfg.telegram = { token: v.tgt, chats: v.tgc, alerts: 'alarms' };
  return cfg;
}
function flashCard() {
  if (!window.__ewt) { window.__ewt = 1; import('https://unpkg.com/esp-web-tools@10/dist/web/install-button.js?module').catch(() => {}); }
  const v = devVals();
  return `<div class="card" style="border-color:#2f9e6f"><h3 style="margin-top:0">⚡ احرق وجهّز البوردة من هنا</h3>
  <p class="mut">وصّل البوردة بالكمبيوتر بكابل USB، وامشي على الخطوتين. وفي الآخر البوردة هتشتغل بالمشروع على طول، ومش محتاج تتصل بنقطة الواي فاي بتاعتها.</p>
  <details ${v.ssid ? '' : 'open'}><summary><b>بيانات الواي فاي والسيرفر</b> (بتتحفظ على الجهاز ده بس)</summary>
  <div class="devgrid">${DEV_FIELDS.map(([k, l, t]) => `<label>${l}<input id="dv_${k}" type="${t || 'text'}" dir="ltr" value="${esc(v[k] || (k === 'mpre' ? 'smarthome' : ''))}"></label>`).join('')}
  <label style="display:flex;gap:8px;align-items:center"><input id="dv_tls" type="checkbox" ${v.tls ? 'checked' : ''} style="width:auto"> TLS (HiveMQ Cloud)</label></div></details>
  <div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:12px;align-items:center">
    <esp-web-install-button manifest="${flashUrl().replace(/[^/]*$/, '')}manifest.json"><button slot="activate" class="b p" style="flex:none">1) احرق SmartNode</button></esp-web-install-button>
    <button class="b p" style="flex:none" onclick="serialSend()">2) ابعت المشروع والإعدادات</button>
  </div>
  <p class="mut" style="margin-bottom:0">لو البوردة متحرق عليها SmartNode قبل كده، اعمل الخطوة 2 بس. ولما تيجي تختار البورت، اختار البورت بتاع البوردة (غالبًا CH340 أو CP210x).</p>
  <pre id="serlog" hidden style="max-height:200px"></pre></div>`;
}
const sleep = ms => new Promise(r => setTimeout(r, ms));
async function serialSend() {
  const log = t => { const el = $('serlog'); el.hidden = false; el.textContent += t + '\n'; el.scrollTop = 1e9; };
  const cfg = fullConfig();
  let port;
  try { port = await navigator.serial.requestPort(); } catch (e) { return; }
  let reader, writer, done = false, buf = '';
  try {
    await port.open({ baudRate: 115200, bufferSize: 8192 });
    try { await port.setSignals({ dataTerminalReady: false, requestToSend: false }); } catch (e) {}
    writer = port.writable.getWriter(); reader = port.readable.getReader();
    const enc = new TextEncoder(), dec = new TextDecoder();
    const readLoop = (async () => { try { while (!done) { const { value, done: d } = await reader.read(); if (d) break; buf += dec.decode(value); } } catch (e) {} })();
    const write = async s => { const b = enc.encode(s); for (let i = 0; i < b.length; i += 64) { await writer.write(b.slice(i, i + 64)); await sleep(12); } };
    log('بيدوّر على البوردة... (لو لسه بتعمل ريستارت، استنى ثواني)');
    let ok = false;
    for (let i = 0; i < 35 && !ok; i++) { await write('\nSNINFO\n'); await sleep(1000); ok = buf.includes('SNINFO:'); }
    if (!ok) log('❌ البوردة مردتش. اتأكد إنك حرقت SmartNode الأول (خطوة 1)، وإن مفيش برنامج تاني فاتح البورت زي Serial Monitor.');
    else {
      const m = buf.match(/SNINFO:(\{.*?\})/); if (m) log('✔ لقيت البوردة: ' + m[1]);
      buf = '';
      log('بيبعت المشروع...');
      await write('SNCFG:' + JSON.stringify(cfg) + '\n');
      for (let i = 0; i < 24 && !/SNCFG:(OK|ERR[^\n]*)/.test(buf); i++) await sleep(500);
      const r = buf.match(/SNCFG:(OK|ERR[^\n]*)/);
      if (!r) log('❌ مفيش رد. جرّب تاني.');
      else if (r[1] === 'OK') log('✅ خلصت! البوردة اتحفظ عليها المشروع وبتعيد التشغيل.' + (cfg.wifi ? ' هتتصل بالواي فاي، وتظهر في الأبلكيشن لوحدها لو السيرفر متظبط.' : ' اتصل بالواي فاي بتاعها smartnode-xxxx عشان تظبط النت.'));
      else log('❌ ' + r[1]);
    }
    done = true;
    try { await reader.cancel(); } catch (e) {}
    await readLoop;
  } catch (e) { log('خطأ: ' + e.message); }
  try { reader && reader.releaseLock(); } catch (e) {}
  try { writer && writer.releaseLock(); } catch (e) {}
  try { await port.close(); } catch (e) {}
}

// ------------------------------------------------------------------ أدوات
function copyText(t) {
  if (APP) return toApp('copy', { text: t });
  (navigator.clipboard ? navigator.clipboard.writeText(t) : Promise.reject()).then(() => alert('اتنسخ'), () => {
    const ta = document.createElement('textarea'); ta.value = t; document.body.appendChild(ta); ta.select(); document.execCommand('copy'); ta.remove(); alert('اتنسخ');
  });
}
function saveFile(name, content) {
  if (APP) return toApp('saveFile', { name, content });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([content], { type: 'text/plain;charset=utf-8' }));
  a.download = name; document.body.appendChild(a); a.click(); setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 500);
}
function openExt(url) { if (APP) { toApp('openUrl', { url }); return false; } return true; }
function flashFromApp() { toApp('flash', { bin: 'auto', board: S.board, esp01: S.board === 'esp01', cfg: R.cfg, project: S.project, title: PROJECTS[S.project].name }); }
function sendToDevice() { toApp('sendConfig', { config: R.cfg, project: PROJECTS[S.project].name }); }

// الأبلكيشن يقدر يفتح مشروع معيّن: SN.open('gate','nodemcu')
window.SN = { open(project, board) { S.project = project; S.board = board; S.ans = {}; S.screen = 'q'; S.qi = 0; render(); } };

// يتسطّب كبرنامج ديسكتوب من Chrome (زرار Install في شريط العنوان)
if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => {});

render();

// ------------------------------------------------------------------ مشاريع بسوفت خاص (البوابة)
function rFirmwareCode(plan) {
  const base = flashUrl().replace(/[^/]*$/, '');
  const fw = plan.proj.firmware(plan.ans, plan);
  if (fw.external) return `<div class="card"><h3 style="margin-top:0">${fw.title}</h3><p>${fw.intro}</p>
  <div class="flashrow"><a class="b p" style="flex:none;text-decoration:none" href="${fw.url}" target="_blank" rel="noopener">⚡ افتح صفحة الحرق</a></div>
  <ol>${fw.steps.map(x => `<li style="margin:6px 0">${x}</li>`).join('')}</ol>
  <p class="mut">الكود والشرح على GitHub: <a href="${fw.src}" target="_blank" rel="noopener">${fw.src.replace('https://github.com/', '')}</a></p></div>`;
  const btn = (m, label) => APP
    ? `<button class="b p" style="flex:none" onclick='toApp("flash", ${esc(JSON.stringify({ bin: m.replace(/^manifest-/, '').replace(/\.json$/, '.bin'), title: fw.title, board: S.board }))})'>📲 ${label} من الموبايل (كابل OTG)</button>`
    : `<esp-web-install-button manifest="${base}${m}"><button slot="activate" class="b p" style="flex:none">${label}</button></esp-web-install-button>`;
  return `<div class="card"><h3 style="margin-top:0">${fw.title}</h3><p>${fw.intro}</p>
  <div class="flashrow">${btn(fw.manifest, '⚡ احرق السوفت على البوردة')}</div>
  <p class="mut">وصّل البوردة بالكمبيوتر بكابل USB داتا، وافتح الصفحة دي من Chrome أو Edge. الحرق بياخد حوالي دقيقة.</p>
  <ol>${fw.steps.map(x => `<li style="margin:6px 0">${x}</li>`).join('')}</ol>
  ${fw.note ? `<div class="help">${fw.note}</div>` : ''}
  <p class="mut">الكود كامل على GitHub: <a href="https://github.com/Raptark/SmartNode/tree/main/${fw.src}" target="_blank">${fw.src}</a> (بيتفتح في PlatformIO أو Arduino IDE).</p></div>`;
}

// ------------------------------------------------------------------ أدلة الأنظمة الجاهزة
function rGuide() {
  const p = PROJECTS[S.project];
  return `<div class="hero"><h2>${p.icon} ${p.name}</h2><p>${p.desc}</p></div>
  <div class="card"><h3 style="margin-top:0">🛒 هتحتاج</h3><ul>${p.need.map(x => `<li>${x}</li>`).join('')}</ul></div>
  <div class="card"><h3 style="margin-top:0">🪜 الخطوات</h3><ol>${p.steps.map(x => `<li style="margin:7px 0">${x}</li>`).join('')}</ol></div>
  ${p.warn ? `<div class="err">⚠️ ${p.warn}</div>` : ''}
  <div class="card"><h3 style="margin-top:0">🔗 اللينكات</h3><div class="flashrow" style="display:flex;flex-wrap:wrap;gap:8px">${p.links.map(([t, u]) => `<a class="b" style="text-decoration:none;flex:none;width:auto" href="${u}" target="_blank" rel="noopener">${t}</a>`).join('')}</div></div>
  <div class="nav"><button class="b" onclick="back()">رجوع</button></div>`;
}

// الأبلكيشن بيفتح مشروع من "مشاريعي": بنفس الإجابات لو محفوظ، وإلا من أول اختيار البوردة
window.openProjectFromApp = function (p, b) {
  if (!PROJECTS[p]) return;
  const i = myList().findIndex(x => x.p === p && x.b === b);
  if (i >= 0) return openMy(i);
  S.project = p; S.ans = {}; S.board = BOARDS[b] ? b : null; S.qi = 0;
  S.screen = PROJECTS[p].guide ? 'guide' : (S.board ? (qlist().length ? 'q' : 'result') : 'board');
  render();
};


// ------------------------------------------------------------------ 📦 العلبة 3D
let BOXV = { yaw: 2.3, pitch: 0.55, zoom: 1, mode: 'open', which: 'main' };
function boxData() {
  if (!R._enc) R._enc = encBuild(R.plan);
  return R._enc;
}
function boxCur() { const e = boxData(); return BOXV.which === 'reader' && e.reader ? e.reader : e; }
// ---------------------------------------------------------------- 🔬 الجهاز مجسم وتجربة الأوامر
const SIM_EV = { mq2: { HIGH: 'فيه تسريب غاز', NORMAL: 'الغاز راح' }, pir: { ON: 'حد اتحرك', OFF: 'الحركة وقفت' }, button: { PRESS: 'دوسة على الزرار', DOUBLE: 'دوستين', LONG: 'دوسة طويلة' }, exit_btn: { PRESS: 'دوسة على زرار الخروج' }, wall_switch: { ON: 'مفتاح الحيطة اتفتح', OFF: 'مفتاح الحيطة اتقفل' }, water: { ON: 'فيه مية على الأرض', OFF: 'المية نشفت' }, flame: { ON: 'فيه نار', OFF: 'النار انطفت' }, reed: { ON: 'الباب اتفتح', OFF: 'الباب اتقفل' }, rc522: { GRANTED: 'كارت مسموح', DENIED: 'كارت مرفوض' }, keypad: { GRANTED: 'كود صح', DENIED: 'كود غلط' }, soil: { LOW: 'الأرض نشفت', HIGH: 'الأرض اتروت' }, rain: { HIGH: 'مطرت', LOW: 'المطر وقف' }, ldr: { LOW: 'الدنيا ضلمت', HIGH: 'النهار طلع' }, hcsr04: { HIGH: 'المسافة زادت عن الحد', LOW: 'المسافة قلّت عن الحد' }, vibration: { ON: 'فيه اهتزاز' }, laser: { ON: 'الليزر اتقطع' } };
const SIM_CMD = { ON: 'اشتغل', OFF: 'وقف', TOGGLE: 'اتعكس', ALARM: 'بيزعق إنذار', BEEP: 'صفّر', OPEN: 'فتح', CLOSE: 'قفل' };
function simActs() {
  const map = {}; R.plan.parts.forEach(p => { try { p.comps(n => pinToken(R.plan.board, p.map[n])).forEach((c, i) => map[c.id] = { key: p.key, pid: p.pid, idx: i, name: c.name || p.label }); } catch (e) {} });
  const acts = R.plan.rules.map(([w, ev, d, cmd, delay]) => ({ w: map[w], d: map[d], ev, cmd, delay })).filter(a => a.w && a.d).map(a => ({ from: a.w.key, to: a.d.key, idx: a.d.idx, v: a.cmd === 'OFF' || a.cmd === 'CLOSE' ? 0 : 1, b: (SIM_EV[a.w.pid] || {})[a.ev] || `${a.w.name}: ${a.ev}`, t: `${a.w.name} حس، والبوردة فهمت، و${a.d.name} ${SIM_CMD[a.cmd] || a.cmd}${a.delay ? ` بعد ${a.delay} ثانية` : ''}.` }));
  const outs = Object.values(map).filter(m => /relay|ssr|buzzer|servo|ws2812/.test(m.pid)).slice(0, 4), rf = R.plan.parts.find(p => p.pid === 'rc522'), rl = R.plan.parts.find(p => /relay|ssr/.test(p.pid));
  if (rf && rl && !acts.some(a => a.from === rf.key)) acts.push({ from: rf.key, to: rl.key, idx: 0, v: 1, b: 'قرّب كارت مسموح', t: 'القارئ قرا الكارت، والبوردة عرفته، والريلاي فتح الباب.' });
  if (!outs.length && rl) outs.push({ key: rl.key, idx: 0, name: rl.label });
  outs.forEach(o => acts.push({ from: null, to: o.key, idx: o.idx, v: 1, b: `من الموبايل: شغّل ${o.name}`, t: `الأمر جه من الموبايل للبوردة، و${o.name} اشتغل.` }));
  if (outs.length) acts.push({ from: null, to: outs[0].key, idx: outs[0].idx, v: 0, b: `من الموبايل: اطفي ${outs[0].name}`, t: `${outs[0].name} وقف.` });
  return acts.filter((a, i) => acts.findIndex(b => b.b === a.b) === i).slice(0, 8);
}
function rSim() {
  const A = simActs();
  return `<p class="mut">جهازك متركب قدامك بالقطع اللي في مشروعك. فكّه، ولفّه بصباعك، وجرّب الأوامر عليه قبل ما تشتري حاجة.</p>
  <div class="card" style="padding:8px"><div id="sim3d" style="position:relative;height:300px;border-radius:14px;overflow:hidden;background:radial-gradient(circle at 50% 35%,#23406a,#0b1422)"></div>
  <label style="display:flex;justify-content:space-between;margin:10px 6px 0"><b>فكّ الجهاز</b><span class="mut">متركب ← متفكك</span></label><input type="range" id="simex" min="0" max="100" value="0" style="width:100%;height:40px;accent-color:#16c062" oninput="Sim3D.explode(this.value/100)" aria-label="فكّ الجهاز"></div>
  <div class="card"><h3 style="margin-top:0">⚡ جرّبه</h3><div class="flashrow">${A.map((a, i) => `<button class="b" onclick="simRun(${i})">${a.b}</button>`).join('') || '<p class="mut">المشروع ده بيقرا بس، ومفيهوش حاجة تشتغل. القراية بتوصل للموبايل على طول.</p>'}</div><p id="simt" aria-live="polite" style="min-height:26px;margin:10px 0 0;font-weight:700;color:#7dffb5"></p>
  <p class="mut" style="margin-bottom:0">دي محاكاة للفكرة: الأشكال تقريبية، والتوصيل الصح في تبويب 🔌 التوصيل.</p></div>`;
}
function simLoad(cb) { if (window.THREE) return cb(); const s = document.createElement('script'); s.src = 'three.min.js'; s.onload = cb; s.onerror = () => simFail(); document.head.append(s); }
function simFail() { const e = $('sim3d'); if (e) e.innerHTML = '<p style="padding:110px 20px;text-align:center">المتصفح ده مش بيشغّل الرسم المجسم.</p>'; }
function simStart() { simLoad(() => { const e = $('sim3d'); if (!e) return; try { Sim3D.show(e, R.plan); } catch (x) { console.error(x); simFail(); } }); }
function simRun(i) { const a = simActs()[i]; if (!a) return; $('simex').value = 0; Sim3D.explode(0); $('simt').textContent = 'الإشارة ماشية…'; if (a.v) Sim3D.reset(); Sim3D.play(a.from, a.to, a.idx, a.v, () => { const t = $('simt'); if (t) t.textContent = a.t; }); }

function rBox() {
  const e = boxData();
  if (e.none) return `<div class="card"><h3 style="margin-top:0">📦 العلبة</h3><p>${e.none}</p></div>`;
  const c = boxCur(), d = c.d, F = c.F, mm = v => `${Math.round(v)}`;
  const OL = c.base.OL, OW = c.base.OW, OH = c.base.OH + ENC.lid;
  const why = (arr) => arr.filter(o => o.why).map(o => o.why);
  const wallTxt = [['الشمال', F.left], ['اليمين', F.right], ['الأمامية', F.front], ['الخلفية', F.back]].filter(([, a]) => why(a).length).map(([n, a]) => `<li><b>الحيطة ${n}:</b> ${why(a).join('، ')}</li>`).join('');
  const lidTxt = why(F.lid).concat(why(F.lidPocket).map(x => x + ' (الغطا أرفع فوقه)'));
  const inside = d.floor.map(f => f.name).filter(Boolean);
  const ext = d.ext.map(x => x.E.label || x.name);
  const screws = 4;
  return `<p class="mut">العلبة دي اتصممت للمشروع ده بالظبط: مقاسها على قد القطع، وفيها فتحة USB للبوردة، وفتحات للحساسات اللي لازم تبص برا، وفتحات للكابلات. نزّل الملفين واطبعهم على أي طابعة 3D.</p>
  ${e.reader ? `<div class="units" style="margin:8px 0"><button class="${BOXV.which !== 'reader' ? 'on' : ''}" onclick="BOXV.which='main';afterResult()">🏠 علبة البوردة</button><button class="${BOXV.which === 'reader' ? 'on' : ''}" onclick="BOXV.which='reader';afterResult()">📡 علبة القارئ<small>جنب الباب</small></button></div>` : ''}
  <div class="card" style="padding:8px">
    <canvas id="boxcv" width="760" height="520" style="width:100%;height:auto;touch-action:none;border-radius:14px;background:radial-gradient(circle at 50% 40%,#1a2a40,#0b1422)"></canvas>
    <div class="flashrow" style="margin-top:8px">
      <button class="b ${BOXV.mode === 'open' ? 'p' : ''}" style="flex:none" onclick="BOXV.mode='open';boxView()">مفتوحة</button>
      <button class="b ${BOXV.mode === 'closed' ? 'p' : ''}" style="flex:none" onclick="BOXV.mode='closed';boxView()">مقفولة</button>
      <button class="b ${BOXV.mode === 'base' ? 'p' : ''}" style="flex:none" onclick="BOXV.mode='base';boxView()">القاعدة بس</button>
      <button class="b ${BOXV.mode === 'lid' ? 'p' : ''}" style="flex:none" onclick="BOXV.mode='lid';boxView()">الغطا بس</button>
    </div>
    <p class="mut" style="margin:6px 0 0">اسحب بصباعك عشان تلفها. المقاس من برا: <b dir="ltr">${mm(OL)} × ${mm(OW)} × ${mm(OH)} mm</b></p>
  </div>
  <div class="card"><h3 style="margin-top:0">⬇️ ملفات الطباعة (STL)</h3>
    <div class="flashrow">
      <button class="b p" style="flex:none" onclick="boxSave('base')">⬇️ القاعدة</button>
      <button class="b p" style="flex:none" onclick="boxSave('lid')">⬇️ الغطا</button>
    </div>
    <p class="mut" style="margin-bottom:0">الغطا بيتنزل مقلوب (وشه على السرير)، فبيتطبع من غير دعامات.</p>
  </div>
  <div class="card"><h3 style="margin-top:0">🖨️ إعدادات الطباعة</h3><ul>
    <li><b>الخامة:</b> PLA جوه البيت. PETG أو ASA لو هتتركب برا أو في الشمس أو جنب مية.</li>
    <li><b>الطبقة:</b> 0.2 مم · <b>الحيطان:</b> 3 خطوط · <b>الملء:</b> 20%</li>
    <li><b>من غير دعامات (Supports):</b> القاعدة بتتطبع مفتوحة لفوق، والغطا مقلوب.</li>
    ${(() => { const v = (OL * OW * 2 + 2 * (OL + OW) * OH) * 2.2, g = Math.round(v * 1.24 / 1000), h = Math.max(1, Math.round(v / 16000)); return `<li>الخامة حوالي <b>${g} جرام</b>، والوقت تقريبًا <b>${h}-${h + 1} ساعات</b> للاتنين على طابعة عادية (الطابعات السريعة في نص الوقت).</li>`; })()}
    ${d.mains ? '<li style="color:#ffc83d"><b>⚠️ فيه كهربا 220 جوه العلبة:</b> اطبعها PETG أو ASA، وخلي فني كهربا يركّب الجزء ده، وافصل الـ 220 عن الأسلاك الصغيرة.</li>' : ''}
  </ul></div>
  <div class="card"><h3 style="margin-top:0">🔩 هتحتاج كمان</h3><ul>
    <li>${screws} مسامير 3 مم × 10 (بتاعة بلاستيك، Self-tapping) للغطا</li>
    <li>${BOXV.which === 'reader' ? '' : (d.boardKey === 'd1mini' || d.boardKey === 'nano' ? 2 : 4) + ' مسامير 2 مم × 6 للبوردة (أو شريط لاصق دبل فيس)'}</li>
    <li>${d.mains ? 'جلاند PG7 لسلك الكهربا، و' : ''}مسمارين وخابور لتثبيت العلبة على الحيطة</li>
    <li>شريط لاصق دبل فيس للموديولات (الريلاي والحساسات اللي جوه)</li>
  </ul></div>
  <div class="card"><h3 style="margin-top:0">🧩 إيه بيتركب فين</h3><ol>
    <li><b>جوه على الأرضية:</b> ${inside.join('، ')}. البوردة على رجولها ومنفذ الـ USB قصاد فتحته.</li>
    ${lidTxt.length ? `<li><b>في الغطا:</b> ${lidTxt.join('، ')}.</li>` : ''}
    ${wallTxt}
    ${ext.length ? `<li><b>برا العلبة:</b> ${ext.join('، ')}. أسلاكهم داخلة من فتحات الكابلات.</li>` : ''}
    <li>وصّل كل حاجة واتأكد إنها شغالة <b>قبل</b> ما تقفل الغطا، وبعدين اربط الأربع مسامير.</li>
  </ol></div>
  ${S.project === 'doorkit' ? `<div class="card"><h3 style="margin-top:0">📐 تصميمات البوابة الأصلية</h3><p class="mut">تصميمين OpenSCAD معمولين لكيت البوابة بالظبط (القارئ في نفس العلبة، والقارئ في علبة لوحده). بيتفتحوا في برنامج OpenSCAD المجاني ← F6 ← Export STL.</p><div class="flashrow"><a class="b" style="flex:none;text-decoration:none" href="https://raptark.github.io/SmartNode/downloads/doorkit/Box_Design1_AllInOne.scad" download>علبة واحدة</a><a class="b" style="flex:none;text-decoration:none" href="https://raptark.github.io/SmartNode/downloads/doorkit/Box_Design2_RemoteReader.scad" download>القارئ لوحده</a></div></div>` : ''}`;
}
function boxView() {
  const cv = $('boxcv'); if (!cv) return;
  const c = boxCur(); if (!c || !c.base) return;
  const lidZ = c.base.OH + ENC.lipH;
  const parts = [];
  if (BOXV.mode !== 'lid') parts.push({ mesh: c.base, dx: 0, dy: 0, dz: 0, col: [36, 200, 120] });
  if (BOXV.mode === 'open') parts.push({ mesh: c.lid, dx: 0, dy: 0, dz: lidZ + Math.max(25, c.base.OH * 0.7), col: [90, 160, 255] });
  if (BOXV.mode === 'closed') parts.push({ mesh: c.lid, dx: 0, dy: 0, dz: c.base.OH, col: [90, 160, 255] });
  if (BOXV.mode === 'lid') parts.push({ mesh: c.lid, dx: 0, dy: 0, dz: 0, col: [90, 160, 255] });
  encDraw(cv, parts, BOXV);
  if (!cv._drag) {
    cv._drag = true; let last = null;
    const pos = e => { const t = e.touches ? e.touches[0] : e; return [t.clientX, t.clientY]; };
    const down = e => { last = pos(e); }, up = () => { last = null; };
    const move = e => { if (!last) return; const p = pos(e); BOXV.yaw += (p[0] - last[0]) * 0.01; BOXV.pitch = Math.max(-0.2, Math.min(1.45, BOXV.pitch + (p[1] - last[1]) * 0.01)); last = p; e.preventDefault(); boxView(); };
    cv.addEventListener('mousedown', down); cv.addEventListener('touchstart', down, { passive: true });
    window.addEventListener('mouseup', up); cv.addEventListener('touchend', up);
    cv.addEventListener('mousemove', move); cv.addEventListener('touchmove', move, { passive: false });
    cv.addEventListener('wheel', e => { BOXV.zoom = Math.max(0.5, Math.min(2.5, BOXV.zoom * (e.deltaY < 0 ? 1.1 : 0.9))); e.preventDefault(); boxView(); }, { passive: false });
  }
}
function boxSave(which) {
  const c = boxCur();
  const unit = BOXV.which === 'reader' ? '-reader' : '';
  const name = `SmartNode-${S.project}${unit}-${which === 'lid' ? 'lid' : 'base'}.stl`;
  const mesh = which === 'lid' ? c.lid : c.base, flip = which === 'lid';
  // جوه الأبلكيشن بيتحفظ كـ STL نصي (أي برنامج طباعة بيفتحه) وبيتشارك من قايمة المشاركة
  if (APP) return toApp('saveFile', { name, content: encStlText(mesh, name, flip) });
  const buf = encStl(mesh, name, flip);
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([buf], { type: 'model/stl' }));
  a.download = name; document.body.appendChild(a); a.click();
  setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
}
