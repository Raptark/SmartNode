'use strict';
// ===================================================================== البوردات
// كل بوردة: ترتيب الرجول الحقيقي على الجنبين (L = شمال ، R = يمين) من فوق لتحت،
// وأي رجل هتتستخدم في إيه بالترتيب المفضّل (الأأمن الأول).
// null في الترتيب = مسافة فاضية.

const BOARDS = {
  nodemcu: {
    name: 'NodeMCU', family: 'esp8266',
    short: 'NodeMCU',
    chip: 'esp8266', wifi: true, logic: 3.3,
    desc: 'الأشهر والأرخص. فيها واي فاي، وبتتحكم فيها من الموبايل من أي مكان. فيها مدخل أنالوج واحد بس.',
    shop: 'NodeMCU ESP8266 V3 (CH340)',
    w: 190, color: '#1e1e1e',
    L: ['A0', 'RSV', 'RSV', 'SD3', 'SD2', 'SD1', 'CMD', 'SD0', 'CLK', 'GND', '3V3', 'EN', 'RST', 'GND', 'VIN'],
    R: ['D0', 'D1', 'D2', 'D3', 'D4', '3V3', 'GND', 'D5', 'D6', 'D7', 'D8', 'RX', 'TX', 'GND', '3V3'],
    gpio: { D0: 16, D1: 5, D2: 4, D3: 0, D4: 2, D5: 14, D6: 12, D7: 13, D8: 15, RX: 3, TX: 1, A0: 17 },
    use: {
      out: ['D1', 'D2', 'D6', 'D7', 'D5', 'D0'],
      in: ['D5', 'D6', 'D7', 'D2', 'D1', 'D4', 'RX'],
      analog: ['A0'],
      i2c: { SDA: 'D2', SCL: 'D1' }, spi: { SCK: 'D5', MISO: 'D6', MOSI: 'D7', SS: 'D8' }, rfidRst: ['D0', 'D4'],
      reset: 'D3', v5: 'VIN', v3: '3V3', gnd: 'GND'
    },
    notes: {
      D3: 'D3 هي نفسها زرار FLASH اللي على البوردة. متضغطش الزرار وإنت بتشغّل البوردة.',
      D4: 'D4 لازم متكونش متوصلة بالأرضي وقت تشغيل البوردة. الزرار تمام طالما مش مضغوط ساعة التشغيل.',
      D8: 'D8 لازم تفضل LOW وقت التشغيل. قارئ RC522 مش بيأثر عليها.',
      RX: 'RX بتتشغل كمدخل عادي، بس مينفعش تبعت من Serial Monitor على البوردة.',
      A0: 'A0 بتقبل من 0 لـ 3.3 فولت بس.'
    },
    buttons: [{ label: 'RST', y: 'bottom', x: -40 }, { label: 'FLASH', y: 'bottom', x: 40 }]
  },

  d1mini: {
    name: 'Wemos D1 mini', family: 'esp8266',
    short: 'D1 mini',
    chip: 'esp8266', wifi: true, logic: 3.3,
    desc: 'نفس NodeMCU بس صغيرة جداً، تنفع للبوكسات الصغيرة. فيها واي فاي ومدخل أنالوج واحد.',
    shop: 'Wemos D1 mini ESP8266',
    w: 150, color: '#1a5fb4',
    L: ['RST', 'A0', 'D0', 'D5', 'D6', 'D7', 'D8', '3V3'],
    R: ['TX', 'RX', 'D1', 'D2', 'D3', 'D4', 'GND', '5V'],
    gpio: { D0: 16, D1: 5, D2: 4, D3: 0, D4: 2, D5: 14, D6: 12, D7: 13, D8: 15, RX: 3, TX: 1, A0: 17 },
    use: {
      out: ['D1', 'D2', 'D6', 'D7', 'D5', 'D0'],
      in: ['D5', 'D6', 'D7', 'D2', 'D1', 'D4', 'RX'],
      analog: ['A0'],
      i2c: { SDA: 'D2', SCL: 'D1' }, spi: { SCK: 'D5', MISO: 'D6', MOSI: 'D7', SS: 'D8' }, rfidRst: ['D0', 'D4'],
      reset: 'D3', v5: '5V', v3: '3V3', gnd: 'GND'
    },
    notes: {
      D3: 'D3 بتأثر على إقلاع البوردة. الزرار تمام طالما مش مضغوط ساعة التشغيل.',
      D4: 'D4 لازم متكونش متوصلة بالأرضي وقت تشغيل البوردة.',
      A0: 'A0 بتقبل من 0 لـ 3.3 فولت بس.'
    },
    buttons: [{ label: 'RESET', y: 'bottom', x: 0 }]
  },

  d1r2: {
    name: 'أردوينو 8266 (Arduino ESP8266 WiFi)', family: 'esp8266', aka: 'اسمها التاني في المحلات: WeMos D1 R2 أو Arduino UNO WiFi ESP8266',
    short: 'Arduino 8266',
    chip: 'esp8266', wifi: true, logic: 3.3,
    desc: 'شكلها زي Arduino Uno بالظبط، بس جواها ESP8266 وفيها واي فاي. معروفة في المحلات باسم "أردوينو 8266" أو WeMos D1 R2. والشيلدات بتاعة Uno بتركب عليها.',
    shop: 'WeMos D1 R2 WiFi ESP8266 (Uno size)',
    w: 230, color: '#1a5fb4',
    L: ['RST', '3.3V', '5V', 'GND', 'GND', 'VIN', null, 'A0'],
    R: ['GND', 'D10', 'D9', 'D8', null, 'D7', 'D6', 'D5', 'D4', 'D3', 'D2', 'D1', 'D0'],
    gpio: { D0: 3, D1: 1, D2: 16, D3: 5, D4: 4, D5: 14, D6: 12, D7: 13, D8: 0, D9: 2, D10: 15, A0: 17 },
    use: {
      out: ['D3', 'D4', 'D6', 'D7', 'D5', 'D2'],
      in: ['D5', 'D6', 'D7', 'D4', 'D3', 'D9', 'D0'],
      analog: ['A0'],
      i2c: { SDA: 'D4', SCL: 'D3' }, spi: { SCK: 'D5', MISO: 'D6', MOSI: 'D7', SS: 'D10' }, rfidRst: ['D2', 'D9'],
      reset: 'D8', v5: '5V', v3: '3.3V', gnd: 'GND'
    },
    notes: {
      D8: 'D8 هي GPIO0. لو الزرار مضغوط وقت التشغيل، البوردة هتدخل وضع الحرق.',
      D9: 'D9 لازم متكونش متوصلة بالأرضي وقت تشغيل البوردة.',
      D10: 'D10 لازم تفضل LOW وقت التشغيل. قارئ RC522 مش بيأثر عليها.',
      D0: 'D0 هي RX، بتشتغل كمدخل عادي بس مينفعش تبعت من Serial Monitor.',
      D3: 'على البوردة نفسها، D15 هي نفس D3، و D14 نفس D4، و D13 نفس D5، و D12 نفس D6، و D11 نفس D7. استخدم أي واحدة فيهم.',
      A0: 'A0 بتقبل من 0 لـ 3.3 فولت بس.'
    },
    buttons: [{ label: 'RESET', y: 'bottom', x: -60 }]
  },

  esp32: {
    name: 'ESP32 DevKit (30 رجل)', family: 'esp32',
    short: 'ESP32',
    chip: 'esp32', wifi: true, logic: 3.3,
    desc: 'أقوى وأسرع، وفيها رجول كتير ومداخل أنالوج كتير وبلوتوث. الأنسب لو المشروع فيه حساسات كتير.',
    shop: 'ESP32 DevKit V1 30 pin',
    w: 200, color: '#202020',
    L: ['EN', 'VP', 'VN', 'D34', 'D35', 'D32', 'D33', 'D25', 'D26', 'D27', 'D14', 'D12', 'D13', 'GND', 'VIN'],
    R: ['D23', 'D22', 'TX0', 'RX0', 'D21', 'D19', 'D18', 'D5', 'TX2', 'RX2', 'D4', 'D2', 'D15', 'GND', '3V3'],
    gpio: { VP: 36, VN: 39, D34: 34, D35: 35, D32: 32, D33: 33, D25: 25, D26: 26, D27: 27, D14: 14, D12: 12, D13: 13, D23: 23, D22: 22, TX0: 1, RX0: 3, D21: 21, D19: 19, D18: 18, D5: 5, TX2: 17, RX2: 16, D4: 4, D2: 2, D15: 15 },
    use: {
      out: ['D26', 'D27', 'D25', 'D33', 'D32', 'D14', 'D13', 'D4', 'RX2', 'TX2'],
      in: ['D33', 'D32', 'D27', 'D14', 'D13', 'D4', 'RX2', 'TX2', 'D25', 'D26'],
      analog: ['D34', 'D35', 'D32', 'D33', 'VP', 'VN'],
      i2c: { SDA: 'D21', SCL: 'D22' }, spi: { SCK: 'D18', MISO: 'D19', MOSI: 'D23', SS: 'D5' }, rfidRst: ['D22'],
      reset: null, v5: 'VIN', v3: '3V3', gnd: 'GND'
    },
    notes: {
      D34: 'D34 و D35 مدخل بس، ومينفعش تطلّع منهم إشارة. وده مناسب للحساسات الأنالوج.',
      D35: 'D34 و D35 مدخل بس، ومينفعش تطلّع منهم إشارة.'
    },
    buttons: [{ label: 'EN', y: 'bottom', x: -45 }, { label: 'BOOT', y: 'bottom', x: 45 }]
  },

  uno: {
    name: 'Arduino Uno', family: 'avr',
    short: 'Uno',
    chip: 'avr', wifi: false, logic: 5,
    desc: 'مفيهاش واي فاي، فالمشروع هيشتغل لوحده من غير موبايل، زي الكارت يفتح الباب أو الحساس يشغّل الإنذار. سهلة جداً في التوصيل.',
    shop: 'Arduino Uno R3 + كابل USB',
    w: 230, color: '#00878f',
    L: ['IOREF', 'RESET', '3.3V', '5V', 'GND', 'GND', 'VIN', null, 'A0', 'A1', 'A2', 'A3', 'A4', 'A5'],
    R: ['AREF', 'GND', '13', '12', '11', '10', '9', '8', null, '7', '6', '5', '4', '3', '2', '1', '0'],
    gpio: { 13: 13, 12: 12, 11: 11, 10: 10, 9: 9, 8: 8, 7: 7, 6: 6, 5: 5, 4: 4, 3: 3, 2: 2, A0: 'A0', A1: 'A1', A2: 'A2', A3: 'A3', A4: 'A4', A5: 'A5' },
    use: {
      out: ['7', '6', '5', '4', '8', '3'],
      in: ['2', '3', '4', '5', '6', '7', '8', 'A3', 'A4', 'A5'],
      analog: ['A0', 'A1', 'A2'],
      i2c: { SDA: 'A4', SCL: 'A5' }, spi: { SCK: '13', MISO: '12', MOSI: '11', SS: '10' }, rfidRst: ['9'],
      reset: null, v5: '5V', v3: '3.3V', gnd: 'GND'
    },
    notes: {},
    buttons: [{ label: 'RESET', y: 'top', x: -40 }]
  },

  nano: {
    name: 'Arduino Nano', family: 'avr',
    short: 'Nano',
    chip: 'avr', wifi: false, logic: 5,
    desc: 'نفس Uno بالظبط بس صغيرة، وتتركب على بوردة مثقبة أو جوه بوكس صغير. مفيهاش واي فاي.',
    shop: 'Arduino Nano V3 (CH340) + كابل',
    w: 150, color: '#1a5fb4',
    L: ['D13', '3V3', 'REF', 'A0', 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', '5V', 'RST', 'GND', 'VIN'],
    R: ['D12', 'D11', 'D10', 'D9', 'D8', 'D7', 'D6', 'D5', 'D4', 'D3', 'D2', 'GND', 'RST', 'RX0', 'TX1'],
    gpio: { D13: 13, D12: 12, D11: 11, D10: 10, D9: 9, D8: 8, D7: 7, D6: 6, D5: 5, D4: 4, D3: 3, D2: 2, A0: 'A0', A1: 'A1', A2: 'A2', A3: 'A3', A4: 'A4', A5: 'A5', A6: 'A6', A7: 'A7' },
    use: {
      out: ['D7', 'D6', 'D5', 'D4', 'D8', 'D3'],
      in: ['D2', 'D3', 'D4', 'D5', 'D6', 'D7', 'D8', 'A3', 'A4', 'A5'],
      analog: ['A0', 'A1', 'A2', 'A6', 'A7'],
      i2c: { SDA: 'A4', SCL: 'A5' }, spi: { SCK: 'D13', MISO: 'D12', MOSI: 'D11', SS: 'D10' }, rfidRst: ['D9'],
      reset: null, v5: '5V', v3: '3V3', gnd: 'GND'
    },
    notes: { A6: 'A6 و A7 أنالوج بس، ومينفعش يتستخدموا كمدخل أو مخرج رقمي.', A7: 'A6 و A7 أنالوج بس.' },
    buttons: [{ label: 'RESET', y: 'mid', x: 0 }]
  }
};

const PITCH = 26;

// رسمة البوردة من فوق. بترجع {svg, w, h, pins:{label:[{x,y,side}]}}
function boardGeometry(b) {
  const n = Math.max(b.L.length, b.R.length);
  const top = 70, h = top + n * PITCH + 70, w = b.w;
  const pins = {};
  const add = (label, x, y, side) => { if (!label) return; (pins[label] = pins[label] || []).push({ x, y, side }); };
  b.L.forEach((p, i) => add(p, 0, top + i * PITCH + PITCH / 2, 'L'));
  b.R.forEach((p, i) => add(p, w, top + i * PITCH + PITCH / 2, 'R'));
  return { w, h, top, pins };
}

function boardArt(key, geo) {
  const b = BOARDS[key], { w, h, top } = geo;
  let s = `<rect x="0" y="0" width="${w}" height="${h}" rx="12" fill="${b.color}" stroke="#000" stroke-opacity=".4"/>`;
  // ثقوب التثبيت
  for (const [cx, cy] of [[12, 12], [w - 12, 12], [12, h - 12], [w - 12, h - 12]]) s += `<circle cx="${cx}" cy="${cy}" r="5" fill="#0006" stroke="#c9a227" stroke-width="1.5"/>`;
  if (b.chip === 'esp8266' || b.chip === 'esp32') {
    // موديول الواي فاي (الغطا الفضي + الأنتينا)
    const mw = w * 0.62, mx = (w - mw) / 2;
    s += `<rect x="${mx}" y="10" width="${mw}" height="${top + 70}" rx="3" fill="#1a1a1a" stroke="#000"/>`;
    s += `<path d="M${mx + 8} 18h${mw - 16}v10h-${mw - 30}v8h${mw - 30}v8h-${mw - 30}" fill="none" stroke="#c9a227" stroke-width="2.5"/>`;
    s += `<rect x="${mx + 6}" y="52" width="${mw - 12}" height="${top + 20}" rx="2" fill="url(#metal)" stroke="#777"/>`;
    s += `<text x="${w / 2}" y="${52 + (top + 20) / 2 + 4}" text-anchor="middle" class="chiptxt">${b.chip === 'esp32' ? 'ESP-WROOM-32' : 'ESP-12E'}</text>`;
  } else {
    // متحكم ATmega
    const cw = b.chip === 'avr' && key === 'uno' ? 46 : 40, chh = key === 'uno' ? 150 : 46;
    const cx = w / 2 - cw / 2, cy = key === 'uno' ? h - chh - 120 : h / 2 - 10;
    s += `<rect x="${cx}" y="${cy}" width="${cw}" height="${chh}" rx="3" fill="#1b1b1b" stroke="#000"/>`;
    s += `<text x="${w / 2}" y="${cy + chh / 2}" text-anchor="middle" class="chiptxt" fill="#bbb" transform="rotate(-90 ${w / 2} ${cy + chh / 2})">ATMEGA328P</text>`;
    if (key === 'uno') {
      s += `<rect x="${w / 2 - 42}" y="-14" width="84" height="64" rx="4" fill="url(#metal)" stroke="#666"/><text x="${w / 2}" y="24" text-anchor="middle" class="chiptxt">USB-B</text>`;
      s += `<rect x="${w - 76}" y="${h - 50}" width="56" height="62" rx="5" fill="#111"/><text x="${w - 48}" y="${h - 14}" text-anchor="middle" class="bpin" fill="#999">DC</text>`;
    }
  }
  if (key === 'd1r2') s += `<rect x="${w - 76}" y="${h - 50}" width="56" height="62" rx="5" fill="#111"/><text x="${w - 48}" y="${h - 14}" text-anchor="middle" class="bpin" fill="#999">DC</text>`;
  // USB
  if (key !== 'uno') {
    const uy = key === 'nano' ? -8 : h - 22;
    s += `<rect x="${w / 2 - 22}" y="${uy}" width="44" height="30" rx="4" fill="url(#metal)" stroke="#666"/><text x="${w / 2}" y="${uy + 19}" text-anchor="middle" class="chiptxt" style="font-size:9px">USB</text>`;
  }
  // الزراير اللي على البوردة
  for (const bt of b.buttons) {
    const by = bt.y === 'bottom' ? h - 58 : bt.y === 'top' ? 70 : h / 2 + 50, bx = w / 2 + bt.x;
    s += `<rect x="${bx - 11}" y="${by - 11}" width="22" height="22" rx="3" fill="#ddd" stroke="#555"/><circle cx="${bx}" cy="${by}" r="6" fill="#333"/><text x="${bx}" y="${by + 24}" text-anchor="middle" class="bpin" fill="#ddd">${bt.label}</text>`;
  }
  // اسم البوردة بالطول
  const ny = key === 'uno' ? h * 0.36 : h * 0.66;
  s += `<text x="${w / 2}" y="${ny}" text-anchor="middle" class="bname" transform="rotate(-90 ${w / 2} ${ny})">${b.short}</text>`;
  // الرجول
  const pin = (label, x, y, side) => {
    if (!label) return '';
    const tx = side === 'L' ? x + 16 : x - 16;
    return `<g class="bp" data-pin="${label}"><rect x="${x - 6}" y="${y - 6}" width="12" height="12" rx="2" fill="#111"/><circle cx="${x}" cy="${y}" r="3.6" fill="#d9b44a"/>` +
      `<text x="${tx}" y="${y + 4}" text-anchor="${side === 'L' ? 'start' : 'end'}" class="bpin">${label}</text></g>`;
  };
  b.L.forEach((p, i) => s += pin(p, 0, top + i * PITCH + PITCH / 2, 'L'));
  b.R.forEach((p, i) => s += pin(p, w, top + i * PITCH + PITCH / 2, 'R'));
  return s;
}

// صورة صغيرة للبوردة (للاختيار)
function boardThumb(key) {
  const geo = boardGeometry(BOARDS[key]);
  return `<svg viewBox="-20 -20 ${geo.w + 40} ${geo.h + 40}" class="thumb">${SVG_DEFS}${boardArt(key, geo)}</svg>`;
}

// مجموعات البوردات حسب نوع الشريحة
const FAMILIES = [
  { key: 'esp8266', name: 'ESP8266', tag: '📶 واي فاي', desc: 'الأرخص والأشهر، وفيها واي فاي فبتتحكم فيها من الموبايل من أي مكان. فيها مدخل أنالوج واحد بس.', boards: ['d1r2', 'nodemcu', 'd1mini'] },
  { key: 'esp32', name: 'ESP32', tag: '📶 واي فاي + بلوتوث', desc: 'أقوى وفيها رجول ومداخل أنالوج أكتر. الأنسب للمشاريع الكبيرة.', boards: ['esp32'] },
  { key: 'avr', name: 'Arduino (ATmega328P)', tag: '🔌 من غير واي فاي', desc: 'المشروع بيشتغل لوحده من غير موبايل. الكود بيترفع من Arduino IDE.', boards: ['uno', 'nano'] }
];
const familyOf = k => FAMILIES.find(f => f.boards.includes(k));
