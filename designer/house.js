/* البيت المجسم بتاع أبلكيشن بيتي: بيترسم من غرف وأجهزة اليوزر نفسه.
   البيت 3D: كل غرفة صندوق حيطانه اللي ناحية الكاميرا بتختفي لوحدها، فتشوف جواه من أي زاوية */
const House = (() => {
THREE.ColorManagement.legacyMode = false;   // الألوان تطلع زي ما هي مكتوبة
const T = THREE, V = {}, rooms = {}, picks = [], spin = [], calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
let R, cam, sc, house, canvas, labels, hemi, sun, last = 0, idle = 0, running = false, active = true, mode = 'house', alarm = null, onPick = () => {}, W = 1, H = 1, tick = 0;

// قيمة بتتحرك بنعومة لهدفها
function val(name, init, fn, rate = 6) { V[name] = { c: init, t: init, fn, rate }; fn(init); }
function set(name, t, now) { const v = V[name]; if (!v) return; v.t = t; if (now || calm) { v.c = t; v.fn(t); } wake(); }

function mat(room, color, o = {}) {
  const m = new T.MeshStandardMaterial({ color, roughness: .42, metalness: .05, ...o });
  m.userData.o = m.opacity; (rooms[room] ||= { mats: [] }).mats.push(m); return m;
}
function clear(m, v) { const t = v < .99 || m.userData.o < 1; if (t !== m.transparent) { m.transparent = t; m.needsUpdate = true; } }
function rbox(w, h, d, r = .04) {
  r = Math.min(r, w / 2.1, d / 2.1); const s = new T.Shape(), x = -w / 2, y = -d / 2;
  s.moveTo(x + r, y); s.lineTo(x + w - r, y); s.quadraticCurveTo(x + w, y, x + w, y + r); s.lineTo(x + w, y + d - r); s.quadraticCurveTo(x + w, y + d, x + w - r, y + d);
  s.lineTo(x + r, y + d); s.quadraticCurveTo(x, y + d, x, y + d - r); s.lineTo(x, y + r); s.quadraticCurveTo(x, y, x + r, y);
  const b = Math.min(.018, h / 4), g = new T.ExtrudeGeometry(s, { depth: h - 2 * b, bevelEnabled: true, bevelSize: b, bevelThickness: b, bevelSegments: 2, curveSegments: 5 });
  g.translate(0, 0, b); g.rotateX(-Math.PI / 2); return g;           // القاعدة على y=0
}
function add(p, geo, m, x = 0, y = 0, z = 0, ry = 0) { const o = new T.Mesh(geo, m); o.position.set(x, y, z); o.rotation.y = ry; o.castShadow = o.receiveShadow = !m.transparent; p.add(o); return o; }
const cyl = (a, b, h, n = 20) => new T.CylinderGeometry(a, b, h, n).translate(0, h / 2, 0), ball = (r, n = 18) => new T.SphereGeometry(r, n, n * .7 | 0);
let glowTex;
function glow(color, s, op = .8) {
  if (!glowTex) { const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), q = g.createRadialGradient(32, 32, 0, 32, 32, 32); q.addColorStop(0, '#fff'); q.addColorStop(.25, 'rgba(255,255,255,.45)'); q.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = q; g.fillRect(0, 0, 64, 64); glowTex = new T.CanvasTexture(c); }
  const m = new T.Sprite(new T.SpriteMaterial({ map: glowTex, color, blending: T.AdditiveBlending, transparent: true, depthWrite: false, opacity: op })); m.scale.setScalar(s); return m;
}


const BASE = { living: [2.7, 3.6], kitchen: [1.7, 1.8], garage: [1.7, 1.8], bed: [2.3, 2.9], kids: [2.1, 2.9], bath: [1.7, 1.8], office: [2.1, 2.9], hall: [1.7, 1.8], store: [1.7, 1.8], other: [2.1, 2.9] };
const WALL = { living: ['#d5e6ef', '#b98a5e'], kitchen: ['#f3e6cf', '#d8dee6'], garage: ['#c2ccd8', '#5b6675'], bed: ['#d8d4ee', '#a97b52'], kids: ['#cfeee4', '#c79b6c'], bath: ['#cfe9f2', '#e6edf2'], office: ['#e3ddd0', '#8f6a48'], hall: ['#eee3d3', '#b98a5e'], store: ['#d9d6cf', '#7b8794'], other: ['#dde4ea', '#a97b52'] };

function room(id, type, x0, x1, y, z0, z1, yaw) {
  const g = new T.Group(), w = x1 - x0, d = z1 - z0, h = 1.42; g.position.set((x0 + x1) / 2, y, (z0 + z1) / 2); house.add(g);
  const r = rooms[id] = { mats: [], g, w, d, h, yaw, type, lamps: [], c: new T.Vector3((x0 + x1) / 2, y + .62, (z0 + z1) / 2) }, [wc, fc] = WALL[type] || WALL.other;
  const wm = mat(id, wc, { side: T.BackSide, roughness: .75 }), none = new T.MeshBasicMaterial({ visible: false });
  const shell = new T.Mesh(new T.BoxGeometry(w - .05, h, d - .05).translate(0, h / 2, 0), [wm, wm, none, none, wm, wm]); shell.receiveShadow = true; g.add(shell);
  add(g, rbox(w, .07, d, .03), mat(id, fc, { roughness: .3 }), 0, -.03);
  r.edge = new T.LineSegments(new T.EdgesGeometry(new T.BoxGeometry(w, h, d).translate(0, h / 2, 0)), new T.LineBasicMaterial({ color: '#dff3ff', transparent: true, opacity: .3 })); g.add(r.edge);
  const p = new T.Mesh(new T.BoxGeometry(w, h, d).translate(0, h / 2, 0), new T.MeshBasicMaterial({ transparent: true, opacity: 0, depthWrite: false, colorWrite: false })); p.userData.room = id; g.add(p); picks.push(p);
  // نور واحد حقيقي لكل غرفة، لونه خليط من كل اللمبات الشغالة فيها (أخف على الموبايل)
  r.L = new T.PointLight('#ffd9a0', 0, Math.max(w, d) + 1, 1.4); r.L.position.set(0, .92, 0); g.add(r.L);
  r.mix = () => { let n = 0; const c = new T.Color(0, 0, 0), t = new T.Color(); for (const l of r.lamps) { if (l.v > .01) { n += l.v; c.add(t.set(l.c).multiplyScalar(l.v)); } } if (n) r.L.color.copy(c.multiplyScalar(1 / n)); r.L.intensity = Math.min(1.5, n) * 1.15 * Math.max(1.6, (w + d) / 2.4); };
  fader(id); const f = new T.Group(); const b = BASE[type] || BASE.other; f.scale.set(Math.min(1.35, Math.max(.7, w / b[0])), 1, Math.min(1.35, Math.max(.7, d / b[1]))); g.add(f); (FURN[type] || FURN.other)(f, (c, o) => mat(id, c, o), r);
  return r;
}
function fader(id) { val('fade_' + id, 1, v => { const r = rooms[id]; for (const m of r.mats) { clear(m, v); m.opacity = m.userData.o * v; m.depthWrite = m.opacity > .5; } if (r.edge) r.edge.material.opacity = .06 + .24 * v; if (r.g && r.dim !== (v < .5)) { r.dim = v < .5; r.g.traverse(o => { if (o.isSprite || o.geometry?.type === 'ConeGeometry') o.visible = !r.dim; }); } }); }

const plant = (g, m, x, z, s = 1) => { add(g, cyl(.11 * s, .08 * s, .2 * s), m('#e2724f'), x, .04, z); add(g, new T.IcosahedronGeometry(.21 * s, 1), m('#2fa866', { roughness: .8 }), x, .42 * s, z); };
const FURN = {
  living(g, m) {
    add(g, rbox(1.75, .02, 1.5, .1), m('#1c6f8c', { roughness: .95 }), -.05, .045, .25);
    add(g, rbox(.62, .3, 1.7, .1), m('#2f6fdb'), .85, .04, .25); add(g, rbox(.2, .66, 1.7, .08), m('#2a62c4'), 1.1, .04, .25);
    for (const z of [-.5, 1]) add(g, rbox(.62, .46, .18, .07), m('#2a62c4'), .85, .04, z);
    add(g, rbox(.12, .24, .36, .05), m('#ffc857'), .9, .34, -.18).rotation.z = .3; add(g, rbox(.12, .24, .36, .05), m('#ff7a59'), .9, .34, .62).rotation.z = .3;
    add(g, rbox(.5, .05, .8, .1), m('#f1e3cc'), .02, .28, .25); add(g, cyl(.05, .12, .26), m('#64748b'), .02, .04, .25); add(g, rbox(.3, .26, 1.5, .04), m('#8a5a35'), -1.13, .04, .25); plant(g, m, -1, 1.45, 1.15);
  },
  kitchen(g, m) {
    add(g, rbox(1.5, .46, .38, .03), m('#f4f7fa', { roughness: .15 }), 0, .04, -.66); add(g, rbox(1.56, .05, .42, .02), m('#2b3a4a', { roughness: .1 }), 0, .5, -.66);
    add(g, rbox(.38, 1.05, .38, .05), m('#dfe7ee', { roughness: .12, metalness: .5 }), -.6, .04, -.1); add(g, rbox(1, .28, .22, .03), m('#ff9d5c', { roughness: .2 }), .2, .98, -.74);
    add(g, cyl(.09, .08, .1), m('#ef4444', { roughness: .15 }), .3, .55, -.62); add(g, rbox(.5, .04, .5, .1), m('#ffe2b8'), .36, .42, .35); add(g, cyl(.04, .1, .4), m('#64748b'), .36, .04, .35);
  },
  garage(g, m, r) {
    const car = new T.Group(); g.add(car); const paint = m('#e23d3d', { roughness: .12, metalness: .35 }), glass = m('#0b1b2b', { roughness: .05, metalness: .5 });
    add(car, rbox(.66, .22, 1.28, .16), paint, 0, .1); add(car, rbox(.56, .2, .68, .14), glass, 0, .32, -.06); add(car, rbox(.5, .03, .54, .12), paint, 0, .52, -.06);
    for (const x of [-.31, .31]) for (const z of [-.4, .4]) { const w = add(car, new T.CylinderGeometry(.12, .12, .08, 20), m('#10151c', { roughness: .7 }), x, .12, z); w.rotation.z = Math.PI / 2; }
    const hl = m('#fff', { emissive: '#fff6d8', emissiveIntensity: .3 }); for (const x of [-.22, .22]) add(car, rbox(.12, .05, .03, .01), hl, x, .2, .64);
    r.slats = []; const sm = m('#8fa3b8', { metalness: .55, roughness: .25 }); for (let i = 0; i < 6; i++) r.slats.push(add(g, rbox(1.5, .19, .05, .01), sm, 0, .05 + i * .2, .87));
    r.gate = v => r.slats.forEach((s, i) => { const y = .05 + i * .2 + v * 1.22; s.position.y = Math.min(y, 1.24); s.position.z = .87 - Math.max(0, y - 1.24) * .9; }); r.gate(0);
  },
  bed(g, m) {
    add(g, rbox(1.25, .2, 1.5, .06), m('#8a5a35'), -.2, .04, -.6); add(g, rbox(1.18, .2, 1.4, .1), m('#fff'), -.2, .22, -.58); add(g, rbox(1.22, .08, .92, .1), m('#7c6ff0'), -.2, .38, -.32); add(g, rbox(1.3, .62, .1, .05), m('#6b4527'), -.2, .04, -1.34);
    for (const x of [-.5, .1]) add(g, rbox(.46, .12, .28, .1), m('#eef2ff'), x, .42, -1.08); add(g, rbox(.3, .32, .3, .04), m('#a9754a'), .72, .04, -1.16); add(g, rbox(1.2, .02, .8, .2), m('#efc3d2', { roughness: .95 }), .1, .045, .75);
  },
  kids(g, m) {
    add(g, rbox(.7, .24, 1.3, .08), m('#27b38a'), .6, .04, -.6); add(g, rbox(.64, .16, 1.22, .08), m('#fff'), .6, .26, -.6); add(g, rbox(.68, .07, .8, .08), m('#ffc857'), .6, .4, -.38);
    add(g, rbox(.95, .05, .44, .03), m('#f1e3cc'), -.45, .5, -1.15); for (const x of [-.85, -.05]) add(g, rbox(.05, .48, .36, .01), m('#94a3b8'), x, .04, -1.15);
    add(g, rbox(.32, .1, .32, .1), m('#ff6b6b'), -.45, .28, -.62); add(g, cyl(.03, .12, .26), m('#334155'), -.45, .04, -.62); add(g, ball(.13), m('#ff8a3d', { roughness: .3 }), -.2, .17, .75); add(g, rbox(1, .02, .9, .3), m('#ffb3c7', { roughness: .95 }), -.2, .045, .45);
  },
  bath(g, m) {
    add(g, rbox(.62, .36, 1.35, .2), m('#fff', { roughness: .08 }), -.48, .04, -.15); add(g, rbox(.48, .02, 1.18, .18), m('#8fd8ee', { roughness: .05 }), -.48, .385, -.15);
    add(g, rbox(.5, .5, .34, .05), m('#a9754a'), .45, .04, -.68); add(g, rbox(.52, .06, .36, .08), m('#fff', { roughness: .08 }), .45, .54, -.68); add(g, rbox(.42, .5, .03, .05), m('#cfeaf5', { roughness: .02, metalness: .7 }), .45, .74, -.84);
    add(g, cyl(.17, .13, .3), m('#fff', { roughness: .08 }), .45, .04, .25); add(g, rbox(.32, .3, .14, .04), m('#fff', { roughness: .08 }), .45, .3, .02);
  },
  office(g, m) {
    add(g, rbox(1.4, .06, .62, .04), m('#8a5a35'), 0, .5, -.9); for (const x of [-.62, .62]) add(g, rbox(.06, .48, .54, .01), m('#334155'), x, .04, -.9); add(g, rbox(.4, .1, .4, .12), m('#1f2f46'), 0, .3, -.25); add(g, rbox(.38, .46, .08, .06), m('#1f2f46'), 0, .4, -.05); add(g, cyl(.03, .16, .28), m('#64748b'), 0, .04, -.25);
    add(g, rbox(.28, 1.1, 1.1, .02), m('#a9754a'), -.88, .04, .6); for (let i = 0; i < 6; i++) add(g, rbox(.1, .2, .1, .01), m(['#ff7a59', '#16c062', '#38bdf8'][i % 3]), -.72, .3 + (i % 3) * .3, .35 + (i > 2 ? .4 : 0)); plant(g, m, .75, 1.1);
  },
  hall(g, m) { add(g, rbox(.9, .02, 1.3, .1), m('#b5483f', { roughness: .95 }), 0, .045, .1); add(g, rbox(.8, .42, .26, .04), m('#a9754a'), 0, .04, -.7); add(g, rbox(.46, .56, .03, .1), m('#cfeaf5', { roughness: .02, metalness: .7 }), 0, .68, -.84); plant(g, m, .6, .55); },
  store(g, m) { for (const y of [.3, .66, 1]) add(g, rbox(1.4, .04, .36, .01), m('#94a3b8', { metalness: .5 }), 0, y, -.68); for (let i = 0; i < 7; i++) add(g, rbox(.26, .22, .26, .02), m(['#c8935a', '#b07a45', '#38bdf8'][i % 3]), -.5 + (i % 4) * .33, i < 4 ? .34 : .7, -.68); add(g, rbox(.42, .36, .42, .02), m('#c8935a'), .4, .04, .3); },
  other(g, m) { add(g, cyl(.42, .42, .05, 28), m('#f1e3cc'), 0, .46, 0); add(g, cyl(.05, .2, .42), m('#64748b'), 0, .04, 0); for (const [x, z] of [[-.62, 0], [.62, 0]]) add(g, rbox(.32, .28, .32, .1), m('#ff7a59'), x, .04, z); plant(g, m, -.75, -1.05); },
};

/* كل جهاز بيبقى له شكل في غرفته. fx: lamp ac fan tv heater curtain gate pump pc other */
function place(it, id, n) {
  const r = rooms[id], out = !r.g, g = r.g || house, m = (c, o) => mat(id, c, o), k = 'd:' + it.k, w = r.w, d = r.d, i = n[it.fx] = (n[it.fx] || 0) + 1, L = -w / 2, B = -d / 2;
  const led = (x, y, z) => { const s = m('#0b1220', { emissive: '#ff5a5f', emissiveIntensity: 1 }); add(g, ball(.022, 8), s, x, y, z); return v => { s.emissive.set(v > .02 ? '#31ff9a' : '#7a2a30'); s.emissiveIntensity = v > .02 ? 2 : .7; }; };
  if (out) {
    if (it.fx === 'pump') { sprinkler(k); return; }
    if (it.fx === 'gate') { const x = 1.35, z = 3.05, s = add(house, rbox(1.35, .5, .06, .02), m('#8fa3b8', { metalness: .55, roughness: .25 }), x, -.06, z); val(k, 0, v => s.position.x = x + v * 1.25, 2); return; }
    if (it.fx === 'lamp') { const P = [[-1.5, 2.3], [-.3, 3], [-2.9, .6], [2.95, 1.2]], own = P.filter((_, j) => j % 2 === (i - 1) % 2), ps = m('#fff', { emissive: '#ffe3a3', emissiveIntensity: 0 }), gl = []; for (const [x, z] of own) { const y = id === 'roof' ? r.y : -.1, zz = id === 'roof' ? -1 : z; add(house, cyl(.022, .022, .34), m('#e2e8f0'), x * .7, y, zz); add(house, ball(.065), ps, x * .7, y + .37, zz); const s = glow('#ffd98a', .9, 0); s.position.set(x * .7, y + .37, zz); house.add(s); gl.push(s); }
      const l = { v: 0, c: it.c || '#ffdf9e' }; r.lamps.push(l); val(k, 0, v => { l.v = v; ps.emissiveIntensity = v * 2; gl.forEach(s => s.material.opacity = v * .7); r.mix(); }); colors[k] = c => { l.c = c; ps.emissive.set(c); gl.forEach(s => s.material.color.set(c)); r.mix(); wake(); }; return; }
    const y = id === 'roof' ? r.y : -.1, b = add(house, rbox(.26, .3, .2, .04), m('#eaf2f8', { roughness: .15 }), -1.9 + i * .4, y, id === 'roof' ? -.9 : 2.1); val(k, 0, led(b.position.x + .06, y + .2, b.position.z + .11)); return;
  }
  if (it.fx === 'lamp') {
    const l = { v: 0, c: it.c || (i === 2 ? '#22d3ee' : '#ffd9a0') }; r.lamps.push(l); let set3;
    if (i === 1) { const b = m('#fff7e6', { emissive: l.c, emissiveIntensity: 0 }); add(g, ball(.085), b, 0, 1.04, 0).castShadow = false; add(g, cyl(.008, .008, .36), m('#94a3b8'), 0, 1.05, 0); const s = glow(l.c, .9, 0); s.position.set(0, 1.04, 0); g.add(s); set3 = v => { b.emissiveIntensity = v * 1.8; s.material.opacity = v * .6; }; colors[k] = c => { l.c = c; b.emissive.set(c); s.material.color.set(c); r.mix(); wake(); }; }
    else if (i === 2) { const b = m('#1f2937', { emissive: l.c, emissiveIntensity: 0 }); add(g, rbox(.03, .035, d * .55, .01), b, L + .06, 1.18, 0).castShadow = false; set3 = v => b.emissiveIntensity = v * 2.6; colors[k] = c => { l.c = c; b.emissive.set(c); r.mix(); wake(); }; }
    else { const x = (i % 2 ? 1 : -1) * (w / 2 - .22), z = (i > 4 ? -1 : 1) * (d / 2 - .22), b = m('#fff1d6', { emissive: l.c, emissiveIntensity: 0 }); add(g, cyl(.015, .015, .7), m('#94a3b8'), x, .04, z); add(g, cyl(.05, .11, .16), b, x, .72, z); const s = glow(l.c, .7, 0); s.position.set(x, .8, z); g.add(s); set3 = v => { b.emissiveIntensity = v * 1.5; s.material.opacity = v * .5; }; colors[k] = c => { l.c = c; b.emissive.set(c); s.material.color.set(c); r.mix(); wake(); }; }
    val(k, 0, v => { l.v = v; set3(v); r.mix(); }, 7);
  } else if (it.fx === 'ac') { const x = i > 1 ? .5 : -.35; add(g, rbox(.76, .2, .17, .05), m('#f8fafc', { roughness: .15 }), x, 1.08, B + .13); const a = add(g, new T.ConeGeometry(.5, .75, 24, 1, true).translate(0, -.38, 0), new T.MeshBasicMaterial({ color: '#7dd3fc', transparent: true, opacity: 0, side: T.DoubleSide, depthWrite: false, blending: T.AdditiveBlending }), x, 1.1, B + .42); a.rotation.x = -.35; val(k, 0, v => a.material.opacity = v * .16); }
  else if (it.fx === 'fan') { const f = new T.Group(); f.position.set(0, 1.24, d * .25); g.add(f); const c = m('#fff'); for (let j = 0; j < 4; j++) { const b = add(f, rbox(.42, .015, .1, .03).translate(.26, 0, 0), c); b.rotation.y = j * Math.PI / 2; b.castShadow = false; } add(f, ball(.055), m('#94a3b8')); val(k, 0, () => {}, 2); spin.push({ o: f, k, s: 14 }); }
  else if (it.fx === 'tv' || it.fx === 'pc') { const t = m('#05080f', { emissive: it.fx === 'pc' ? '#8b7bff' : '#4db5ff', emissiveIntensity: 0, roughness: .1 }); r.type === 'kids' || r.type === 'office' ? add(g, rbox(.56, .34, .03, .01), t, r.type === 'kids' ? -.45 : 0, .6, B + .2) : add(g, rbox(.04, .62, 1.1, .02), t, L + .13, .42, .25 * d / 3.6); val(k, 0, v => t.emissiveIntensity = v * 1.2); }
  else if (it.fx === 'heater') { const h = m('#fff', { emissive: '#ff7a45', emissiveIntensity: 0, roughness: .2 }); add(g, cyl(.13, .13, .42), h, w / 2 - .2, .86, -.05 + i * .02); val(k, 0, v => h.emissiveIntensity = v * .9); }
  else if (it.fx === 'curtain') { add(g, rbox(.02, .8, 1.1, .01), m('#bfe6ff', { emissive: '#6cc7ff', emissiveIntensity: .15 }), L + .05, .4, .3); const c = m('#f5a3b7', { roughness: .9 }), a = add(g, rbox(.06, .98, .6, .02), c, L + .1, .3, .02), b = add(g, rbox(.06, .98, .6, .02), c, L + .1, .3, .6); val(k, 0, v => { a.scale.z = b.scale.z = 1 - v * .72; a.position.z = .02 - v * .24; b.position.z = .6 + v * .24; }, 3); }
  else if (it.fx === 'gate' && r.gate) val(k, 0, r.gate, 2.2);
  else if (it.fx === 'gate') { const p = new T.Group(); p.position.set(w / 2 - .06, .04, d / 2 - .15); g.add(p); add(p, rbox(.05, 1.05, .56, .01), m('#8a5a35'), 0, 0, -.28); add(p, ball(.03, 8), m('#ffc857', { metalness: .8 }), -.05, .5, -.48); val(k, 0, v => p.rotation.y = v * 1.3, 3); }
  else { const x = L + .3 + ((i - 1) % 4) * .34, y = .72 + (i > 4 ? .32 : 0); add(g, rbox(.24, .26, .07, .03), m('#f4f8fb', { roughness: .15 }), x, y, d / 2 - .09); val(k, 0, led(x + .06, y + .19, d / 2 - .13)); }
}
function sprinkler(k) { const n = 110, pos = new Float32Array(n * 3), pt = new T.Points(new T.BufferGeometry().setAttribute('position', new T.BufferAttribute(pos, 3)), new T.PointsMaterial({ color: '#a8e4ff', size: .05, transparent: true, opacity: 0, depthWrite: false })); pt.position.set(-2.8, -.05, 1.4); house.add(pt);
  val(k, 0, v => pt.material.opacity = v * .85); spin.push({ k, fn: t => { for (let i = 0; i < n; i++) { const p = (t * .8 + i / n) % 1, a = i * 2.4 + t; pos[i * 3] = Math.cos(a) * p * .75; pos[i * 3 + 1] = 1.5 * p * (1 - p); pos[i * 3 + 2] = Math.sin(a) * p * .75; } pt.geometry.attributes.position.needsUpdate = true; } }); }

/* الأدوار: الأرضي 3 غرف، وكل دور فوقه 2 أو 3، على حسب عدد الغرف */
function layout(list) {
  const inn = list.filter(r => r.type !== 'garden' && r.type !== 'roof').slice(0, 9), n = inn.length, F = [], per = n <= 3 ? [n] : n <= 5 ? [3, n - 3] : n === 6 ? [3, 3] : n === 7 ? [3, 2, 2] : n === 8 ? [3, 3, 2] : [3, 3, 3]; if (!n) return { P: [], top: 0 };
  const S3 = [['big', -2.2, .5, -1.8, 1.8, .42], ['back', .5, 2.2, -1.8, 0, .5], ['front', .5, 2.2, 0, 1.8, .5]], S2 = [['big', -2.2, .1, -1.8, 1.1, .42], ['big2', .1, 2.2, -1.8, 1.1, -.4]], S1 = [['big', -1.6, 1.6, -1.8, 1.4, .5]], S3u = [['big', -2.2, 0, -1.8, 1.1, .42], ['back', 0, 2.2, -1.8, -.35, .5], ['front', 0, 2.2, -.35, 1.1, -.4]];
  per.forEach((c, f) => (c === 1 ? S1 : c === 2 ? S2 : f ? S3u : S3).forEach(s => F.push({ f, s })));
  const pref = { living: ['big', 0], garage: ['front', 0], kitchen: ['back', 0], hall: ['front', 0], bath: ['back', 1], bed: ['big', 1], kids: ['big2', 1], office: ['big2', 1] }, P = [], free = F.slice();
  const order = inn.slice().sort((a, b) => (['garage', 'living', 'kitchen'].indexOf(b.type) - ['garage', 'living', 'kitchen'].indexOf(a.type)) * (1));
  const rank = { garage: 0, living: 1, kitchen: 2 }; order.sort((a, b) => (rank[a.type] ?? 9) - (rank[b.type] ?? 9));
  for (const r of order) { const p = pref[r.type]; let j = p ? free.findIndex(q => q.s[0] === p[0] && (p[1] ? q.f > 0 : q.f === 0)) : -1; if (j < 0 && p) j = free.findIndex(q => (p[1] ? q.f > 0 : q.f === 0)); if (j < 0) j = 0; P.push({ r, ...free.splice(j, 1)[0] }); }
  return { P, top: per.length * 1.5, floors: per.length, wide: per[0] === 1 ? 1.6 : 2.2 };
}

let plan = { rooms: [] }, topY = 3;
function load(cfg) {
  plan = cfg; const keep = {}; for (const k in V) { if (k.startsWith('d:')) keep[k] = V[k].t; if (/^(d:|fade_|alarm)/.test(k)) delete V[k]; } if (house) { sc.remove(house); house.traverse(o => { o.geometry?.dispose(); (Array.isArray(o.material) ? o.material : o.material ? [o.material] : []).forEach(m => m.dispose()); }); }
  for (const k in rooms) delete rooms[k]; for (const k in colors) delete colors[k]; picks.length = spin.length = gloss.length = 0; house = new T.Group(); sc.add(house); const { P, top, floors, wide: hw } = layout(cfg.rooms); topY = Math.max(1.5, top);
  // الأرض والجنينة
  const G = rooms.garden = { mats: [], lamps: [], c: new T.Vector3(-1.6, .1, 2.5), yaw: .5 }; G.L = new T.PointLight('#ffdf9e', 0, 5, 1.3); G.L.position.set(-.6, .8, 3); house.add(G.L); G.mix = () => { const n = Math.max(0, ...G.lamps.map(l => l.v)); G.L.intensity = n * 1.7; const a = G.lamps.find(l => l.v > .1); if (a) G.L.color.set(a.c); };
  const m = (c, o) => mat('garden', c, o); add(house, rbox(7, .22, 6.4, .9), m('#2f8f5b', { roughness: .85 }), 0, -.3, .2); add(house, rbox(7.25, .16, 6.65, 1), m('#0d2438', { roughness: .25, metalness: .4 }), 0, -.45, .2);
  add(house, rbox(1.5, .03, 1.75, .06), m('#7b8794', { roughness: .6 }), 1.35, -.09, 2.65); const st = m('#cbd5e1'); for (let i = 0; i < 4; i++) add(house, rbox(.5, .03, .28, .08), st, -.9 + (i % 2) * .06, -.085, 2.05 + i * .4);
  const leaf = m('#37b26c', { roughness: .8 }), leaf2 = m('#1f8a53', { roughness: .8 }), wood = m('#7c4a2a'); for (const [x, z, s] of [[-2.9, 2.3, 1], [-3, -1.6, 1.25], [2.95, -2.1, 1.1], [2.95, 2.7, .7], [-2.2, 2.95, .6]]) { add(house, cyl(.05 * s, .07 * s, .5 * s), wood, x, -.1, z); add(house, new T.IcosahedronGeometry(.36 * s, 1), leaf, x, .58 * s, z); add(house, new T.IcosahedronGeometry(.25 * s, 1), leaf2, x + .14 * s, .86 * s, z + .05); }
  for (const p of P) { const [, x0, x1, z0, z1, yaw] = p.s; room(p.r.id, p.r.type, x0, x1, p.f * 1.5, z0, z1, yaw); }
  if (floors > 1) { const c = add(house, rbox(4.4, .06, .7, .03), m('#aab6c4'), 0, 1.47, 1.45); add(house, new T.BoxGeometry(4.4, .32, .02), m('#bdf0ff', { transparent: true, opacity: .25, roughness: .05 }), 0, 1.7, 1.78); }
  const steel = m('#e2e8f0', { roughness: .2, metalness: .7 }); rooms.roof = { mats: G.mats, lamps: [], c: new T.Vector3(.3, top + .1, -1.2), yaw: .5, y: top - .02, alias: 1, mix: () => {} };
  if (P.length) { add(house, rbox(hw * 2, .05, .85, .03), m('#94a3b8'), 0, top - .05, -1.38); add(house, cyl(.24, .24, .5, 28), steel, -hw + .45, top, -1.4); add(house, ball(.24), steel, -hw + .45, top + .5, -1.4).scale.y = .35; if (cfg.solar !== false) for (let i = 0; i < 3; i++) add(house, rbox(.78, .03, .62, .02), m('#17407c', { roughness: .12, metalness: .6 }), -.6 + i * (hw > 2 ? .86 : .8), top + .14, -1.4).rotation.x = .42; }
  fader('garden'); const al = new T.PointLight('#ff2d2d', 0, 5, 1); house.add(al); val('alarm', 0, () => {}); spin.push({ k: 'alarm', fn: t => { al.intensity = V.alarm.c * (6 + 5 * Math.sin(t * 6)); } }); rooms._al = al;
  for (const r of cfg.rooms) { const id = r.type === 'garden' || r.type === 'roof' ? r.type : r.id; if (r.type === 'garden' || r.type === 'roof') alias[r.id] = r.type; if (!rooms[id]) continue; const n = {}; for (const it of r.items || []) place(it, id, n); }
  for (const k in keep) set(k, keep[k], true);
  for (const k in rooms) if (!rooms[k].alias) rooms[k].mats?.forEach(q => gloss.push(q)); sc.traverse(o => { if (o.isPointLight) o.castShadow = false; });
  labels.innerHTML = ''; for (const r of cfg.rooms) { const id = alias[r.id] || r.id; if (!rooms[id]) continue; const e = document.createElement('span'); e.dataset.r = r.id; e.textContent = r.name; labels.append(e); }
  hour(hr); if (current && !rooms[alias[current] || current]) current = null; focus(current); wake();
}
const alias = {}, colors = {}, gloss = [];
/* ---------- الكاميرا ---------- */
const orbit = { yaw: .62, pitch: .5 };
function initCam() { for (const [k, v] of [['yaw', 2.6], ['pitch', .85], ['dist', 26], ['tx', 0], ['ty', 1.2], ['tz', .2]]) val(k, v, () => {}, 4.2); }
function view(o, now) { for (const k in o) set(k, o[k], now); }
function wide() { return (W / H < 1.25 ? 16.6 / Math.max(.72, Math.min(1, W / H)) : 15.6) * (1 + Math.max(0, topY - 3) * .16); }
function focus(rid) {
  const id = rid && (alias[rid] || rid); current = rid && rooms[id] ? rid : null;
  for (const r in rooms) { if (r[0] === '_' || rooms[r].alias) continue; set('fade_' + r, !current || r === id || (id === 'roof' && r === 'garden') ? 1 : r === 'garden' ? rooms[id].type === 'garage' ? 1 : .16 : .035); rooms[r].edge?.material.color.set(r === id ? '#16c062' : '#dff3ff'); }
  if (!current) view({ yaw: orbit.yaw, pitch: orbit.pitch, dist: wide(), tx: 0, ty: topY * .42 - .55, tz: .1 });
  else { const r = rooms[id], g = r.type === 'garage'; view(r.g ? { yaw: r.yaw, pitch: .46, dist: g ? 11 : 7.4 + Math.max(r.w, r.d) * .5, tx: r.c.x, ty: r.c.y - .1, tz: r.c.z + (g ? .7 : 0) } : { yaw: orbit.yaw, pitch: .62, dist: wide() * .82, tx: r.c.x * .4, ty: r.c.y, tz: r.c.z * .5 }); }
}
let current = null, hr = 12;

/* الساعة: لون الشمس والقمر */
function hour(h) {
  hr = h;
  const d = Math.max(0, Math.sin((h - 6) / 12 * Math.PI)), e = Math.max(0, 1 - Math.abs(h - 17.6) / 1.8) + Math.max(0, 1 - Math.abs(h - 6.2) / 1.4);
  hemi.intensity = .13 + d * .92; hemi.color.set('#7ea6e8').lerp(new T.Color('#ffffff'), d); hemi.groundColor.set('#0a1a33').lerp(new T.Color('#8fb3a0'), d);
  sun.intensity = .3 + d * 2.3; sun.color.set('#86a9ff').lerp(new T.Color('#fff3dc'), Math.min(1, d * 2)); if (e > 0) sun.color.lerp(new T.Color('#ff9552'), Math.min(1, e) * .7);
  const a = d > 0 ? (h - 6) / 12 * Math.PI : 1; sun.position.set(Math.cos(a) * 7, 5 + d * 5, 6); R.toneMappingExposure = 1.02 + d * .08; for (const m of gloss) m.envMapIntensity = .13 + d * .37; wake();
}

function init(cv, lab, pick) {
  canvas = cv; labels = lab; onPick = pick;
  R = new T.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'high-performance' }); R.outputEncoding = T.sRGBEncoding; R.toneMapping = T.ACESFilmicToneMapping; R.shadowMap.enabled = true; R.shadowMap.type = T.PCFSoftShadowMap;
  sc = new T.Scene(); cam = new T.PerspectiveCamera(30, 1, .5, 80);
  // انعكاسات خفيفة عشان اللمعة
  const es = new T.Scene(), eb = (c, k, x, y, z, s) => { const q = new T.Mesh(new T.BoxGeometry(s, s, s), new T.MeshBasicMaterial({ color: new T.Color(c).multiplyScalar(k) })); q.position.set(x, y, z); es.add(q); };
  es.add(new T.Mesh(new T.SphereGeometry(20, 16, 12), new T.MeshBasicMaterial({ color: '#33486b', side: T.BackSide }))); eb('#fff', 7, 6, 9, 4, 4); eb('#9fd8ff', 4, -9, 5, 6, 4); eb('#7dffc4', 2, 2, 4, -10, 4);
  const pm = new T.PMREMGenerator(R); sc.environment = pm.fromScene(es, .03).texture;
  hemi = new T.HemisphereLight('#7ea6e8', '#0a1a33', .4); sc.add(hemi); sun = new T.DirectionalLight('#fff', 1); sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024); Object.assign(sun.shadow.camera, { left: -5, right: 5, top: 5, bottom: -5, far: 30 }); sun.shadow.bias = -.0008; sun.shadow.normalBias = .03; sc.add(sun);
  initCam();
  new ResizeObserver(size).observe(canvas.parentElement); size(); document.addEventListener('visibilitychange', wake);
}
function size() { const p = canvas.parentElement; W = p.clientWidth || 1; H = p.clientHeight || 1; R.setPixelRatio(Math.min(devicePixelRatio || 1, 2)); R.setSize(W, H, false); cam.aspect = W / H; cam.updateProjectionMatrix(); if (V.dist && !current && started) set('dist', wide()); wake(); }
let started = false;
function wake() { idle = 0; if (!running && active) { running = true; last = performance.now(); requestAnimationFrame(loop); } }
function loop(now) {
  if (!active || document.hidden) { running = false; return; }
  const dt = Math.min(.05, (now - last) / 1000); last = now; let busy = false; tick += dt;
  for (const k in V) { const v = V[k], d = v.t - v.c; if (Math.abs(d) > .0006) { v.c += d * (1 - Math.exp(-dt * v.rate)); if (Math.abs(v.t - v.c) <= .0006) v.c = v.t; v.fn(v.c); busy = true; } }
  if (!calm) for (const s of spin) if (V[s.k]?.c > .02) { if (s.o) s.o.rotation.y += dt * s.s * V[s.k].c; else s.fn(tick); busy = true; }
  if (calm && V.alarm?.c) rooms._al.intensity = 3 * V.alarm.c;
  perf(dt);
  render(); idle = busy ? 0 : idle + dt; if (idle < .4) requestAnimationFrame(loop); else running = false;
}
const tmp = {};
function render() {
  const y = V.yaw.c, p = V.pitch.c, d = V.dist.c, t = tmp.t ||= new T.Vector3(); t.set(V.tx.c, V.ty.c, V.tz.c);
  cam.position.set(t.x + Math.sin(y) * Math.cos(p) * d, t.y + Math.sin(p) * d, t.z + Math.cos(y) * Math.cos(p) * d); cam.lookAt(t); R.render(sc, cam);
  const q = tmp.q ||= new T.Vector3();
  for (const el of labels.children) { const r = rooms[alias[el.dataset.r] || el.dataset.r]; if (!r) continue; q.copy(r.c); q.y += r.g ? .3 : 0; q.project(cam); el.style.transform = `translate(-50%,-50%) translate(${((q.x + 1) / 2 * W).toFixed(1)}px,${((1 - q.y) / 2 * H).toFixed(1)}px)`; el.style.opacity = started && !current && !alarm ? 1 : 0; }
}
// الموبايل البطيء: ننزّل الدقة والضل لوحدنا
let slow = 0, frames = 0, low = 0;
function perf(dt) { if (frames++ < 20 || low > 1) return; slow = dt > .045 ? slow + 1 : Math.max(0, slow - .5); if (slow > 25) { low++; slow = 0; R.setPixelRatio(low === 1 ? 1.2 : .9); if (low > 1) R.shadowMap.enabled = false, sc.traverse(o => { if (o.material) [].concat(o.material).forEach(m => m.needsUpdate = true); }); R.setSize(W, H, false); } }

function drag(dx, dy) { const v = V.yaw; v.t -= dx * .0085; v.c -= dx * .0085; if (!current) orbit.yaw = v.t; const p = V.pitch; p.t = p.c = Math.max(.12, Math.min(1.15, p.c + dy * .005)); wake(); }
function tap(x, y) { const r = new T.Raycaster(); r.setFromCamera({ x: x / W * 2 - 1, y: 1 - y / H * 2 }, cam); const h = r.intersectObjects(picks); if (h.length) { // أقرب غرفة، والجراج مش بيغطي على المطبخ لو الدوسة عليه من فوق
    onPick(h[0].object.userData.room); } }
function intro(done) { started = false; if (calm) { started = true; focus(null); view({}, true); done(); return; } const y = V.yaw.c; view({ yaw: orbit.yaw, pitch: orbit.pitch, dist: wide(), ty: 1.25, tz: .1 }); for (const k of ['yaw', 'pitch', 'dist']) V[k].rate = 1.7; setTimeout(() => { started = true; for (const k of ['yaw', 'pitch', 'dist']) V[k].rate = 4.2; focus(null); done(); }, 2300); }
function setAlarm(id) { alarm = id; const r = id && rooms[alias[id] || id]; if (r) rooms._al.position.set(r.c.x, r.c.y + .4, r.c.z); set('alarm', r ? 1 : 0); wake(); }
return { init, load, set: (k, v, now) => set('d:' + k, v, now), color: (k, c) => colors['d:' + k]?.(c), focus, hour, drag, tap, intro, alarm: setAlarm, on: a => { active = a; if (a) { size(); wake(); } }, wake, orbit, rooms, shot: () => { render(); return canvas.toDataURL('image/png'); } };
})();
