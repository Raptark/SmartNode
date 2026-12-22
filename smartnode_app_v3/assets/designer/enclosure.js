// =====================================================================
//  علبة 3D لكل مشروع: بتتصمم لوحدها من البوردة والقطع
//  - القاعدة: أرضية + 4 حيطان + أعمدة مسامير في الأركان + رجول للبوردة
//  - الغطا: لوح فيه فتحات الحساسات اللي لازم تبص برا + حافة بتدخل جوه القاعدة
//  - الحيطان: فتحة USB، وفتحات الكابلات، وفتحات تهوية، وفتحات الحساسات اللي على الجنب
//  كل الأشكال صناديق متجمعة (من غير CSG)، فالـ STL بيطلع في المتصفح على طول
// =====================================================================

const ENC = {
  wall: 2.2, floor: 2.0, lid: 2.4, lip: 1.4, lipH: 3, gap: 0.35,
  post: 7, screwHole: 2.6, lidHole: 3.4, standoff: 5, res: 0.4,
};

// أبعاد البوردات (طول × عرض × ارتفاع بالمللي)، والـ USB على الطرف القصير
const ENC_BOARDS = {
  nodemcu: [58, 31, 13], d1mini: [35, 26, 9], d1r2: [69, 54, 15], esp32: [52, 28, 13], esp32_38: [55, 28, 13],
  uno: [69, 54, 15], nano: [43, 18, 9], mega: [102, 54, 15], esp32cam: [40, 27, 24],
};

// كل قطعة: فين بتتركب، ومقاسها، والفتحة اللي محتاجاها
//  floor: جوه على الأرضية · lid: تحت الغطا وبتبص من فتحة فيه · wall: على حيطة بفتحة · ext: برا العلبة (فتحة سلك بس)
const ENC_PARTS = {
  relay1: { at: 'floor', s: [50, 26, 19], cable: 1 }, relay2: { at: 'floor', s: [51, 39, 19], cable: 1 },
  relay4: { at: 'floor', s: [75, 55, 19], cable: 2 }, relay8: { at: 'floor', s: [138, 56, 19], cable: 2 },
  relay16: { at: 'floor', s: [180, 80, 20], cable: 3 }, ssr1: { at: 'floor', s: [56, 25, 24], cable: 1 },
  rc522: { at: 'lid', s: [60, 40], hang: 5, pocket: true, label: 'قارئ الكروت (تحت الغطا، الغطا أرفع فوقه)' },
  buzzer_mod: { at: 'floor', s: [33, 13, 13], sound: true }, buzzer_npn: { at: 'floor', s: [14, 14, 12], sound: true },
  button: { at: 'lid', s: [16, 16], hang: 12, hole: 12.5, label: 'زرار (فتحة 12 مم)' },
  exit_btn: { at: 'ext', label: 'زرار الخروج (على الحيطة جنب الباب)' }, wall_switch: { at: 'ext', label: 'مفتاح الحيطة' },
  reset_btn: { at: 'wall', side: 'front', hole: 3.5, s: [12, 12, 8], label: 'زرار الريسيت (تضغطه بسلك من الفتحة)' },
  pir: { at: 'lid', s: [33, 25], hang: 26, hole: 23.5, label: 'حساس الحركة (العدسة طالعة من الغطا)' },
  mq2: { at: 'lid', s: [32, 22], hang: 18, hole: 20.5, label: 'حساس الغاز (طالع من الغطا)' },
  dht22: { at: 'wall', side: 'back', s: [28, 15, 10], vent: true, label: 'حساس الحرارة (جنب فتحات التهوية)' },
  bme280: { at: 'wall', side: 'back', s: [16, 12, 4], vent: true, label: 'حساس الجو (جنب فتحات التهوية)' },
  water: { at: 'ext', label: 'لوحة المية (على الأرض)' }, rain: { at: 'ext', label: 'لوحة المطر (برا)' },
  soil: { at: 'ext', label: 'حساس التربة (في الزرع)' }, ds18b20: { at: 'ext', label: 'مجس الحرارة' },
  reed: { at: 'ext', label: 'حساس الباب' }, laser: { at: 'ext', label: 'الليزر' }, servo: { at: 'ext', label: 'السيرفو' },
  ws2812: { at: 'ext', label: 'شريط الليد' }, flow: { at: 'ext', label: 'حساس التدفق (على الماسورة)' },
  keypad: { at: 'lid', s: [24, 6], hang: 0, slot: [22, 2.6], label: 'الكيباد ملزوق فوق الغطا، وشريطه داخل من الشق' },
  ldr: { at: 'lid', s: [14, 14], hang: 8, hole: 6, label: 'حساس الضوء' },
  flame: { at: 'wall', side: 'front', hole: 6, s: [32, 14, 8], label: 'حساس اللهب (بيبص من الفتحة)' },
  vibration: { at: 'floor', s: [32, 14, 10] },
  hcsr04: { at: 'wall', side: 'front', twin: 16.5, s: [45, 20, 15], label: 'حساس المسافة (العينين طالعين من الحيطة)' },
  ir_rx: { at: 'wall', side: 'front', hole: 6, s: [20, 15, 8], label: 'مستقبل الريموت' },
  ir_tx: { at: 'wall', side: 'front', hole: 5.5, s: [20, 15, 8], label: 'مرسل الريموت (الليد بيبص من الفتحة)' },
  pzem: { at: 'floor', s: [75, 31, 22], cable: 1, mains: true }, cap: { at: 'floor', s: [13, 13, 26] },
  hlk: { at: 'floor', s: [34, 20, 16], mains: true }, adapter: { at: 'ext', dcJack: true, label: 'الأدابتر (فيشة DC)' },
};

// ------------------------------------------------------------------ 2D: لوح فيه فتحات ← مستطيلات
// shape: {w, h, holes:[{t:'r',x,y,w,h} | {t:'c',x,y,d}]} ← مستطيلات [x0,y0,x1,y1] اللي فاضلة من اللوح
function encSlab(w, h, holes) {
  const res = ENC.res, rows = [];
  for (let y = 0; y < h - 1e-6; y += res) {
    const y1 = Math.min(h, y + res), ym = (y + y1) / 2;
    const cuts = [];
    for (const o of holes) {
      if (o.t === 'r') { if (ym > o.y && ym < o.y + o.h) cuts.push([o.x, o.x + o.w]); }
      else { const r = o.d / 2, dy = ym - o.y; if (Math.abs(dy) < r) { const dx = Math.sqrt(r * r - dy * dy); cuts.push([o.x - dx, o.x + dx]); } }
    }
    cuts.sort((a, b) => a[0] - b[0]);
    const seg = []; let x = 0;
    for (const [a, b] of cuts) { if (a > x + 0.05) seg.push([x, Math.min(a, w)]); x = Math.max(x, b); }
    if (x < w - 0.05) seg.push([x, w]);
    rows.push({ y0: y, y1, seg: seg.map(s => s.map(v => Math.round(v * 20) / 20)) });
  }
  // نلم الصفوف المتشابهة فوق بعض في مستطيل واحد
  const out = []; let open = new Map();
  for (const r of rows) {
    const next = new Map();
    for (const s of r.seg) {
      const k = s.join(',');
      if (open.has(k)) { const o = open.get(k); o[3] = r.y1; next.set(k, o); open.delete(k); }
      else next.set(k, [s[0], r.y0, s[1], r.y1]);
    }
    open.forEach(o => out.push(o)); open = next;
  }
  open.forEach(o => out.push(o));
  return out;
}

// ------------------------------------------------------------------ 3D
function encMesh() { return { tris: [] }; }
function encBox(m, x0, y0, z0, x1, y1, z1) {
  if (x1 - x0 < 0.01 || y1 - y0 < 0.01 || z1 - z0 < 0.01) return;
  const v = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]];
  const f = [[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [1, 2, 6], [1, 6, 5], [2, 3, 7], [2, 7, 6], [3, 0, 4], [3, 4, 7]];
  f.forEach(t => m.tris.push([v[t[0]], v[t[1]], v[t[2]]]));
}
// لوح في مستوى (u,v) ممدود في الاتجاه التالت: map(u,v,w) ← [x,y,z]
function encPlate(m, w, h, holes, t, map) {
  for (const [u0, v0, u1, v1] of encSlab(w, h, holes)) {
    const a = map(u0, v0, 0), b = map(u1, v1, t);
    encBox(m, Math.min(a[0], b[0]), Math.min(a[1], b[1]), Math.min(a[2], b[2]), Math.max(a[0], b[0]), Math.max(a[1], b[1]), Math.max(a[2], b[2]));
  }
}

// ------------------------------------------------------------------ ترتيب القطع (رفوف)
function encPack(items, maxW) {
  let x = 0, y = 0, rowH = 0, W = 0;
  for (const it of items) {
    if (x > 0 && x + it.w > maxW) { y += rowH + 4; x = 0; rowH = 0; }
    it.x = x; it.y = y; x += it.w + 4; rowH = Math.max(rowH, it.h); W = Math.max(W, x - 4);
  }
  return { w: W, h: y + rowH };
}

// ------------------------------------------------------------------ التصميم
function encDesign(plan) {
  const b = plan.board;
  if (b.kincony) return { none: 'بوردات KinCony بتيجي في علبة جاهزة بتتركب على قضيب DIN في لوحة الكهربا، فمش محتاجة طباعة. الحساسات بتتوصل على أطرافها من برا.' };
  const bs = ENC_BOARDS[plan.boardKey] || [55, 30, 13];
  const floor = [{ key: 'board', w: bs[0] + 2, h: bs[1] + 2, z: bs[2] + ENC.standoff, board: true, name: b.name }];
  const lid = [], walls = { front: [], back: [] }, ext = [];
  let sound = false, vent = false, mains = false, dcJack = false, cables = 1; // كابل الكهربا دايمًا
  const counts = {};
  for (const p of plan.parts) {
    if (p.onboard) continue;
    let E = ENC_PARTS[p.pid];
    if (!E) continue;
    // قارئ البوابة البعيد بكابل: بيتحط في علبة صغيرة لوحده
    if (p.pid === 'rc522' && plan.ans && plan.ans.reader_at === 'cable') E = { at: 'ext', label: 'القارئ (في علبته الصغيرة جنب الباب)', reader: true };
    counts[p.pid] = (counts[p.pid] || 0) + 1;
    const nm = (PARTS[p.pid] || {}).name || p.pid;
    if (E.sound) sound = true;
    if (E.vent) vent = true;
    if (E.mains) mains = true;
    if (E.dcJack) dcJack = true;
    if (E.cable) cables += E.cable;
    if (E.at === 'floor') floor.push({ key: p.pid, w: E.s[0], h: E.s[1], z: E.s[2], name: nm });
    else if (E.at === 'lid') lid.push({ key: p.pid, w: E.s[0] + 4, h: E.s[1] + 4, E, name: nm });
    else if (E.at === 'wall') { walls[E.side].push({ E, name: nm }); floor.push({ key: p.pid, w: E.s[0], h: E.s[1], z: E.s[2], name: nm, nearWall: E.side }); }
    else { ext.push({ E, name: nm }); cables += 1; }
  }
  // مكان القطع جوه (البوردة الأول، والـ USB بتاعها على الحيطة الشمال)
  const area = floor.reduce((a, f) => a + (f.w + 4) * (f.h + 4), 0) + lid.reduce((a, f) => a + f.w * f.h, 0) * 0.3;
  const maxW = Math.max(...floor.map(f => f.w), ...lid.map(f => f.w), Math.sqrt(area * 1.7));
  const fp = encPack(floor, maxW), lp = encPack(lid.slice().sort((a, c) => c.w * c.h - a.w * a.h), maxW);
  const post = ENC.post, pad = post + 3;
  let L = Math.max(fp.w, lp.w, 40) + 2 * pad, W = Math.max(fp.h, lp.h, 30) + 2 * pad;
  // الحيطة الأمامية والخلفية لازم تساع فتحاتها
  const frontNeed = walls.front.reduce((a, x) => a + (x.E.twin ? 45 : 16), 0) + 2 * pad;
  const backNeed = (vent ? 40 : 0) + 2 * pad;
  L = Math.max(L, frontNeed, backNeed);
  L = Math.ceil(L); W = Math.ceil(W);
  floor.forEach(f => { f.x += pad; f.y += pad; });
  lid.forEach(f => { f.x += pad + (L - 2 * pad - lp.w) / 2; f.y += pad + (W - 2 * pad - lp.h) / 2; });
  const hangMax = lid.reduce((a, f) => Math.max(a, f.E.hang || 0), 0);
  const floorMax = floor.reduce((a, f) => Math.max(a, f.z), 0);
  // الارتفاع: اللي على الأرضية + اللي متعلق في الغطا (لو فوق بعض) + مسافة أمان
  const H = Math.ceil(Math.max(28, floorMax + 6, hangMax + 8, Math.min(floorMax + hangMax + 4, 70)));
  return { L, W, H, floor, lid, walls, ext, sound, vent, mains, dcJack, cables: Math.min(cables, 4), counts, board: floor[0], boardKey: plan.boardKey,
    cam: plan.boardKey === 'esp32cam', reader: ext.some(e => e.E.reader) };
}

// الفتحات: بتتحسب مرة واحدة وبتستخدمها القاعدة والغطا والشرح
function encFeatures(d) {
  const w = ENC.wall, F = { left: [], right: [], front: [], back: [], lid: [], lidPocket: [], floor: [] };
  const zIn = (z) => ENC.floor + z;
  // USB البوردة: على الحيطة الشمال قصاد طرف البوردة
  const bd = d.board, by = bd.y + bd.h / 2;
  F.left.push({ t: 'r', x: by - 7, y: zIn(ENC.standoff - 1.5), w: 14, h: 9, why: 'فتحة USB للبوردة (للحرق والكهربا)' });
  if (d.dcJack) F.left.push({ t: 'c', x: Math.min(d.W - 10, by + 16), y: zIn(10), d: 8, why: 'فيشة الأدابتر DC' });
  // الكابلات (كهربا وأحمال وحساسات برا): على الحيطة اليمين
  for (let i = 0; i < d.cables; i++) F.right.push({ t: 'c', x: (d.W / (d.cables + 1)) * (i + 1), y: zIn(8), d: i === 0 && d.mains ? 12.5 : 7.5, why: i === 0 && d.mains ? 'جلاند PG7 لسلك الكهربا 220' : 'فتحة كابل' });
  // الحيطة الأمامية: الحساسات اللي بتبص لقدام
  let fx = ENC.post + 6;
  for (const it of d.walls.front) {
    const E = it.E;
    if (E.twin) { F.front.push({ t: 'c', x: fx + 8.5, y: zIn(10), d: E.twin, why: it.name }, { t: 'c', x: fx + 34.5, y: zIn(10), d: E.twin, why: '' }); fx += 48; }
    else { F.front.push({ t: 'c', x: fx + 4, y: zIn(E.hole < 5 ? 6 : 9), d: E.hole, why: it.name }); fx += 16; }
  }
  // تهوية للحساسات اللي بتقيس الجو، على الحيطة الخلفية
  if (d.vent) for (let i = 0; i < 6; i++) F.back.push({ t: 'r', x: ENC.post + 6 + i * 5.5, y: zIn(4), w: 2.2, h: Math.min(16, d.H - 10), why: i ? '' : 'تهوية لحساس الجو' });
  // الغطا
  for (const it of d.lid) {
    const E = it.E, cx = it.x + it.w / 2, cy = it.y + it.h / 2;
    if (E.hole) F.lid.push({ t: 'c', x: cx, y: cy, d: E.hole, why: E.label });
    if (E.slot) F.lid.push({ t: 'r', x: cx - E.slot[0] / 2, y: cy - E.slot[1] / 2, w: E.slot[0], h: E.slot[1], why: E.label });
    if (E.pocket) F.lidPocket.push({ t: 'r', x: it.x + 1, y: it.y + 1, w: it.w - 2, h: it.h - 2, why: E.label });
  }
  if (d.sound) { const sx = d.L - ENC.post - 18, sy = ENC.post + 8; for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) F.lid.push({ t: 'c', x: sx + i * 5, y: sy + j * 5, d: 2.4, why: i || j ? '' : 'فتحات صوت البازر' }); }
  if (d.cam) { const c = d.board; F.lid.push({ t: 'c', x: c.x + c.w / 2, y: c.y + c.h * 0.45, d: 9, why: 'عدسة الكاميرا' }, { t: 'c', x: c.x + c.w / 2 + 11, y: c.y + c.h * 0.45, d: 5, why: 'لمبة الفلاش' }); }
  // مسمارين لتركيب العلبة على الحيطة (من جوه الأرضية)
  F.floor.push({ t: 'c', x: d.L / 2 - Math.min(25, d.L / 4), y: d.W / 2, d: 4.5, why: 'مسمار تثبيت على الحيطة' }, { t: 'c', x: d.L / 2 + Math.min(25, d.L / 4), y: d.W / 2, d: 4.5, why: '' });
  return F;
}

// ------------------------------------------------------------------ القاعدة والغطا (أبعاد خارجية)
function encBase(d, F) {
  const m = encMesh(), w = ENC.wall, OL = d.L + 2 * w, OW = d.W + 2 * w, H = d.H + ENC.floor;
  const off = (arr, dx, dy) => arr.map(o => Object.assign({}, o, { x: o.x + dx, y: o.y + dy }));
  // الأرضية
  encPlate(m, OL, OW, off(F.floor, w, w).filter(o => o.d), ENC.floor, (u, v, t) => [u, v, t]);
  // الحيطان: أمام (y=0)، ورا (y=OW-w)، شمال (x=0)، يمين (x=OL-w). الفتحات إحداثياتها (على طول الحيطة، الارتفاع)
  encPlate(m, OL, H, off(F.front, w, 0), w, (u, v, t) => [u, t, v]);
  encPlate(m, OL, H, off(F.back, w, 0), w, (u, v, t) => [u, OW - w + t, v]);
  encPlate(m, OW, H, off(F.left, w, 0), w, (u, v, t) => [t, u, v]);
  encPlate(m, OW, H, off(F.right, w, 0), w, (u, v, t) => [OL - w + t, u, v]);
  // أعمدة المسامير في الأركان (بفتحة للمسمار)
  const P = ENC.post;
  for (const [cx, cy] of [[w, w], [OL - w - P, w], [w, OW - w - P], [OL - w - P, OW - w - P]]) {
    encPlate(m, P, P, [{ t: 'c', x: P / 2, y: P / 2, d: ENC.screwHole }], H - ENC.floor - 0.01, (u, v, t) => [cx + u, cy + v, ENC.floor + t]);
  }
  // رجول البوردة (4 أعمدة صغيرة فيها فتحة)
  const bd = d.board, bx = w + bd.x + 1, byy = w + bd.y + 1, bw = bd.w - 2, bh = bd.h - 2, so = 5.5;
  const pts = d.boardKey === 'd1mini' || d.boardKey === 'nano' ? [[bx + 2, byy + 2], [bx + bw - so - 2, byy + bh - so - 2]] : [[bx + 1, byy + 1], [bx + bw - so - 1, byy + 1], [bx + 1, byy + bh - so - 1], [bx + bw - so - 1, byy + bh - so - 1]];
  for (const [x, y] of pts) encPlate(m, so, so, [{ t: 'c', x: so / 2, y: so / 2, d: 2.2 }], ENC.standoff, (u, v, t) => [x + u, y + v, ENC.floor + t]);
  return { m, OL, OW, OH: H };
}

function encLid(d, F) {
  const m = encMesh(), w = ENC.wall, OL = d.L + 2 * w, OW = d.W + 2 * w, T = ENC.lid, P = ENC.post;
  const screw = [[w + P / 2, w + P / 2], [OL - w - P / 2, w + P / 2], [w + P / 2, OW - w - P / 2], [OL - w - P / 2, OW - w - P / 2]].map(([x, y]) => ({ t: 'c', x, y, d: ENC.lidHole }));
  const holes = F.lid.map(o => Object.assign({}, o, { x: o.x + w, y: o.y + w })).concat(screw);
  const pockets = F.lidPocket.map(o => Object.assign({}, o, { x: o.x + w, y: o.y + w }));
  // الغطا طبقتين: اللي فوق كاملة، واللي تحت فيها "جيب" فوق القارئ عشان الغطا يبقى أرفع (القارئ بيقرا من خلاله)
  const top = 1.2;
  encPlate(m, OL, OW, holes, top, (u, v, t) => [u, v, T - top + t]);
  encPlate(m, OL, OW, holes.concat(pockets), T - top, (u, v, t) => [u, v, t]);
  // الحافة اللي بتدخل جوه القاعدة (متقطعة عند الأعمدة)
  const g = ENC.gap, lp = ENC.lip, x0 = w + g, y0 = w + g, x1 = OL - w - g, y1 = OW - w - g, cut = P + 1.5;
  encBox(m, x0 + cut, y0, -ENC.lipH, x1 - cut, y0 + lp, 0);
  encBox(m, x0 + cut, y1 - lp, -ENC.lipH, x1 - cut, y1, 0);
  encBox(m, x0, y0 + cut, -ENC.lipH, x0 + lp, y1 - cut, 0);
  encBox(m, x1 - lp, y0 + cut, -ENC.lipH, x1, y1 - cut, 0);
  return { m, OL, OW, T };
}

// علبة صغيرة للقارئ لوحده (البوابة بكابل): 66×46 من جوه
function encReaderDesign() {
  return { L: 66, W: 46, H: 14, floor: [{ key: 'board', x: 3, y: 3, w: 60, h: 40, z: 4 }], lid: [{ x: 3, y: 3, w: 60, h: 40, E: { pocket: true, label: 'قارئ الكروت' } }],
    walls: { front: [], back: [] }, ext: [], sound: false, vent: false, mains: false, dcJack: false, cables: 1, counts: {}, board: { x: 3, y: 3, w: 60, h: 40 }, boardKey: 'reader', cam: false };
}
function encReaderFeatures(d) {
  const F = encFeatures(Object.assign({}, d, { cables: 0 }));
  F.left = []; F.right = [{ t: 'c', x: d.W / 2, y: ENC.floor + 7, d: 7, why: 'كابل الشبكة Cat5e' }];
  return F;
}

// ------------------------------------------------------------------ STL
function encStl(mesh, name, flip) {
  const tris = mesh.m.tris, n = tris.length, buf = new ArrayBuffer(84 + n * 50), dv = new DataView(buf);
  const hdr = ('SmartNode ' + name).slice(0, 79);
  for (let i = 0; i < hdr.length; i++) dv.setUint8(i, hdr.charCodeAt(i) & 0x7f);
  dv.setUint32(80, n, true);
  // الغطا بيتطبع مقلوب (الوش على السرير)، فبنقلبه حول محور X
  const tz = flip ? mesh.T : 0;
  let o = 84;
  for (const t of tris) {
    const p = t.map(v => flip ? [v[0], mesh.OW - v[1], tz - v[2]] : v);
    const ux = p[1][0] - p[0][0], uy = p[1][1] - p[0][1], uz = p[1][2] - p[0][2], vx = p[2][0] - p[0][0], vy = p[2][1] - p[0][1], vz = p[2][2] - p[0][2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const l = Math.hypot(nx, ny, nz) || 1;
    dv.setFloat32(o, nx / l, true); dv.setFloat32(o + 4, ny / l, true); dv.setFloat32(o + 8, nz / l, true); o += 12;
    for (const v of p) { dv.setFloat32(o, v[0], true); dv.setFloat32(o + 4, v[1], true); dv.setFloat32(o + 8, v[2], true); o += 12; }
    dv.setUint16(o, 0, true); o += 2;
  }
  return buf;
}

// نفس الملف بس نص (ASCII STL): بيتبعت للأبلكيشن كنص عادي فبيشتغل مع كل نسخه
function encStlText(mesh, name, flip) {
  const dv = new DataView(encStl(mesh, name, flip)), n = dv.getUint32(80, true), f = x => +x.toFixed(3);
  const out = ['solid ' + name.replace(/\s/g, '_')];
  for (let i = 0, o = 84; i < n; i++, o += 50) {
    out.push(`facet normal ${f(dv.getFloat32(o, true))} ${f(dv.getFloat32(o + 4, true))} ${f(dv.getFloat32(o + 8, true))}`, 'outer loop');
    for (let k = 0; k < 3; k++) { const q = o + 12 + k * 12; out.push(`vertex ${f(dv.getFloat32(q, true))} ${f(dv.getFloat32(q + 4, true))} ${f(dv.getFloat32(q + 8, true))}`); }
    out.push('endloop', 'endfacet');
  }
  out.push('endsolid ' + name.replace(/\s/g, '_'));
  return out.join('\n') + '\n';
}

// ------------------------------------------------------------------ كل حاجة لمشروع واحد
function encBuild(plan) {
  const d = encDesign(plan);
  if (d.none) return d;
  const F = encFeatures(d), base = encBase(d, F), lid = encLid(d, F);
  const out = { d, F, base, lid };
  if (d.reader) { const rd = encReaderDesign(), rf = encReaderFeatures(rd); out.reader = { d: rd, F: rf, base: encBase(rd, rf), lid: encLid(rd, rf) }; }
  return out;
}

// ------------------------------------------------------------------ معاينة 3D (Canvas، من غير مكتبات)
function encDraw(canvas, parts, view) {
  const ctx = canvas.getContext('2d'), Wc = canvas.width, Hc = canvas.height;
  ctx.clearRect(0, 0, Wc, Hc);
  const all = [];
  for (const p of parts) for (const t of p.mesh.m.tris) all.push({ t: t.map(v => [v[0] + p.dx, v[1] + p.dy, v[2] + p.dz]), col: p.col });
  if (!all.length) return;
  let mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
  for (const a of all) for (const v of a.t) for (let i = 0; i < 3; i++) { mn[i] = Math.min(mn[i], v[i]); mx[i] = Math.max(mx[i], v[i]); }
  const c = mn.map((v, i) => (v + mx[i]) / 2), size = Math.max(mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]);
  const ya = view.yaw, pa = view.pitch, cy = Math.cos(ya), sy = Math.sin(ya), cp = Math.cos(pa), sp = Math.sin(pa);
  const sc = Math.min(Wc, Hc) / size * 0.62 * (view.zoom || 1);
  const proj = v => {
    let x = v[0] - c[0], y = v[1] - c[1], z = v[2] - c[2];
    const x1 = x * cy - y * sy, y1 = x * sy + y * cy;
    const y2 = y1 * cp - z * sp, z2 = y1 * sp + z * cp;
    return [Wc / 2 + x1 * sc, Hc / 2 - z2 * sc, y2];
  };
  // نور جاي من فوق وشمال: كل وش في العلبة بلون مختلف شوية، فالفتحات والحواف تبان
  const light = [-0.45, -0.6, 0.66];
  const faces = [];
  for (const a of all) {
    const ux = a.t[1][0] - a.t[0][0], uy = a.t[1][1] - a.t[0][1], uz = a.t[1][2] - a.t[0][2], vx = a.t[2][0] - a.t[0][0], vy = a.t[2][1] - a.t[0][1], vz = a.t[2][2] - a.t[0][2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const l = Math.hypot(nx, ny, nz) || 1;
    nx /= l; ny /= l; nz /= l;
    // الوشوش اللي ضهرها للكاميرا مش بتترسم
    const n1y = nx * sy + ny * cy, ny2 = n1y * cp - nz * sp;
    if (ny2 > 0.02) continue;
    const p = a.t.map(proj);
    const sh = Math.max(0, nx * light[0] + ny * light[1] + nz * light[2]);
    faces.push({ p, d: (p[0][2] + p[1][2] + p[2][2]) / 3, sh, col: a.col });
  }
  faces.sort((a, b) => b.d - a.d);
  for (const f of faces) {
    const k = 0.32 + 0.68 * f.sh, [r, g, b] = f.col;
    ctx.fillStyle = `rgb(${r * k | 0},${g * k | 0},${b * k | 0})`;
    ctx.strokeStyle = ctx.fillStyle;
    ctx.beginPath(); ctx.moveTo(f.p[0][0], f.p[0][1]); ctx.lineTo(f.p[1][0], f.p[1][1]); ctx.lineTo(f.p[2][0], f.p[2][1]); ctx.closePath(); ctx.fill(); ctx.stroke();
  }
}
