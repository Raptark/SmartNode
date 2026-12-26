/* الجهاز مجسم: بيتفك ويتركب، والأوامر التلقائية بتاعة المشروع بتتجرب عليه قبل ما تشتري القطع */
const Sim3D = (() => {
let R3, cam, sc, W = 1, H = 1, host, raf = 0, last = 0, idle = 0, yaw = .55, pitch = .5, ex = 0, exT = 0, G = {}, sigs = [], labels, ground;
const val = {}, T = () => THREE;
const mt = (c, o = {}) => new THREE.MeshStandardMaterial({ color: c, roughness: .35, metalness: .08, ...o });
const box = (w, h, d) => new THREE.BoxGeometry(w, h, d).translate(0, h / 2, 0), cyl = (a, b, h, n = 24) => new THREE.CylinderGeometry(a, b, h, n).translate(0, h / 2, 0);
function add(g, geo, m, x = 0, y = 0, z = 0) { const o = new THREE.Mesh(geo, m); o.position.set(x, y, z); o.castShadow = o.receiveShadow = !m.transparent; g.add(o); return o; }
function chipText(t) { const c = document.createElement('canvas'); c.width = 256; c.height = 64; const g = c.getContext('2d'); g.fillStyle = '#c9d3dd'; g.fillRect(0, 0, 256, 64); g.fillStyle = '#1b2838'; g.font = '700 30px Arial'; g.textAlign = 'center'; g.fillText(t, 128, 43); const x = new THREE.CanvasTexture(c); x.encoding = THREE.sRGBEncoding; return x; }
const lamp = (c, on = 0) => mt('#0b1220', { emissive: c, emissiveIntensity: on });
/* شكل كل قطعة. بترجع دالة fire(v) لو القطعة بتعمل حاجة لما الأمر يوصلها */
const M = {
  relay(g, n) { const w = Math.min(4, n) * .42 + .1, rows = Math.ceil(n / 4); add(g, box(w, .06, .8 * rows), mt('#1f5fbf')); const L = []; for (let i = 0; i < n; i++) { const x = (i % 4 - (Math.min(4, n) - 1) / 2) * .42, z = ((i / 4 | 0) - (rows - 1) / 2) * .8; add(g, box(.32, .3, .4), mt('#2f7ff0', { roughness: .15 }), x, .06, z + .08); add(g, box(.34, .14, .16), mt('#19a35b'), x, .06, z - .27); const l = lamp('#ff3b3b'); add(g, new THREE.SphereGeometry(.03, 10, 8), l, x, .1, z + .34); L.push(l); } return (v, i = 0) => { (L[i] || L[0]).emissiveIntensity = v * 3; }; },
  buzzer(g) { add(g, box(.4, .05, .3), mt('#14365e')); add(g, cyl(.14, .14, .16), mt('#11161d')); const h = add(g, cyl(.05, .05, .02), mt('#333'), 0, .16); const ring = [0, 1, 2].map(i => { const r = add(g, new THREE.TorusGeometry(.2 + i * .13, .012, 6, 30), mt('#ffc857', { emissive: '#ffc857', transparent: true, opacity: 0 }), 0, .3 + i * .1); r.rotation.x = Math.PI / 2; return r; }); return v => ring.forEach((r, i) => { r.material.opacity = v * (.9 - i * .25); }); },
  mq(g) { add(g, box(.5, .05, .36), mt('#14365e')); add(g, cyl(.15, .15, .13), mt('#d6dde6', { metalness: .7 }), 0, .05); add(g, new THREE.SphereGeometry(.13, 20, 10, 0, 7, 0, 1.57), mt('#f59e0b', { metalness: .4 }), 0, .18); },
  pir(g) { add(g, box(.46, .05, .4), mt('#1c7a4a')); add(g, new THREE.SphereGeometry(.18, 20, 12, 0, 7, 0, 1.57), mt('#f5f8fb', { roughness: .15 }), 0, .05); },
  sonar(g) { add(g, box(.62, .05, .3), mt('#1f5fbf')); for (const x of [-.17, .17]) { add(g, cyl(.1, .1, .16), mt('#cfd8e2', { metalness: .7 }), x, .05); add(g, cyl(.075, .075, .01), mt('#222'), x, .21); } },
  rfid(g) { add(g, box(.8, .04, .52), mt('#1f5fbf')); for (let i = 0; i < 3; i++) add(g, box(.5 - i * .13, .01, .02), mt('#f2c14e'), .08, .045, -.16 + i * .05); const c = add(g, box(.5, .02, .32), mt('#ff7a59'), .1, .5, .1); c.rotation.z = .25; },
  button(g) { add(g, box(.3, .06, .3), mt('#11161d')); add(g, cyl(.11, .11, .12), mt('#ff5a5f', { roughness: .15 }), 0, .06); },
  dht(g) { add(g, box(.3, .1, .4), mt('#f7fafc')); for (let i = 0; i < 4; i++) add(g, box(.2, .01, .03), mt('#9fb0c2'), 0, .1, -.12 + i * .08); },
  servo(g) { add(g, box(.42, .34, .2), mt('#2f7ff0')); add(g, cyl(.05, .05, .08), mt('#fff'), .1, .34); const a = add(g, box(.42, .03, .08), mt('#fff'), .1, .42); return v => a.rotation.y = v * 1.57; },
  strip(g) { add(g, box(1.1, .02, .14), mt('#f5f5f5')); const L = []; for (let i = 0; i < 8; i++) { const l = lamp(['#ff5a5f', '#ffc857', '#16c062', '#38bdf8', '#a78bfa', '#ff7ac6'][i % 6]); add(g, box(.08, .02, .08), l, -.48 + i * .137, .02); L.push(l); } return v => L.forEach(l => l.emissiveIntensity = v * 2.4); },
  keypad(g) { add(g, box(.6, .03, .7), mt('#11161d')); for (let i = 0; i < 16; i++) add(g, box(.11, .02, .11), mt(i % 4 === 3 ? '#ff5a5f' : '#2f7ff0'), -.21 + (i % 4) * .14, .03, -.22 + (i / 4 | 0) * .15); },
  power(g) { add(g, box(.5, .28, .32), mt('#11161d')); add(g, box(.04, .1, .1), mt('#cfd8e2', { metalness: .8 }), .27, .1); },
  cap(g) { add(g, cyl(.09, .09, .26), mt('#24406b')); add(g, cyl(.088, .088, .01), mt('#cfd8e2', { metalness: .8 }), 0, .26); },
  probe(g) { add(g, box(.34, .04, .24), mt('#14365e')); add(g, box(.05, .03, .42), mt('#f2c14e', { metalness: .6 }), -.06, .01, .3); add(g, box(.05, .03, .42), mt('#f2c14e', { metalness: .6 }), .06, .01, .3); },
  mod(g) { add(g, box(.4, .05, .3), mt('#14365e')); add(g, box(.14, .06, .14), mt('#11161d'), 0, .05); },
};
const KIND = { relay1: ['relay', 1], relay2: ['relay', 2], relay4: ['relay', 4], relay8: ['relay', 8], relay16: ['relay', 16], ssr1: ['relay', 1], buzzer_mod: ['buzzer'], buzzer_npn: ['buzzer'], mq2: ['mq'], pir: ['pir'], hcsr04: ['sonar'], rc522: ['rfid'], button: ['button'], exit_btn: ['button'], wall_switch: ['button'], reset_btn: ['button'], dht22: ['dht'], bme280: ['dht'], ds18b20: ['probe'], servo: ['servo'], ws2812: ['strip'], keypad: ['keypad'], cap: ['cap'], hlk: ['power'], adapter: ['power'], water: ['probe'], soil: ['probe'], rain: ['probe'] };
const OUT = /relay|ssr|buzzer|servo|ws2812|ir_tx/;

function init(el) {
  host = el; if (!R3) { THREE.ColorManagement.legacyMode = false; R3 = new THREE.WebGLRenderer({ antialias: true, alpha: true }); R3.outputEncoding = THREE.sRGBEncoding; R3.toneMapping = THREE.ACESFilmicToneMapping; R3.shadowMap.enabled = true; R3.shadowMap.type = THREE.PCFSoftShadowMap; R3.domElement.style.cssText = 'width:100%;height:100%;display:block;touch-action:pan-y';
    const e = new THREE.Scene(), q = (c, k, x, y, z, s) => { const o = new THREE.Mesh(new THREE.BoxGeometry(s, s, s), new THREE.MeshBasicMaterial({ color: new THREE.Color(c).multiplyScalar(k) })); o.position.set(x, y, z); e.add(o); }; e.add(new THREE.Mesh(new THREE.SphereGeometry(20, 12, 8), new THREE.MeshBasicMaterial({ color: '#33486b', side: THREE.BackSide }))); q('#fff', 7, 6, 9, 4, 4); q('#9fd8ff', 4, -9, 5, 6, 4); G.env = new THREE.PMREMGenerator(R3).fromScene(e, .03).texture;
    let p = null; const d = R3.domElement; d.onpointerdown = v => { p = [v.clientX, v.clientY]; try { d.setPointerCapture(v.pointerId); } catch {} }; d.onpointermove = v => { if (!p) return; yaw -= (v.clientX - p[0]) * .009; pitch = Math.max(.08, Math.min(1.3, pitch + (v.clientY - p[1]) * .004)); p = [v.clientX, v.clientY]; wake(); }; d.onpointerup = d.onpointercancel = () => p = null; }
  host.append(R3.domElement); labels = document.createElement('div'); labels.style.cssText = 'position:absolute;inset:0;pointer-events:none;direction:ltr;overflow:hidden'; host.append(labels);
}
/* اللي داخل العلبة على الأرضية، والحساسات في الغطا، والباقي برا بأسلاك */
function build(plan) {
  if (sc) sc.traverse(o => { o.geometry?.dispose(); o.material?.dispose?.(); }); sc = new THREE.Scene(); sc.environment = G.env; cam = new THREE.PerspectiveCamera(30, 1, .1, 60); sigs = []; for (const k in val) delete val[k];
  sc.add(new THREE.HemisphereLight('#cfe3ff', '#16324f', .75)); const s = new THREE.DirectionalLight('#fff', 1.7); s.position.set(-4, 7, 5); s.castShadow = true; s.shadow.mapSize.set(1024, 1024); s.shadow.bias = -.001; sc.add(s);
  const E = typeof ENC_PARTS === 'undefined' ? {} : ENC_PARTS, P = plan.parts.filter(p => !p.onboard), inn = [], lid = [], ext = [];
  for (const p of P) { const at = p.pid === 'rc522' && plan.ans && plan.ans.reader_at === 'cable' ? 'ext' : (E[p.pid] || {}).at || 'floor'; (at === 'lid' ? lid : at === 'ext' ? ext : inn).push(p); }
  const bw = 1.5, cells = inn.length, colW = 1.05, cols = Math.max(1, Math.ceil(cells / 2)), w = bw + .5 + cols * colW + .3, d = 2, x0 = -w / 2; G.w = w; G.items = [];
  G.base = new THREE.Group(); G.lid = new THREE.Group(); G.board = new THREE.Group(); sc.add(G.base, G.lid, G.board);
  add(G.base, box(w, .1, d), mt('#16c062', { roughness: .25 })); const wm = mt('#16c062', { transparent: true, opacity: .3, roughness: .1 }); for (const [a, b, x, z] of [[w, .06, 0, d / 2], [w, .06, 0, -d / 2], [.06, d, w / 2, 0], [.06, d, -w / 2, 0]]) add(G.base, box(a, .68, b), wm, x, .1, z);
  for (const x of [-1, 1]) for (const z of [-1, 1]) add(G.base, cyl(.08, .08, .62), mt('#0f9a4d'), x * (w / 2 - .14), .1, z * (d / 2 - .14));
  add(G.lid, box(w, .09, d), mt('#e9f7ff', { transparent: true, opacity: .42, roughness: .06 }), 0, .8);
  const bx = x0 + .3 + bw / 2; add(G.board, box(bw, .06, .78), mt('#14365e')); add(G.board, box(.62, .1, .44), new THREE.MeshStandardMaterial({ map: chipText(plan.board.wifi === false ? 'ATmega' : /32/.test(plan.boardKey) ? 'ESP32' : plan.board.kincony ? 'KinCony' : 'ESP8266'), roughness: .3, metalness: .4 }), -.35, .06); add(G.board, box(.2, .1, .26), mt('#e2e8f0', { metalness: .8, roughness: .2 }), .7, .06);
  const pin = mt('#f2c14e', { metalness: .8 }); for (let i = 0; i < 13; i++) for (const z of [-.34, .34]) add(G.board, box(.03, .1, .03), pin, -.66 + i * .11, .06, z); const bl = lamp('#31ff9a', 1.6); add(G.board, new THREE.SphereGeometry(.03, 10, 8), bl, .2, .08, .2); G.boardAt = [bx, .24, 0]; G.board.position.set(...G.boardAt);
  const put = (p, i, zone, n) => { const [k, a] = KIND[p.pid] || ['mod'], g = new THREE.Group(), fire = M[k](g, a || 1); let at; if (zone === 'in') at = [x0 + bw + .55 + (i / 2 | 0) * colW + colW / 2 - .1, .12, (i % 2 ? .5 : -.5) * (n > 1 ? 1 : 0)]; else if (zone === 'lid') at = [(i - (n - 1) / 2) * .95 - .1, .9, .1]; else at = [w / 2 + .75 + (i / 2 | 0) * .95, 0, i % 2 ? .75 : -.55]; if (a > 4) g.scale.setScalar(.62); g.position.set(...at); sc.add(g); const it = { p, g, at, zone, fire }; G.items.push(it); return it; };
  inn.forEach((p, i) => put(p, i, 'in', inn.length)); lid.forEach((p, i) => put(p, i, 'lid', lid.length)); ext.forEach((p, i) => put(p, i, 'ext', ext.length));
  // لمبة بتبين إن الريلاي شغّل حاجة
  if (P.some(p => /relay|ssr/.test(p.pid))) { const g = new THREE.Group(), b = mt('#fff', { emissive: '#ffd27a', emissiveIntensity: 0, roughness: .1 }); add(g, cyl(.13, .1, .2), mt('#cbd5e1', { metalness: .8 })); add(g, new THREE.SphereGeometry(.26, 24, 16), b, 0, .42); const L = new THREE.PointLight('#ffd27a', 0, 5, 1.4); L.position.y = .5; g.add(L); const x = w / 2 + .75 + Math.ceil(ext.length / 2) * .95; g.position.set(x, 0, 0); sc.add(g); G.load = { g, at: [x, 0, 0], fire: v => { b.emissiveIntensity = v * 2; L.intensity = v * 2.2; } }; } else G.load = null;
  G.far = Math.max(w, (G.load ? G.load.at[0] : ext.length ? w / 2 + .4 + ext.length * .5 : w / 2) + w / 2); G.cx = (G.far - w) / 2;
  G.wires = G.items.map(it => { const m = new THREE.Mesh(new THREE.BufferGeometry(), mt(['#ff5a5f', '#ffc857', '#38bdf8', '#16c062', '#ff7ac6'][G.items.indexOf(it) % 5])); sc.add(m); it.wire = m; return m; }); if (G.load) { G.load.wire = new THREE.Mesh(new THREE.BufferGeometry(), mt('#e2e8f0')); sc.add(G.load.wire); }
  G.dot = new THREE.Mesh(new THREE.SphereGeometry(.075, 14, 10), new THREE.MeshBasicMaterial({ color: '#b8ffdc' })); G.dot.visible = false; G.dl = new THREE.PointLight('#5dffb0', 0, 1.6, 1.4); sc.add(G.dot, G.dl);
  labels.innerHTML = ''; const tag = (t, f) => { const e = document.createElement('span'); e.textContent = t; e.style.cssText = 'position:absolute;left:0;top:0;direction:rtl;white-space:nowrap;font:700 12px/1.6 Cairo,sans-serif;color:#eef5ff;padding:1px 9px;border-radius:99px;background:rgba(5,14,28,.72);border:1px solid rgba(255,255,255,.24);transition:opacity .25s'; e._f = f; labels.append(e); };
  tag(plan.board.name || 'البوردة', () => G.board.position); G.items.filter(i => i.p.pid !== 'cap').forEach(i => tag(i.p.label, () => i.g.position)); tag('الغطا', () => ({ x: w / 2 - .4, y: G.lid.position.y + .9, z: d / 2 })); 
  size(); pose(); wake();
}
const relayItem = () => G.items.find(i => /relay|ssr/.test(i.p.pid));
function curve(it) { const a = G.board.position, b = it.g.position, up = Math.max(a.y, b.y) + .28; return new THREE.CatmullRomCurve3([new THREE.Vector3(a.x + .3, a.y + .1, .34 * Math.sign(b.z || 1)), new THREE.Vector3((a.x + b.x) / 2, up, (b.z + .3 * Math.sign(b.z || 1)) / 1.6), new THREE.Vector3(b.x, b.y + .1, b.z)]); }
function pose() {
  const e = ex; G.lid.position.y = e * 1.7; G.base.position.y = -e * .45; G.board.position.set(G.boardAt[0] - e * .15, G.boardAt[1] + e * .45, 0);
  for (const it of G.items) { it.g.position.set(it.at[0] + (it.zone === 'in' ? e * .2 : it.zone === 'ext' ? e * .25 : 0), it.at[1] + (it.zone === 'in' ? e * .45 : it.zone === 'lid' ? e * 1.15 : 0), it.at[2]); }
  if (G.load) G.load.g.position.x = G.load.at[0] + e * .3;
  for (const it of G.items) { it.wire.geometry.dispose(); it.wire.visible = it.p.pid !== 'cap'; it.wire.geometry = new THREE.TubeGeometry(curve(it), 24, .016, 6); }
  const r = relayItem(); if (G.load) { G.load.wire.visible = !!r; if (r) { const a = r.g.position, b = G.load.g.position; G.load.curve = new THREE.CatmullRomCurve3([new THREE.Vector3(a.x + .1, a.y + .2, a.z - .2), new THREE.Vector3((a.x + b.x) / 2, Math.max(a.y, .3) + .25, a.z / 2), new THREE.Vector3(b.x, .12, 0)]); G.load.wire.geometry.dispose(); G.load.wire.geometry = new THREE.TubeGeometry(G.load.curve, 24, .02, 6); } }
}
function size() { if (!host) return; W = host.clientWidth || 1; H = host.clientHeight || 1; R3.setPixelRatio(Math.min(devicePixelRatio || 1, 2)); R3.setSize(W, H, false); cam.aspect = W / H; cam.updateProjectionMatrix(); }
/* بيمشي الإشارة: من الحساس للبوردة، ومن البوردة للي هيشتغل */
let run = null;
function play(fromKey, toKey, idx, v, done) { const a = G.items.find(i => i.p.key === fromKey), b = G.items.find(i => i.p.key === toKey); run = { a, b, idx: idx || 0, v, t: 0, done }; exT = Math.min(exT, .001); wake(); }
function fire(it, v, i) { it.fire?.(v, i); if (it === relayItem() && G.load) G.load.fire(v); wake(); }
function reset() { G.items.forEach(i => { for (let n = 0; n < 16; n++) i.fire?.(0, n); }); G.load?.fire(0); }
function wake() { idle = 0; if (!raf) { last = performance.now(); raf = requestAnimationFrame(loop); } }
function loop(n) {
  raf = 0; if (!host || !host.isConnected) return; const dt = Math.min(.05, (n - last) / 1000); last = n; let busy = false; if (Math.abs(ex - exT) > .002) { ex += (exT - ex) * (1 - Math.exp(-dt * 7)); pose(); busy = true; }
  if (run) { busy = true; run.t += dt * .95; const legs = [run.a && { c: () => curve(run.a), rev: 1 }, run.b && { c: () => curve(run.b) }, run.b && run.v && run.b === relayItem() && G.load && { c: () => G.load.curve }].filter(Boolean), i = run.t | 0; if (i >= legs.length) { G.dot.visible = false; G.dl.intensity = 0; if (run.b) fire(run.b, run.v, run.idx); const d = run.done; run = null; d && d(); } else { if (i > (run.last ?? -1)) { run.last = i; if (i === legs.length - 1 && legs.length > 1 && run.b && run.b === relayItem() && run.v) run.b.fire?.(1, run.idx); } const u = run.t - i; legs[i].c().getPoint(legs[i].rev ? 1 - u : u, G.dot.position); G.dl.position.copy(G.dot.position); G.dot.visible = true; G.dl.intensity = 2.2; } }
  draw(); idle = busy ? 0 : idle + dt; if (idle < .3) raf = requestAnimationFrame(loop);
}
function draw() { const d = (3.4 + G.far * 1.35) * Math.max(1, .95 / (W / H)) + ex * 2.2, tx = G.cx + ex * .1, ty = .4 + ex * .55; cam.position.set(tx + Math.sin(yaw) * Math.cos(pitch) * d, ty + Math.sin(pitch) * d, Math.cos(yaw) * Math.cos(pitch) * d); cam.lookAt(tx, ty, 0); R3.render(sc, cam); const q = new THREE.Vector3(); for (const e of labels.children) { const f = e._f(); q.set(f.x, f.y + .32, f.z).project(cam); e.style.transform = `translate(-50%,-50%) translate(${(q.x + 1) / 2 * W}px,${(1 - q.y) / 2 * H}px)`; e.style.opacity = ex > .4 ? 1 : 0; } }
return { show(el, plan) { init(el); build(plan); }, explode(v) { exT = v; wake(); }, set(v) { ex = exT = v; pose(); wake(); }, play, reset, size, get ex() { return exT; } };
})();
