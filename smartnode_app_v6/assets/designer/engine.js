'use strict';
// ===================================================================== المحرك
// 1) توزيع الرجول  2) ترتيب الرسمة  3) خطوات التوصيل  4) قايمة الشرا  5) الكود

const COLORS = {
  v5: ['#e53935', 'أحمر'], v3: ['#fb8c00', 'برتقالي'], gnd: ['#1b1b1b', 'أسود'],
  sig: [['#fdd835', 'أصفر'], ['#43a047', 'أخضر'], ['#1e88e5', 'أزرق'], ['#8e24aa', 'بنفسجي'], ['#00acc1', 'لبني'],
    ['#f06292', 'بمبي'], ['#8d6e63', 'بني'], ['#eeeeee', 'أبيض'], ['#c0ca33', 'زيتي'], ['#5c6bc0', 'كحلي'], ['#ff7043', 'برتقالي فاتح'], ['#26a69a', 'تركواز']]
};
const ROLE_ORDER = ['i2c_SDA', 'i2c_SCL', 'spi_SCK', 'spi_MISO', 'spi_MOSI', 'spi_SS', 'rfid_rst', 'reset', 'analog', 'out', 'in'];

const AVR_UNSUPPORTED = ['bme280', 'pzem', 'flow', 'ir_rx', 'ir_tx'];
function isPowerRole(r) { return r === 'v5' || r === 'v3' || r === 'vio' || r === 'gnd' || r === 'vsrc'; }

// ------------------------------------------------------------------ بناء الخطة
function buildPlan(projectKey, boardKey, ans) {
  const board = BOARDS[boardKey], proj = PROJECTS[projectKey];
  const ctx = { board, ans };
  const out = proj.build(ctx);
  const parts = out.parts.slice();
  const esp = board.wifi && !board.kincony; // KinCony: الريسيت والكهربا على البوردة نفسها
  // زرار الريسيت
  if (esp && ans.reset === 'yes') parts.push({ pid: 'reset_btn', key: 'reset1', label: 'زرار الريسيت', comps: () => [] });
  // مكثف لو في ريلاي أو بازر على ESP
  if (esp && parts.some(p => /relay|ssr|buzzer|servo|ws2812/.test(p.pid))) parts.push({ pid: 'cap', key: 'cap1', label: 'المكثف', comps: () => [] });
  // مصدر الكهربا
  if (!board.kincony && ans.power === 'adapter') parts.push({ pid: 'adapter', key: 'psu', label: 'الأدابتر', comps: () => [] });
  if (!board.kincony && ans.power === 'hlk') parts.push({ pid: 'hlk', key: 'psu', label: 'الباور', comps: () => [] });
  // مشاريع بسوفت خاص (زي البوابة): رجول ثابتة لازم تطابق السوفت
  if (proj.fixPins) parts.forEach(p => { if (proj.fixPins[p.pid]) p.fix = Object.assign({}, proj.fixPins[p.pid], p.fix || {}); });
  return { board, boardKey, proj, projectKey, ans, parts, rules: out.rules || [], schedules: out.schedules || [] };
}

// ------------------------------------------------------------------ توزيع الرجول
function allocate(plan) {
  const b = plan.board, U = b.use, used = new Set(), errors = [];
  const hasSpi = plan.parts.some(p => PARTS[p.pid].pins.some(x => x.role.startsWith('spi_')));
  if (hasSpi) Object.values(U.spi).forEach(l => used.add(l));
  const hasI2c = plan.parts.some(p => PARTS[p.pid].pins.some(x => x.role.startsWith('i2c_')));
  if (hasI2c) Object.values(U.i2c).forEach(l => used.add(l));
  // القطع اللي محتاجة بوردة ESP
  if (!b.wifi) plan.parts.filter(p => AVR_UNSUPPORTED.includes(p.pid)).forEach(p => errors.push(`"${p.label}" محتاج بوردة فيها واي فاي (ESP8266 أو ESP32). اختار بوردة من النوع ده، أو شيل القطعة دي.`));
  const pick = list => { const l = (list || []).find(x => !used.has(x)); if (l) used.add(l); return l; };
  const reqs = [];
  if (plan.proj.boards && !plan.proj.boards.includes(plan.boardKey)) errors.push(`المشروع ده بيشتغل على ${plan.proj.boards.map(k => BOARDS[k].name).join(' أو ')} بس، لأن السوفت بتاعه متجرب عليهم.`);
  plan.parts.forEach(inst => { inst.map = {}; inst.onboard = false; });
  if (b.kincony) onboardParts(plan, errors);
  if (b.kincony && hasSpi) errors.push('قارئ الكروت RC522 محتاج رجول SPI، وبوردات KinCony مفيهاش. اختار الدخول بالكيباد أو بالزرار أو من الموبايل بس، أو استخدم ESP32 DevKit للقارئ.');
  plan.parts.forEach(inst => {
    if (inst.onboard) return;
    PARTS[inst.pid].pins.forEach(p => { if (!(inst.skip || []).includes(p.n)) reqs.push({ inst, pin: p.n, role: p.role, optional: (inst.optional || []).includes(p.n) }); });
  });
  // الرجول الثابتة الأول
  reqs.forEach(r => {
    const f = r.inst.fix && r.inst.fix[r.pin];
    if (f && !isPowerRole(r.role)) { r.inst.map[r.pin] = f; used.add(f); r.fixed = true; }
  });
  for (const role of ROLE_ORDER) {
    for (const r of reqs.filter(x => x.role === role && !x.fixed && !x.optional)) {
      let l = null;
      if (role.startsWith('spi_')) l = U.spi[role.slice(4)];
      else if (role.startsWith('i2c_')) l = U.i2c[role.slice(4)];
      else if (role === 'rfid_rst') l = pick(U.rfidRst) || pick(U.out);
      else if (role === 'reset') l = U.reset && !used.has(U.reset) ? (used.add(U.reset), U.reset) : pick(U.in);
      else if (role === 'analog') { l = pick(U.analog); if (!l) errors.push(`البوردة ${b.short} مفيهاش مدخل أنالوج فاضي لـ "${r.inst.label}". فيها ${U.analog.length} بس. اختار ESP32 أو قلّل الحساسات الأنالوج.`); }
      else if (role === 'out') { l = pick(U.out) || pick(U.in.filter(x => !/^A[67]$/.test(x))); }
      else if (role === 'in') { l = (b.kincony && CONTACTS.includes(r.inst.pid) && pick(U.din)) || pick(U.in) || pick(U.out); }
      if (!l && role !== 'analog' && !(b.kincony && role.startsWith('spi_'))) errors.push(`مفيش رجول فاضية كفاية في ${b.short} لـ "${r.inst.label}". ${b.chip === 'esp32' ? 'قلّل المكونات، أو قسّم المشروع على بوردتين.' : 'اختار بوردة أكبر (ESP32) أو قلّل المكونات.'}`);
      r.inst.map[r.pin] = l;
    }
  }
  // القنوات الاحتياطي في آخر الآخر: بتاخد اللي فاضل من الرجول، ولو خلصت تتساب من غير توصيل
  plan.spareLeft = 0;
  for (const r of reqs.filter(x => x.optional)) {
    const l = pick(U.out);   // مخارج بس: من غير RX و TX عشان إرسال الإعدادات بالكابل يفضل شغال
    if (l) r.inst.map[r.pin] = l;
    else { plan.spareLeft++; r.skipped = true; }
  }
  // الكهربا
  for (const r of reqs.filter(x => isPowerRole(x.role))) {
    const role = r.role === 'vio' ? (b.logic < 5 ? 'v3' : 'v5') : r.role === 'vsrc' ? 'v5' : r.role;
    r.inst.map[r.pin] = role === 'v5' ? U.v5 : role === 'v3' ? U.v3 : U.gnd;
    r.netRole = role;
  }
  plan.reqs = reqs;
  plan.errors = [...new Set(errors)];
  return plan;
}

const pinToken = (b, label) => b.gpio[label];

// ------------------------------------------------------------------ KinCony: اللي موجود على البوردة نفسها
// الريلايهات والبازر وريموت IR مركبين على البوردة، فمش محتاجين توصيل ولا شرا
const CONTACTS = ['button', 'exit_btn', 'wall_switch', 'reed'];
function onboardParts(plan, errors) {
  const b = plan.board;
  let ri = 0;
  plan.parts.forEach(inst => {
    const P = PARTS[inst.pid];
    const sig = P.pins.filter(p => !isPowerRole(p.role) && !(inst.skip || []).includes(p.n));
    if (/^(relay[124]|ssr1)$/.test(inst.pid)) {
      inst.onboard = true;
      sig.forEach(p => {
        const r = b.relays[ri++];
        if (r) inst.map[p.n] = r[0];
        else errors.push(`البوردة ${b.short} فيها ${b.relays.length} ريلاي بس، والمشروع محتاج أكتر. اختار بوردة KinCony أكبر.`);
      });
    } else if (/^buzzer_/.test(inst.pid) && b.buzzer != null) {
      inst.onboard = true;
      b.gpio.BUZ = b.buzzer;
      sig.forEach(p => inst.map[p.n] = 'BUZ');
    } else if (b.onboard && b.onboard[inst.pid] != null) {
      inst.onboard = true;
      const lab = inst.pid.toUpperCase();
      b.gpio[lab] = b.onboard[inst.pid];
      sig.forEach(p => inst.map[p.n] = lab);
    }
  });
}

// ------------------------------------------------------------------ مكونات SmartNode + الأوامر
function toConfig(plan) {
  const b = plan.board, comps = [];
  plan.parts.forEach(inst => {
    const list = inst.comps(n => pinToken(b, inst.map[n]));
    if (b.kincony && inst.onboard) list.forEach(c => {
      delete c.open_drain;
      if (c.type === 'relay') { if (b.relayInv) c.inverted = true; else delete c.inverted; }
      if (c.type === 'buzzer') delete c.inverted;
    });
    comps.push(...list);
  });
  const rules = plan.rules.map(([when, event, d, cmd, delay]) => Object.assign({ when, event, do: d, cmd }, delay ? { delay } : {}));
  const cfg = { components: comps, rules };
  if ((plan.schedules || []).length) cfg.schedules = plan.schedules;
  if (b.wifi) {
    const rb = plan.parts.find(p => p.pid === 'reset_btn');
    cfg.system = { reset_pin: rb ? pinToken(b, rb.map['1']) : 0 };
    if (b.kincony && b.sys) Object.assign(cfg.system, JSON.parse(JSON.stringify(b.sys)));
  }
  return cfg;
}

// ------------------------------------------------------------------ الترتيب والرسم
function layout(plan) {
  const b = plan.board, geo = boardGeometry(b), W = 1320;
  const bx = Math.round((W - geo.w) / 2), by = 90;
  const items = plan.parts.filter(inst => !inst.onboard).map(inst => {
    const P = PARTS[inst.pid];
    const conns = P.pins.filter(p => inst.map[p.n]).map(p => ({ pin: p.n, role: (plan.reqs.find(r => r.inst === inst && r.pin === p.n) || {}).netRole || p.role, label: inst.map[p.n] }));
    const sig = conns.filter(c => !isPowerRole(c.role) && !['v5', 'v3', 'gnd'].includes(c.role));
    let side;
    if (sig.length) {
      const l = sig.filter(c => geo.pins[c.label][0].side === 'L').length;
      side = l > sig.length - l ? 'L' : (l < sig.length - l ? 'R' : geo.pins[sig[0].label][0].side);
    } else {
      const v = geo.pins[b.use.v5]; side = v ? v[0].side : 'L';
    }
    const ys = sig.map(c => geo.pins[c.label][0].y);
    const meanY = ys.length ? ys.reduce((a, c) => a + c, 0) / ys.length : geo.h - 40;
    const h = Math.max(P.h, conns.length * 24 + 34);
    return { inst, P, conns, side, meanY, w: P.w + 46, h };
  });
  // رصّ الأعمدة
  let maxY = by + geo.h;
  for (const side of ['L', 'R']) {
    const col = items.filter(i => i.side === side).sort((a, c) => a.meanY - c.meanY);
    let y = 20;
    col.forEach(it => {
      y = Math.max(y, by + it.meanY - it.h / 2);
      it.x = side === 'L' ? 24 : W - 24 - it.w; it.y = y;
      y += it.h + 38;
    });
    if (col.length) maxY = Math.max(maxY, y);
  }
  // الأسلاك
  const wires = []; let sigIdx = 0;
  items.forEach(it => {
    const n = it.conns.length, start = it.y + (it.h - (n - 1) * 24) / 2;
    it.pinPos = {};
    it.conns.forEach((c, i) => {
      const py = start + i * 24, px = it.side === 'L' ? it.x + it.w : it.x;
      it.pinPos[c.pin] = { x: px, y: py };
      const cands = geo.pins[c.label];
      const g = cands.filter(p => p.side === it.side).sort((a, d) => Math.abs(by + a.y - py) - Math.abs(by + d.y - py))[0] || cands[0];
      let color, cname;
      const own = it.inst.colors && it.inst.colors[c.pin];
      if (own) [color, cname] = own;
      else if (c.role === 'v5') [color, cname] = COLORS.v5;
      else if (c.role === 'v3') [color, cname] = COLORS.v3;
      else if (c.role === 'gnd') [color, cname] = COLORS.gnd;
      else { [color, cname] = COLORS.sig[sigIdx % COLORS.sig.length]; sigIdx++; }
      wires.push({ it, c, color, cname, bp: { x: bx + g.x, y: by + g.y, side: g.side }, pp: { x: px, y: py } });
    });
  });
  // قنوات الأسلاك (السلك اللي رايح للجنب التاني بيلف من فوق البوردة)
  const legs = { L: [], R: [] };
  wires.forEach(w => {
    w.cross = w.bp.side !== w.it.side;
    legs[w.bp.side].push({ w, leg: 0 });
    if (w.cross) legs[w.it.side].push({ w, leg: 1 });
  });
  let crossN = 0;
  wires.filter(w => w.cross).forEach(w => { w.topY = by - 16 - (crossN++) * 8; });
  for (const side of ['L', 'R']) {
    const span = l => l.w.cross ? 1e6 + (l.leg ? 0 : 1) : Math.abs(l.w.pp.y - l.w.bp.y);
    const ls = legs[side].sort((a, c) => span(a) - span(c));
    const colItems = items.filter(i => i.side === side);
    const colEdge = side === 'L' ? Math.max(0, ...colItems.map(i => i.x + i.w)) : Math.min(W, ...colItems.map(i => i.x));
    const edge = side === 'L' ? bx : bx + geo.w;
    const avail = Math.abs(edge - colEdge) - 50, step = Math.max(5, Math.min(11, avail / (ls.length + 1)));
    ls.forEach((l, i) => { const x = edge + (side === 'L' ? -1 : 1) * (34 + i * step); if (l.leg) l.w.ch2 = x; else l.w.ch1 = x; });
  }
  wires.forEach(w => {
    w.d = w.cross ? `M${w.bp.x} ${w.bp.y}H${w.ch1}V${w.topY}H${w.ch2}V${w.pp.y}H${w.pp.x}` : `M${w.bp.x} ${w.bp.y}H${w.ch1}V${w.pp.y}H${w.pp.x}`;
  });
  if (crossN) { const shift = Math.max(0, 16 + crossN * 8 - by + 10); if (shift) { /* مساحة كفاية فوق */ } }
  return { W, H: Math.ceil(maxY + 30), geo, bx, by, items, wires };
}

function partSvg(it, plan) {
  const { P, side } = it, aw = P.w, ax = side === 'L' ? 0 : 46;
  let s = `<g class="part" data-key="${it.inst.key}" transform="translate(${it.x} ${it.y})">`;
  s += `<rect class="halo" x="-8" y="-8" width="${it.w + 16}" height="${it.h + 16}" rx="16"/>`;
  s += `<g transform="translate(${ax} ${(it.h - P.h) / 2})">${P.art(aw, P.h)}</g>`;
  // شريط الرجول
  const hx = side === 'L' ? aw : 0;
  s += `<rect x="${hx}" y="${(it.h - it.conns.length * 24) / 2 - 8}" width="46" height="${it.conns.length * 24 + 16}" rx="6" fill="#0d0d0d" opacity=".85"/>`;
  it.conns.forEach(c => {
    const p = it.pinPos[c.pin], ly = p.y - it.y, lx = side === 'L' ? it.w : 0;
    s += `<circle cx="${lx}" cy="${ly}" r="4.5" fill="#d9b44a" stroke="#5a4700"/>`;
    s += T(side === 'L' ? lx - 9 : lx + 9, ly + 4, c.pin, 'ppin', side === 'L' ? 'end' : 'start');
  });
  s += T(it.w / 2, -14, it.inst.label, 'plabel');
  return s + '</g>';
}

function renderBench(plan, L) {
  let s = `<svg viewBox="0 0 ${L.W} ${L.H}" class="benchsvg" role="img" aria-label="رسمة التوصيل">${SVG_DEFS}`;
  s += `<g transform="translate(${L.bx} ${L.by})" class="boardg">${boardArt(plan.boardKey, L.geo)}</g>`;
  L.items.forEach(it => s += partSvg(it, plan));
  L.wires.forEach((w, i) => {
    s += `<g class="wire" data-key="${w.it.inst.key}" data-i="${i}"><path class="wcase" d="${w.d}" pathLength="1"/><path class="wcore" d="${w.d}" pathLength="1" stroke="${w.color}"/>` +
      `<circle class="wend" cx="${w.bp.x}" cy="${w.bp.y}" r="5" fill="${w.color}"/><circle class="wend" cx="${w.pp.x}" cy="${w.pp.y}" r="5" fill="${w.color}"/></g>`;
  });
  return s + '</svg>';
}

// ------------------------------------------------------------------ خطوات التوصيل
function makeSteps(plan, L) {
  const b = plan.board, esp = b.wifi, steps = [];
  const usbPos = plan.boardKey === 'nano' || plan.boardKey === 'uno' ? 'لفوق' : 'لتحت';
  steps.push({ key: null, title: 'جهّز البوردة', lines: [`حط البوردة ${b.name} قدامك، وخلي منفذ الـ USB ${usbPos} زي الرسمة. كل رجل مكتوب جنبها اسمها، والاسم مطبوع على البوردة نفسها كمان.`, 'متوصّلش البوردة بالكهربا ولا بالكمبيوتر غير لما تخلص كل الأسلاك.'] });
  const ob = plan.parts.filter(p => p.onboard);
  if (ob.length) steps.push({ key: null, title: 'اللي جوه البوردة', lines: ob.map(inst => {
    const labs = Object.values(inst.map).join(' و ');
    if (/^(relay|ssr)/.test(inst.pid)) return `<b>${inst.label}</b>: على ريلاي <code>${labs}</code> اللي على البوردة. الحمل بيتوصل على طرفي COM و NO بتوعه.`;
    if (/^buzzer/.test(inst.pid)) return `<b>${inst.label}</b>: البازر اللي على البوردة، مش محتاج توصيل.`;
    return `<b>${inst.label}</b>: موجود على البوردة، مش محتاج توصيل.`;
  }), notes: ['افصل الكهربا قبل ما توصل أي حمل 220 على الريلايهات.'] });
  const order = plan.parts.filter(p => !p.onboard && p.key !== 'psu' && p.pid !== 'cap').concat(plan.parts.filter(p => p.pid === 'cap'), plan.parts.filter(p => p.key === 'psu'));
  order.forEach(inst => {
    const P = PARTS[inst.pid], ws = L.wires.filter(w => w.it.inst === inst);
    const lines = ws.map(w => `<b style="color:${w.color === '#1b1b1b' ? 'inherit' : w.color}">سلك ${w.cname}</b>: من <code>${w.c.pin}</code> في ${inst.label} ← لـ <code>${w.c.label}</code> في البوردة`);
    const notes = [];
    if (P.note) notes.push(P.note);
    if (esp && P.noteEsp) notes.push(P.noteEsp);
    ws.forEach(w => { const n = b.notes[w.c.label]; if (n && !notes.includes(n)) notes.push(n); });
    steps.push({ key: inst.key, title: `وصّل ${inst.label}`, part: P.name, lines, notes });
  });
  if (b.kincony) steps.push({ key: null, title: 'الكهربا', lines: ['البوردة بتشتغل على أدابتر 12V DC (1A أو أكتر) على أطراف DC12V و GND.', 'الكابل الـ USB بتحرق بيه السوفت من الكمبيوتر أول مرة بس.'] });
  else if (plan.ans.power === 'usb' || !plan.ans.power) steps.push({ key: null, title: 'الكهربا', lines: ['المشروع هيشتغل من شاحن موبايل 5V 2A بالكابل في منفذ USB البوردة.', esp ? 'نفس الكابل بتحرق بيه السوفت من الكمبيوتر أول مرة.' : 'نفس الكابل بترفع بيه الكود من الكمبيوتر.'] });
  steps.push({ key: null, title: 'خلصت التوصيل', lines: [esp ? 'راجع كل سلك على الجدول. وبعدين روح لتبويب "الكود والتشغيل" واحرق SmartNode وحط الإعدادات.' : 'راجع كل سلك على الجدول. وبعدين روح لتبويب "الكود والتشغيل" وارفع الكود.', 'أول مرة شغّل من الكمبيوتر بالـ USB، ولو كل حاجة تمام ركّب الشاحن.'] });
  const rs = steps.find(x => x.key === 'relays');
  if (rs && plan.spareLeft) (rs.notes = rs.notes || []).push(`${plan.spareLeft} قناة في الموديول فاضلة من غير توصيل لأن رجول البوردة خلصت. تقدر تستخدمها بعدين لو غيّرت لبوردة أكبر (ESP32 أو KinCony).`);
  if (plan.proj.extraSteps) steps.splice(Math.max(steps.length - 1, 0), 0, ...plan.proj.extraSteps(plan.ans, plan));
  return steps;
}

// ------------------------------------------------------------------ قايمة الشرا
function makeBom(plan) {
  const b = plan.board, esp = b.wifi, rows = [];
  rows.push({ photo: plan.boardKey, name: b.name, shop: b.shop, desc: b.desc, qty: 1, art: () => boardThumb(plan.boardKey) });
  const counts = {};
  plan.parts.filter(p => !p.onboard).forEach(p => counts[p.pid] = (counts[p.pid] || 0) + 1);
  for (const [pid, n] of Object.entries(counts)) {
    const P = PARTS[pid];
    rows.push({ photo: P.photo, name: P.name, shop: P.shop, desc: P.desc, qty: n, art: () => `<svg viewBox="-6 -6 ${P.w + 12} ${P.h + 12}" class="thumb">${SVG_DEFS}${P.art(P.w, P.h)}</svg>` });
  }
  const extra = [];
  plan.parts.forEach(p => { const P = PARTS[p.pid]; (P.bom || []).forEach(x => extra.push(x)); if (esp) (P.bomEsp || []).forEach(x => extra.push(x)); });
  if (b.kincony) {
    if (Object.keys(counts).length) extra.push(Object.assign({}, EXTRAS.wires, { name: 'سلك 0.5 مم للأطراف (حساسات ومداخل)', shop: '0.5mm² wire / 22AWG' }));
    extra.push({ name: 'أدابتر 12V DC 1A أو أكتر', shop: '12V 1A DC power adapter', qty: 1 });
    extra.push(Object.assign({}, EXTRAS.usb, { name: 'كابل USB للبوردة (للحرق أول مرة)' }));
  } else {
  extra.push(EXTRAS.wires);
  extra.push(plan.ans.power === 'usb' || !plan.ans.power ? EXTRAS.usb : Object.assign({}, EXTRAS.usb, { name: 'كابل USB للبوردة (للحرق والبرمجة)' }));
  const pw = plan.reqs.filter(r => r.netRole === 'v5' || r.netRole === 'gnd').length;
  if (pw > 5) extra.push(EXTRAS.wago);
  if (plan.parts.some(p => p.pid === 'buzzer_npn' || p.pid === 'hlk') || (esp && plan.parts.some(p => PARTS[p.pid].bomEsp))) extra.push(EXTRAS.shrink);
  extra.push(EXTRAS.box);
  }
  if (plan.proj.extraBom) extra.push(...plan.proj.extraBom(plan.ans));
  const seen = new Set();
  extra.forEach(x => { if (seen.has(x.name)) return; seen.add(x.name); rows.push({ name: x.name, shop: x.shop, qty: x.qty, extra: true }); });
  return rows;
}

// ------------------------------------------------------------------ كود أردوينو (Uno / Nano)
function genSketch(plan, cfg) {
  const b = plan.board, comps = cfg.components, rules = cfg.rules;
  const kind = t => ({ relay: 'relay', light: 'relay', button: 'button', switch: 'switch', pir: 'pir', motion: 'pir', door: 'binary', reed: 'binary', water: 'binary', binary: 'binary', gas: 'analog', ldr: 'analog', soil: 'analog', rain: 'analog', analog: 'analog', dht22: 'dht', dht11: 'dht', dht: 'dht', ultrasonic: 'ultrasonic', buzzer: 'buzzer', rfid: 'rfid', keypad: 'keypad', servo: 'servo', ws2812: 'ws2812' }[t]);
  const inc = [], glob = [], setup = [], loop = [], act = [];
  const has = k => comps.some(c => kind(c.type) === k);
  const num = v => (v === undefined || v === null) ? null : Number(v);
  const thr = c => `${num(c.high) !== null}, ${num(c.high) ?? 0}, ${num(c.low) !== null}, ${num(c.low) ?? 0}, ${num(c.hyst) ?? 0}`;
  if (has('rfid')) inc.push('#include <SPI.h>', '#include <MFRC522.h>   // مكتبة MFRC522 (by GithubCommunity)');
  if (has('dht')) inc.push('#include <DHT.h>       // مكتبة DHT sensor library (by Adafruit)');
  if (has('keypad')) inc.push('#include <Keypad.h>    // مكتبة Keypad (by Mark Stanley, Alexander Brevig)');
  if (has('servo')) inc.push('#include <Servo.h>     // مكتبة Servo (موجودة مع Arduino IDE)');
  if (has('ws2812')) inc.push('#include <Adafruit_NeoPixel.h>   // مكتبة Adafruit NeoPixel');
  const defs = [];
  for (const c of comps) {
    const id = c.id, K = kind(c.type);
    glob.push(`// ---- ${c.name} (${c.type})`);
    if (K === 'relay') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      const on = c.inverted ? 'LOW' : 'HIGH', off = c.inverted ? 'HIGH' : 'LOW';
      glob.push(`bool st_${id} = false; unsigned long t_${id} = 0;`,
        `void set_${id}(bool v) {`, `  if (v == st_${id}) { if (v) t_${id} = millis(); return; }`, `  st_${id} = v; if (v) t_${id} = millis();`,
        `  digitalWrite(PIN_${id}, v ? ${on} : ${off});`, `  onEvent("${id}", v ? "ON" : "OFF");`, '}');
      setup.push(`digitalWrite(PIN_${id}, ${off}); pinMode(PIN_${id}, OUTPUT);`);
      if (c.default_on) setup.push(`set_${id}(true);   // شغال من أول ما البوردة تشتغل`);
      if (c.pulse_ms) loop.push(`if (st_${id} && millis() - t_${id} >= ${c.pulse_ms}UL) set_${id}(false);   // يقفل لوحده`);
      act.push(`if (!strcmp(id, "${id}")) { if (!strcmp(cmd, "ON")) set_${id}(true); else if (!strcmp(cmd, "OFF")) set_${id}(false); else if (!strcmp(cmd, "TOGGLE")) set_${id}(!st_${id}); return; }`);
    } else if (K === 'button') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      glob.push(`bool raw_${id} = false, stb_${id} = false, lf_${id} = false; unsigned long ch_${id} = 0, pr_${id} = 0, rl_${id} = 0; uint8_t ck_${id} = 0;`);
      setup.push(`pinMode(PIN_${id}, INPUT_PULLUP);`);
      loop.push(`{ // ${c.name}`, `  bool r = digitalRead(PIN_${id}) == LOW;`, `  if (r != raw_${id}) { raw_${id} = r; ch_${id} = millis(); }`,
        `  if (millis() - ch_${id} > 30 && stb_${id} != raw_${id}) { stb_${id} = raw_${id}; if (stb_${id}) { pr_${id} = millis(); lf_${id} = false; } else if (!lf_${id}) { ck_${id}++; rl_${id} = millis(); } }`,
        `  if (stb_${id} && !lf_${id} && millis() - pr_${id} > 800) { lf_${id} = true; ck_${id} = 0; onEvent("${id}", "LONG"); }`,
        `  if (!stb_${id} && ck_${id} && millis() - rl_${id} > 300) { onEvent("${id}", ck_${id} >= 2 ? "DOUBLE" : "PRESS"); ck_${id} = 0; }`, '}');
    } else if (K === 'switch' || K === 'binary') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      const pull = K === 'switch' || c.pullup, inv = K === 'switch' ? false : !!c.inverted;
      glob.push(`bool st_${id} = false, raw_${id} = false; unsigned long t_${id} = 0;`,
        `bool read_${id}() { bool v = digitalRead(PIN_${id}) == HIGH; return ${inv ? '!v' : 'v'}; }`);
      setup.push(`pinMode(PIN_${id}, ${pull ? 'INPUT_PULLUP' : 'INPUT'}); st_${id} = raw_${id} = read_${id}();`);
      loop.push(`{ bool r = read_${id}(); if (r != raw_${id}) { raw_${id} = r; t_${id} = millis(); }`,
        `  if (st_${id} != raw_${id} && millis() - t_${id} >= 50) { st_${id} = raw_${id}; onEvent("${id}", st_${id} ? "ON" : "OFF"); } }`);
    } else if (K === 'pir') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      glob.push(`bool st_${id} = false; unsigned long t_${id} = 0;`);
      setup.push(`pinMode(PIN_${id}, INPUT);`);
      loop.push(`{ bool v = digitalRead(PIN_${id}) == HIGH;`, `  if (v) { t_${id} = millis(); if (!st_${id}) { st_${id} = true; onEvent("${id}", "ON"); } }`,
        `  else if (st_${id} && millis() - t_${id} >= ${(c.timeout || 0) * 1000}UL) { st_${id} = false; onEvent("${id}", "OFF"); } }`);
    } else if (K === 'analog') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      glob.push(`int8_t z_${id} = 0; unsigned long t_${id} = 0;`);
      const warm = c.type === 'gas' ? 60000 : 0;
      loop.push(`if (millis() - t_${id} >= 2000UL${warm ? ` && millis() > ${warm}UL` : ''}) {   // ${c.name}${warm ? ' (بيسخن أول دقيقة)' : ''}`,
        `  t_${id} = millis(); long s = 0; for (byte i = 0; i < 8; i++) s += analogRead(PIN_${id});`,
        `  float p = (s / 8) * 100.0 / 1023.0;${c.invert ? ' p = 100.0 - p;' : ''}`,
        `  Serial.print(F("${id} %: ")); Serial.println(p);`,
        `  const char* e = zoneCheck(p, z_${id}, ${thr(c)}); if (e) onEvent("${id}", e);`, '}');
    } else if (K === 'dht') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      glob.push(`DHT dht_${id}(PIN_${id}, ${c.type === 'dht11' ? 'DHT11' : 'DHT22'});`, `int8_t z_${id} = 0; unsigned long t_${id} = 0;`);
      setup.push(`dht_${id}.begin();`);
      loop.push(`if (millis() - t_${id} >= 5000UL) {   // ${c.name}`, `  t_${id} = millis(); float t = dht_${id}.readTemperature(), h = dht_${id}.readHumidity();`,
        `  if (!isnan(t)) { Serial.print(F("${id} C: ")); Serial.print(t); Serial.print(F("  %: ")); Serial.println(h);`,
        `    const char* e = zoneCheck(t, z_${id}, ${thr(c)}); if (e) onEvent("${id}", e); }`, '}');
    } else if (K === 'ultrasonic') {
      defs.push(`#define PIN_${id}_TRIG ${c.trig}`, `#define PIN_${id}_ECHO ${c.echo}`);
      glob.push(`int8_t z_${id} = 0; unsigned long t_${id} = 0;`);
      setup.push(`pinMode(PIN_${id}_TRIG, OUTPUT); pinMode(PIN_${id}_ECHO, INPUT);`);
      loop.push(`if (millis() - t_${id} >= 1000UL) {   // ${c.name}`, `  t_${id} = millis();`,
        `  digitalWrite(PIN_${id}_TRIG, LOW); delayMicroseconds(2); digitalWrite(PIN_${id}_TRIG, HIGH); delayMicroseconds(10); digitalWrite(PIN_${id}_TRIG, LOW);`,
        `  unsigned long d = pulseIn(PIN_${id}_ECHO, HIGH, 30000UL);`,
        `  if (d) { float cm = d * 0.0343 / 2.0; Serial.print(F("${id} cm: ")); Serial.println(cm);`,
        `    const char* e = zoneCheck(cm, z_${id}, ${thr(c)}); if (e) onEvent("${id}", e); }`, '}');
    } else if (K === 'buzzer') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      const on = c.inverted ? 'LOW' : 'HIGH', off = c.inverted ? 'HIGH' : 'LOW';
      glob.push(`uint8_t m_${id} = 0; bool o_${id} = false; int n_${id} = 0; unsigned long t_${id} = 0;   // 0 ساكت، 1 شغال، 2 صفارات، 3 إنذار`,
        `void out_${id}(bool v) { o_${id} = v; digitalWrite(PIN_${id}, v ? ${on} : ${off}); }`);
      setup.push(`pinMode(PIN_${id}, OUTPUT); out_${id}(false);`);
      loop.push(`if (m_${id} == 2 && millis() - t_${id} >= 150) { t_${id} = millis(); out_${id}(!o_${id}); if (--n_${id} <= 0) { out_${id}(false); m_${id} = 0; } }`,
        `else if (m_${id} == 3 && millis() - t_${id} >= 400) { t_${id} = millis(); out_${id}(!o_${id}); }`);
      act.push(`if (!strcmp(id, "${id}")) {`, `  if (!strcmp(cmd, "OFF")) { out_${id}(false); m_${id} = 0; }`, `  else if (!strcmp(cmd, "ON")) { out_${id}(true); m_${id} = 1; }`,
        `  else if (!strncmp(cmd, "BEEP", 4)) { int k = 2; if (cmd[4] == ':') k = atoi(cmd + 5); if (k < 1) k = 1; out_${id}(true); t_${id} = millis(); n_${id} = k * 2 - 1; m_${id} = 2; }`,
        `  else if (!strcmp(cmd, "ALARM")) { out_${id}(true); t_${id} = millis(); m_${id} = 3; }`, '  return;', '}');
    } else if (K === 'keypad') {
      const nc = (c.cols || []).length;
      defs.push(`// كيباد ${c.name}: الصفوف ${c.rows.join(', ')} ، الأعمدة ${c.cols.join(', ')}`);
      glob.push(`char km_${id}[] = "${nc === 3 ? '123456789*0#' : '123A456B789C*0#D'}";`,
        `byte rows_${id}[4] = { ${c.rows.join(', ')} };`, `byte cols_${id}[${nc}] = { ${c.cols.join(', ')} };`,
        `Keypad kp_${id}(km_${id}, rows_${id}, cols_${id}, 4, ${nc});`,
        `// الأكواد المسموحة: اكتب الكود على الكيباد وبعدين #`,
        `const char* const CODES_${id}[] = { ${(c.codes || ['1234']).map(x => JSON.stringify(String(x))).join(', ')} };`,
        `String typed_${id};`);
      loop.push(`{ char k = kp_${id}.getKey();   // ${c.name}`, `  if (k == '*') typed_${id} = "";`,
        `  else if (k == '#') { bool ok = false; for (byte i = 0; i < sizeof(CODES_${id}) / sizeof(CODES_${id}[0]); i++) if (typed_${id} == CODES_${id}[i]) ok = true; typed_${id} = ""; onEvent("${id}", ok ? "GRANTED" : "DENIED"); }`,
        `  else if (k && typed_${id}.length() < 12) typed_${id} += k; }`);
    } else if (K === 'servo') {
      defs.push(`#define PIN_${id} ${c.pin}`);
      const op = c.open ?? 90, cl = c.close ?? 0;
      glob.push(`Servo sv_${id}; int ang_${id} = ${cl}; unsigned long t_${id} = 0;`,
        `void go_${id}(int a) { a = constrain(a, 0, 180); if (a == ang_${id}) return; ang_${id} = a; sv_${id}.write(a); if (a == ${op}) t_${id} = millis(); onEvent("${id}", a == ${op} ? "OPEN" : a == ${cl} ? "CLOSE" : "MOVE"); }`);
      setup.push(`sv_${id}.attach(PIN_${id}); sv_${id}.write(${cl});`);
      if (c.pulse_ms) loop.push(`if (ang_${id} == ${op} && millis() - t_${id} >= ${c.pulse_ms}UL) go_${id}(${cl});   // يقفل لوحده`);
      act.push(`if (!strcmp(id, "${id}")) { if (!strcmp(cmd, "OPEN") || !strcmp(cmd, "ON")) go_${id}(${op}); else if (!strcmp(cmd, "CLOSE") || !strcmp(cmd, "OFF")) go_${id}(${cl}); else if (!strcmp(cmd, "TOGGLE")) go_${id}(ang_${id} == ${op} ? ${cl} : ${op}); else if (isdigit(cmd[0])) go_${id}(atoi(cmd)); return; }`);
    } else if (K === 'ws2812') {
      defs.push(`#define PIN_${id} ${c.pin}`, `#define COUNT_${id} ${c.count || 30}`);
      glob.push(`Adafruit_NeoPixel px_${id}(COUNT_${id}, PIN_${id}, NEO_GRB + NEO_KHZ800);`,
        `uint8_t r_${id} = 255, g_${id} = 180, b_${id} = 80; int lv_${id} = 0, last_${id} = 100; bool rb_${id} = false; uint16_t hue_${id} = 0; unsigned long t_${id} = 0;`,
        `void show_${id}() { px_${id}.setBrightness(lv_${id} * 255 / 100); if (!rb_${id}) for (int i = 0; i < COUNT_${id}; i++) px_${id}.setPixelColor(i, px_${id}.Color(r_${id}, g_${id}, b_${id})); px_${id}.show(); }`,
        `void level_${id}(int l) { l = constrain(l, 0, 100); bool was = lv_${id} > 0; lv_${id} = l; if (l) last_${id} = l; show_${id}(); if (was != (l > 0)) onEvent("${id}", l ? "ON" : "OFF"); }`);
      setup.push(`px_${id}.begin(); show_${id}();`);
      loop.push(`if (rb_${id} && lv_${id} && millis() - t_${id} >= 30) { t_${id} = millis(); hue_${id} += 256; for (int i = 0; i < COUNT_${id}; i++) px_${id}.setPixelColor(i, px_${id}.gamma32(px_${id}.ColorHSV(hue_${id} + (uint32_t)i * 65536UL / COUNT_${id}))); px_${id}.show(); }`);
      act.push(`if (!strcmp(id, "${id}")) {`, `  if (!strcmp(cmd, "ON")) level_${id}(last_${id});`, `  else if (!strcmp(cmd, "OFF")) level_${id}(0);`,
        `  else if (!strcmp(cmd, "TOGGLE")) level_${id}(lv_${id} ? 0 : last_${id});`,
        `  else if (!strcmp(cmd, "RAINBOW")) { rb_${id} = true; if (!lv_${id}) level_${id}(last_${id}); }`,
        `  else if (cmd[0] == '#' && strlen(cmd) == 7) { long v = strtol(cmd + 1, 0, 16); r_${id} = v >> 16; g_${id} = (v >> 8) & 255; b_${id} = v & 255; rb_${id} = false; if (!lv_${id}) level_${id}(last_${id}); else show_${id}(); }`,
        `  else if (isdigit(cmd[0])) level_${id}(atoi(cmd));`, '  return;', '}');
    } else if (K === 'rfid') {
      defs.push(`#define PIN_${id}_SS ${c.ss}`, `#define PIN_${id}_RST ${c.rst}`);
      glob.push(`MFRC522 rfid_${id}(PIN_${id}_SS, PIN_${id}_RST);`,
        `// الكروت المسموحة: المس الكارت للقارئ، وانسخ الـ UID اللي هيظهر في Serial Monitor، وحطه هنا بين علامتين " "`,
        `// مثال: const char* const ALLOWED_${id}[] = { "A1B2C3D4", "0FAB12CD" };`,
        `const char* const ALLOWED_${id}[] = { "" };`,
        `String last_${id}; unsigned long tl_${id} = 0, tp_${id} = 0;`);
      setup.push(`SPI.begin(); rfid_${id}.PCD_Init();`);
      loop.push(`if (millis() - tp_${id} >= 100) {   // ${c.name}`, `  tp_${id} = millis();`,
        `  if (rfid_${id}.PICC_IsNewCardPresent() && rfid_${id}.PICC_ReadCardSerial()) {`,
        `    String uid; for (byte i = 0; i < rfid_${id}.uid.size; i++) { if (rfid_${id}.uid.uidByte[i] < 0x10) uid += '0'; uid += String(rfid_${id}.uid.uidByte[i], HEX); }`,
        `    uid.toUpperCase(); rfid_${id}.PICC_HaltA(); rfid_${id}.PCD_StopCrypto1();`,
        `    if (uid == last_${id} && millis() - tl_${id} < 2000) { tl_${id} = millis(); }`,
        `    else {`, `      last_${id} = uid; tl_${id} = millis(); Serial.print(F("Card UID: ")); Serial.println(uid);`,
        `      bool any = false, ok = false;`,
        `      for (byte i = 0; i < sizeof(ALLOWED_${id}) / sizeof(ALLOWED_${id}[0]); i++) if (ALLOWED_${id}[i][0]) { any = true; if (uid.equalsIgnoreCase(ALLOWED_${id}[i])) ok = true; }`,
        `      onEvent("${id}", !any ? "CARD" : (ok ? "GRANTED" : "DENIED"));`, '    }', '  }', '}');
    }
  }
  const ruleLines = rules.map(r => r.event === '*' ? `  if (!strcmp(id, "${r.when}")) act("${r.do}", "${r.cmd}");` : `  if (!strcmp(id, "${r.when}") && !strcmp(ev, "${r.event}")) act("${r.do}", "${r.cmd}");`);
  const ind = (arr, n) => arr.map(l => ' '.repeat(n) + l).join('\n');
  return `/*
  ${plan.proj.name}
  البوردة: ${b.name}
  الكود ده اتعمل أوتوماتيك من مصمم مشاريع SmartNode.

  طريقة الرفع:
   1) افتح Arduino IDE ← Tools ← Board ← ${plan.boardKey === 'nano' ? 'Arduino Nano (ولو الرفع فشل: Processor ← ATmega328P (Old Bootloader))' : 'Arduino Uno'}
   2) Tools ← Port ← اختار البورت بتاع البوردة
   3) Upload، وبعدين افتح Serial Monitor على 9600
${inc.length ? '   المكتبات (من Library Manager): ' + inc.map(l => l.split('//')[1] ? l.split('//')[1].trim() : '').filter(Boolean).join(' ، ') + '\n' : ''}*/
${inc.join('\n')}

// ================= الرجول
${defs.join('\n')}

void onEvent(const char* id, const char* ev);
void act(const char* id, const char* cmd);

// الحدود: 1 = عدّى الحد الأعلى (HIGH)، -1 = تحت الحد الأدنى (LOW)، 0 = طبيعي (NORMAL)
const char* zoneCheck(float v, int8_t &z, bool hH, float hi, bool hL, float lo, float hy) {
  int8_t n = z;
  if (hH && v > hi) n = 1;
  else if (hL && v < lo) n = -1;
  else if (z == 1 && (!hH || v < hi - hy)) n = 0;
  else if (z == -1 && (!hL || v > lo + hy)) n = 0;
  if (n == z) return 0;
  z = n;
  return n == 1 ? "HIGH" : (n == -1 ? "LOW" : "NORMAL");
}

// ================= المكونات
${glob.join('\n')}

void setup() {
  Serial.begin(9600);
${ind(setup, 2)}
  Serial.println(F("SmartNode ready"));
}

void loop() {
${ind(loop, 2)}
}

// ================= تنفيذ أمر على مكون
void act(const char* id, const char* cmd) {
${ind(act, 2)}
}

// ================= الأوامر التلقائية: لما يحصل حدث نفّذ أمر
void onEvent(const char* id, const char* ev) {
  static uint8_t depth = 0;
  Serial.print(id); Serial.print(F(" -> ")); Serial.println(ev);
  if (depth > 3) return;
  depth++;
${ruleLines.join('\n') || '  // مفيش أوامر تلقائية'}
  depth--;
}
`;
}
