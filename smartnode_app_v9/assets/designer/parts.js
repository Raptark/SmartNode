'use strict';
// ===================================================================== المكونات
// role بتاع كل رجل:
//  out / in / analog : إشارة على رجل من البوردة
//  spi_SCK / spi_MISO / spi_MOSI / spi_SS / rfid_rst : قارئ الكروت
//  reset : زرار ضبط المصنع
//  v5 : 5 فولت ، v3 : 3.3 فولت ، vio : 3.3 على ESP و 5 على أردوينو ، gnd : أرضي
//  vsrc : خرج مصدر الكهربا (بيدخل على VIN / 5V في البوردة)
// photo: اسم الصورة اللي تحطها في فولدر photos (jpg)

const SVG_DEFS = `<defs>
<linearGradient id="metal" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f4f4f4"/><stop offset=".5" stop-color="#b9bcbf"/><stop offset="1" stop-color="#e2e2e2"/></linearGradient>
<linearGradient id="relayblue" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3f8ef0"/><stop offset="1" stop-color="#1c5fc0"/></linearGradient>
<radialGradient id="dome" cx=".4" cy=".35" r=".7"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#d9d9d9"/></radialGradient>
<pattern id="mesh" width="6" height="6" patternUnits="userSpaceOnUse"><rect width="6" height="6" fill="#9aa0a6"/><circle cx="3" cy="3" r="1.6" fill="#5f6368"/></pattern>
<pattern id="grid" width="7" height="7" patternUnits="userSpaceOnUse"><rect width="7" height="7" fill="#f3f3f3"/><rect x="1.5" y="1.5" width="4" height="4" fill="#cfcfcf"/></pattern>
</defs>`;

const T = (x, y, t, cls = 'pt', anchor = 'middle', extra = '') => `<text x="${x}" y="${y}" text-anchor="${anchor}" class="${cls}" ${extra}>${t}</text>`;
const pcb = (w, h, c = '#1d5ea8') => `<rect x="0" y="0" width="${w}" height="${h}" rx="8" fill="${c}" stroke="#0005"/>` +
  [[8, 8], [w - 8, 8], [8, h - 8], [w - 8, h - 8]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3.5" fill="#0005" stroke="#c9a227"/>`).join('');
const relayCube = (x, y, w = 62, h = 44) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="3" fill="url(#relayblue)" stroke="#0d3a73"/>` +
  T(x + w / 2, y + h / 2 - 2, 'SRD-05VDC', 'pt', 'middle', 'style="font-size:8px"') + T(x + w / 2, y + h / 2 + 9, 'SONGLE', 'pt', 'middle', 'style="font-size:8px"');
const terminal = (x, y, n, labels) => {
  let s = `<rect x="${x}" y="${y}" width="${n * 16}" height="20" rx="2" fill="#1a8a3a" stroke="#0b4d1f"/>`;
  for (let i = 0; i < n; i++) s += `<circle cx="${x + 8 + i * 16}" cy="${y + 10}" r="5" fill="#cfd8dc" stroke="#555"/><path d="M${x + 4 + i * 16} ${y + 10}h8" stroke="#555" stroke-width="1.5"/>` + (labels ? T(x + 8 + i * 16, y + 32, labels[i], 'pt', 'middle', 'style="font-size:8px"') : '');
  return s;
};
const led = (x, y, c = '#ff4d4d') => `<circle cx="${x}" cy="${y}" r="4" fill="${c}" stroke="#600"/>`;
const pot = (x, y) => `<rect x="${x - 9}" y="${y - 9}" width="18" height="18" rx="2" fill="#2f6fd6" stroke="#123"/><circle cx="${x}" cy="${y}" r="5" fill="#eee"/><path d="M${x - 3} ${y}h6M${x} ${y - 3}v6" stroke="#555" stroke-width="1.4"/>`;
const chip8 = (x, y) => `<rect x="${x}" y="${y}" width="22" height="14" rx="1" fill="#111"/>` + [0, 1, 2, 3].map(i => `<rect x="${x + 2 + i * 5}" y="${y - 3}" width="2" height="3" fill="#bbb"/><rect x="${x + 2 + i * 5}" y="${y + 14}" width="2" height="3" fill="#bbb"/>`).join('');

function relayModule(n) {
  return (w, h) => {
    let s = pcb(w, h, '#1f5fae');
    const cw = Math.min(62, (w - 20) / n - 6);
    for (let i = 0; i < n; i++) {
      const x = 10 + i * (cw + 6);
      s += relayCube(x, 34, cw, 44);
      s += terminal(x + (cw - 48) / 2, 6, 3, null);
      s += led(x + cw / 2, 92);
    }
    s += T(w / 2, h - 30, `${n} Relay Module 5V`, 'pt');
    s += T(w / 2, h - 14, 'NO · COM · NC  ← للحمل', 'pt', 'middle', 'style="font-size:9px;opacity:.85"');
    return s;
  };
}

const PARTS = {
  // ------------------------------------------------------------ ريلايهات
  relay1: {
    name: 'موديول ريلاي قناة واحدة 5V', shop: '1 Channel Relay Module 5V', photo: 'relay1',
    desc: 'زي مفتاح كهربا البوردة بتفتحه وتقفله. ممكن يشغّل نور، أو يفتح قفل، أو يضغط زرار الانتركم. طرفين COM و NO بيتقفلوا على بعض لما الريلاي يشتغل.',
    w: 210, h: 150, art: relayModule(1),
    pins: [{ n: 'IN', role: 'out' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'الحمل (النور أو القفل أو زرار الانتركم) بيتوصل على طرفي COM و NO في الكتلة الخضرا.'
  },
  relay2: {
    name: 'موديول ريلاي قناتين 5V', shop: '2 Channel Relay Module 5V', photo: 'relay2',
    desc: 'ريلايين في موديول واحد، يعني تتحكم في حاجتين منفصلين.',
    w: 230, h: 165, art: relayModule(2),
    pins: [{ n: 'IN1', role: 'out' }, { n: 'IN2', role: 'out' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'كل ريلاي له COM و NO خاصين بيه، وكل واحد بيتوصل عليه حمل لوحده.'
  },
  relay4: {
    name: 'موديول ريلاي 4 قنوات 5V', shop: '4 Channel Relay Module 5V', photo: 'relay4',
    desc: '4 ريلايهات في موديول واحد، يعني تتحكم في 4 حاجات منفصلين. ده نفس الموديول اللي في كنترولر S.Garage.',
    w: 300, h: 210, art: relayModule(4),
    pins: [{ n: 'IN1', role: 'out' }, { n: 'IN2', role: 'out' }, { n: 'IN3', role: 'out' }, { n: 'IN4', role: 'out' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'لو الموديول عليه جمبر JD-VCC، سيبه زي ما هو متركب على VCC.'
  },
  relay8: {
    name: 'موديول ريلاي 8 قنوات 5V', shop: '8 Channel Relay Module 5V (optocoupler)', photo: 'relay8',
    desc: '8 ريلايهات على بوردة واحدة: لوحة كهربا شقة صغيرة أو أوضة كاملة. كل ريلاي لحد 10 أمبير.',
    w: 560, h: 210, art: relayModule(8),
    pins: [{ n: 'IN1', role: 'out' }, { n: 'IN2', role: 'out' }, { n: 'IN3', role: 'out' }, { n: 'IN4', role: 'out' }, { n: 'IN5', role: 'out' }, { n: 'IN6', role: 'out' }, { n: 'IN7', role: 'out' }, { n: 'IN8', role: 'out' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'الـ 8 ريلايهات شغالين مع بعض بيسحبوا حوالي 600 مللي أمبير. استخدم شاحن أو أدابتر 5V 2A، ولو عليه جمبر JD-VCC سيبه زي ما هو.'
  },
  relay16: {
    name: 'موديول ريلاي 16 قناة', shop: '16 Channel Relay Module 5V (or 12V)', photo: 'relay16',
    desc: '16 ريلاي: لوحة كهربا بيت كامل. في منه 5V و 12V، واتأكد إنك جايب 5V لو هتشغّله من نفس باور البوردة.',
    w: 980, h: 210, art: relayModule(16),
    pins: [{ n: 'IN1', role: 'out' }, { n: 'IN2', role: 'out' }, { n: 'IN3', role: 'out' }, { n: 'IN4', role: 'out' }, { n: 'IN5', role: 'out' }, { n: 'IN6', role: 'out' }, { n: 'IN7', role: 'out' }, { n: 'IN8', role: 'out' }, { n: 'IN9', role: 'out' }, { n: 'IN10', role: 'out' }, { n: 'IN11', role: 'out' }, { n: 'IN12', role: 'out' }, { n: 'IN13', role: 'out' }, { n: 'IN14', role: 'out' }, { n: 'IN15', role: 'out' }, { n: 'IN16', role: 'out' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'الـ 16 ريلاي بيسحبوا لحد 1.2 أمبير: استخدم أدابتر منفصل 5V 3A للموديول، والأرضي مشترك مع البوردة. البوردة غالبًا مش هيبقى فيها رجول كفاية لكل القنوات، والقنوات اللي مش متوصلة بتفضل احتياطي.'
  },
  ssr1: {
    name: 'ريلاي SSR قناة واحدة (Omron G3MB-202P)', shop: 'SSR Relay Module G3MB-202P 5V 1 Channel', photo: 'ssr1',
    desc: 'ريلاي صامت ملهوش صوت تكة، وعمره أطول. بس بيشتغل مع أحمال كهربا البيت (AC) بس، زي النور والمروحة، ومينفعش مع الانتركم أو الأقفال اللي شغالة DC.',
    w: 200, h: 140,
    art: (w, h) => pcb(w, h, '#1f5fae') + `<rect x="${w / 2 - 34}" y="26" width="68" height="52" rx="3" fill="#111"/>` + T(w / 2, 50, 'OMRON', 'pt') + T(w / 2, 64, 'G3MB-202P', 'pt', 'middle', 'style="font-size:8px"') + terminal(w / 2 - 16, 4, 2, null) + led(w / 2, 92) + T(w / 2, h - 16, 'SSR 5V', 'pt'),
    pins: [{ n: 'CH1', role: 'out' }, { n: 'DC+', role: 'v5' }, { n: 'DC-', role: 'gnd' }],
    note: 'طرفين الحمل في الكتلة الخضرا، وبيتوصلوا على التوالي مع النور. للتيار المتردد (AC) بس.'
  },

  // ------------------------------------------------------------ قارئ الكروت
  rc522: {
    name: 'قارئ كروت RFID RC522 + كارت وميدالية', shop: 'RFID RC522 Module 13.56MHz Kit', photo: 'rc522',
    desc: 'بيقرا الكروت والميداليات اللي بتلمسه، ولو الكارت مسموح البوردة تفتح. مهم: بيشتغل على 3.3 فولت بس.',
    w: 200, h: 250,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<rect x="18" y="20" width="${w - 36}" height="${h - 80}" rx="16" fill="none" stroke="#c9a227" stroke-width="3"/><rect x="30" y="32" width="${w - 60}" height="${h - 104}" rx="12" fill="none" stroke="#c9a227" stroke-width="3"/><rect x="42" y="44" width="${w - 84}" height="${h - 128}" rx="8" fill="none" stroke="#c9a227" stroke-width="3"/>` + chip8(w / 2 - 11, h - 52) + T(w / 2, h - 18, 'RFID-RC522', 'pt'),
    pins: [{ n: 'SDA', role: 'spi_SS' }, { n: 'SCK', role: 'spi_SCK' }, { n: 'MOSI', role: 'spi_MOSI' }, { n: 'MISO', role: 'spi_MISO' }, { n: 'RST', role: 'rfid_rst' }, { n: 'GND', role: 'gnd' }, { n: '3.3V', role: 'v3' }],
    note: 'طرف IRQ مش بيتوصل. ولو وصّلت 3.3V على 5V، القارئ ممكن يبوظ.',
    bom: [{ name: 'كروت أو ميداليات RFID 13.56MHz زيادة', shop: 'RFID 13.56MHz cards / keyfobs', qty: 'حسب عدد الناس' }]
  },

  // ------------------------------------------------------------ بازر
  buzzer_mod: {
    name: 'موديول بازر Active (3 رجول)', shop: 'Active Buzzer Module 3 pin (low level trigger)', photo: 'buzzer_mod',
    desc: 'بيصفّر، وجاهز على طول من غير لحام.',
    w: 170, h: 110,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<circle cx="${w / 2}" cy="${h / 2 - 6}" r="30" fill="#151515"/><circle cx="${w / 2}" cy="${h / 2 - 6}" r="5" fill="#444"/>` + T(w / 2 + 22, 22, '+', 'pt') + T(w / 2, h - 12, 'Buzzer', 'pt'),
    pins: [{ n: 'I/O', role: 'out' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'لو البازر فضل يصفّر على طول من أول ما تشغّل، يبقى الموديول بتاعك High trigger. فعّل "عكس الإشارة" للبازر من صفحة الجهاز (في ESP)، أو بدّل LOW و HIGH في سطر out_ في الكود (في أردوينو).'
  },
  buzzer_npn: {
    name: 'بازر 5V + ترانزستور BC547 + مقاومة 1kΩ', shop: 'Active Buzzer 5V + BC547 + 1K resistor', photo: 'buzzer_npn',
    desc: 'صوته أعلى من الموديول، بس محتاج لحام صغير. الترانزستور شغال كمفتاح، وبيخلّي البوردة تشغّل بازر 5 فولت من غير ما تتحمل تيار.',
    w: 200, h: 130,
    art: (w, h) => `<rect width="${w}" height="${h}" rx="8" fill="#c8a165" stroke="#7a5a2a"/>` + Array.from({ length: 40 }, (_, i) => `<circle cx="${12 + (i % 10) * 15}" cy="${14 + Math.floor(i / 10) * 30}" r="2" fill="#8a6a3a"/>`).join('') +
      `<circle cx="45" cy="55" r="28" fill="#151515"/><circle cx="45" cy="55" r="5" fill="#444"/>` +
      `<path d="M98 40a14 14 0 0 1 28 0v12h-28z" fill="#111"/>` + T(112, 70, 'BC547', 'pt', 'middle', 'style="font-size:9px"') +
      `<rect x="96" y="88" width="36" height="10" rx="5" fill="#e8d3a8" stroke="#7a5a2a"/><path d="M104 88v10M110 88v10M120 88v10" stroke="#8b4513" stroke-width="2"/>` + T(114, 115, '1kΩ', 'pt', 'middle', 'style="font-size:9px"'),
    pins: [{ n: 'SIG', role: 'out' }, { n: '5V', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'اللحام: البوردة ← مقاومة 1kΩ ← رجل B الوسطانية في BC547. رجل E (على الشمال والوش المسطح قدامك) على الأرضي. رجل C على سالب البازر (-). وموجب البازر (+) على 5V.',
    bom: [{ name: 'ترانزستور BC547 (أو 2N2222)', shop: 'BC547 NPN transistor', qty: 1 }, { name: 'مقاومة 1kΩ', shop: '1K ohm resistor 1/4W', qty: 1 }]
  },

  // ------------------------------------------------------------ زراير
  button: {
    name: 'زرار ضغط (Push button)', shop: 'Push Button 12mm momentary', photo: 'button',
    desc: 'زرار بترجع لوحدها بعد الضغط، زي زرار الجرس. ضغطة بتشغّل وضغطة بتطفي، وفي ضغطتين وضغطة طويلة كمان.',
    w: 140, h: 90,
    art: (w, h) => `<rect x="${w / 2 - 34}" y="${h / 2 - 26}" width="68" height="52" rx="6" fill="#222"/><circle cx="${w / 2}" cy="${h / 2}" r="18" fill="#e53935" stroke="#7f0000" stroke-width="2"/>`,
    pins: [{ n: 'S', role: 'in' }, { n: 'GND', role: 'gnd' }],
    note: 'ملوش اتجاه: رجل على البوردة ورجل على الأرضي.'
  },
  exit_btn: {
    name: 'زرار خروج للباب (Exit button)', shop: 'Door Exit Push Button NO', photo: 'exit_btn',
    desc: 'زرار بيتركب جوه جنب الباب، بتدوس عليه فالباب يفتح من غير كارت.',
    w: 140, h: 110,
    art: (w, h) => `<rect x="${w / 2 - 40}" y="8" width="80" height="${h - 16}" rx="6" fill="#d9d9d9" stroke="#888"/><circle cx="${w / 2}" cy="${h / 2}" r="22" fill="#f5f5f5" stroke="#999" stroke-width="2"/>` + T(w / 2, h / 2 + 4, 'EXIT', 'pt', 'middle', 'fill="#333"'),
    pins: [{ n: 'NO', role: 'in' }, { n: 'COM', role: 'gnd' }],
    note: 'استخدم طرفي NO و COM. طرف NC مش بيتوصل.'
  },
  wall_switch: {
    name: 'مفتاح حيطة عادي (On/Off)', shop: 'مفتاح إضاءة عادي', photo: 'wall_switch',
    desc: 'تفضل تستخدم مفتاح الحيطة القديم: أي تقليبة في أي اتجاه بتعكس حالة النور. وفي نفس الوقت تتحكم من الموبايل.',
    w: 120, h: 120,
    art: (w, h) => `<rect x="10" y="10" width="${w - 20}" height="${h - 20}" rx="10" fill="#f2f2f2" stroke="#aaa"/><rect x="${w / 2 - 14}" y="${h / 2 - 24}" width="28" height="48" rx="4" fill="#fff" stroke="#999"/><path d="M${w / 2 - 12} ${h / 2 - 2}h24" stroke="#ccc"/>`,
    pins: [{ n: 'L1', role: 'in' }, { n: 'L2', role: 'gnd' }],
    note: 'خطر: افصل سلك الـ 220 من المفتاح خالص. المفتاح هنا بيتوصل على البوردة بس.'
  },
  reset_btn: {
    name: 'زرار ريسيت صغير (Tactile 6mm)', shop: 'Tactile Push Button 6x6mm', photo: 'reset_btn',
    desc: 'تضغطه 5 ثواني والجهاز يمسح إعداداته ويرجع زي الجديد. مفيد لو غيّرت الراوتر أو نسيت الباسورد.',
    w: 120, h: 80,
    art: (w, h) => `<rect x="${w / 2 - 20}" y="${h / 2 - 20}" width="40" height="40" rx="3" fill="url(#metal)" stroke="#666"/><circle cx="${w / 2}" cy="${h / 2}" r="11" fill="#222"/>`,
    pins: [{ n: '1', role: 'reset' }, { n: '2', role: 'gnd' }],
    note: 'بيتركب جوه البوكس أو من خرم صغير، عشان محدش يدوس عليه بالغلط.'
  },

  // ------------------------------------------------------------ حساسات
  pir: {
    name: 'حساس حركة PIR (HC-SR501)', shop: 'PIR Motion Sensor HC-SR501', photo: 'pir',
    desc: 'بيحس بحركة أي إنسان لحد 7 متر تقريباً. فيه مسمارين صغيرين، واحد للحساسية وواحد لمدة التشغيل.',
    w: 170, h: 150,
    art: (w, h) => pcb(w, h, '#1b7a3a') + `<circle cx="${w / 2}" cy="${h / 2 - 8}" r="48" fill="url(#dome)" stroke="#bbb"/>` + Array.from({ length: 4 }, (_, i) => `<circle cx="${w / 2}" cy="${h / 2 - 8}" r="${12 + i * 10}" fill="none" stroke="#ccc"/>`).join('') + pot(28, h - 22) + pot(w - 28, h - 22),
    pins: [{ n: 'OUT', role: 'in' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'لف المسمار اللي جنب الجمبر على أقل حاجة (عكس عقارب الساعة). المدة الحقيقية بتتظبط من الأبلكيشن.'
  },
  mq2: {
    name: 'حساس غاز ودخان MQ-2 + مقاومتين (10k و 20k)', shop: 'MQ-2 Gas Sensor Module + 10K + 20K resistors', photo: 'mq2',
    desc: 'بيحس بغاز البوتاجاز والغاز الطبيعي والدخان. بيحتاج دقيقة أو اتنين يسخن الأول.',
    w: 180, h: 150,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<circle cx="${w / 2}" cy="${h / 2 - 10}" r="42" fill="#c0c4c8" stroke="#777" stroke-width="3"/><circle cx="${w / 2}" cy="${h / 2 - 10}" r="34" fill="url(#mesh)"/>` + led(20, h - 18, '#ff5252') + led(36, h - 18, '#4caf50') + pot(w - 26, h - 22),
    pins: [{ n: 'AO', role: 'analog' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    noteEsp: 'الحساس بيطلّع لحد 5 فولت، والبوردة تستحمل 3.3 بس. عشان كده هتعمل مقسّم جهد: AO ← مقاومة 10k ← البوردة، ومن نفس نقطة البوردة مقاومة 20k ← الأرضي.',
    note: 'DO مش بيتوصل. الحد بيتظبط من الأبلكيشن.',
    bomEsp: [{ name: 'مقاومة 10kΩ', shop: '10K ohm resistor', qty: 1 }, { name: 'مقاومة 20kΩ', shop: '20K ohm resistor', qty: 1 }]
  },
  dht22: {
    name: 'حساس حرارة ورطوبة DHT22 (موديول 3 رجول)', shop: 'DHT22 AM2302 Module', photo: 'dht22',
    desc: 'بيقيس درجة الحرارة والرطوبة بدقة. ينفع يشغّل مروحة أو تكييف لما الجو يسخن.',
    w: 140, h: 150,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<rect x="${w / 2 - 34}" y="14" width="68" height="88" rx="4" fill="url(#grid)" stroke="#bbb"/>` + T(w / 2, h - 16, 'DHT22', 'pt'),
    pins: [{ n: 'OUT', role: 'in' }, { n: '+', role: 'vio' }, { n: '-', role: 'gnd' }],
    note: 'لو اشتريت الحساس لوحده (4 رجول) من غير بوردة، حط مقاومة 10k بين OUT و +.'
  },
  water: {
    name: 'حساس مياه / مطر (لوحة + موديول)', shop: 'Rain / Water Sensor Module', photo: 'water',
    desc: 'لوحة بتتحط على الأرض جنب الغسالة أو السخان، ولو المياه لمستها البوردة تعرف.',
    w: 190, h: 140,
    art: (w, h) => `<rect x="6" y="6" width="${w * 0.55}" height="${h - 12}" rx="6" fill="#1d5ea8"/>` + Array.from({ length: 8 }, (_, i) => `<path d="M14 ${18 + i * 14}h${w * 0.55 - 20}" stroke="#d9b44a" stroke-width="3"/>`).join('') +
      `<rect x="${w * 0.62}" y="${h / 2 - 30}" width="${w * 0.36}" height="60" rx="4" fill="#1d5ea8"/>` + pot(w * 0.8, h / 2 - 8) + led(w * 0.7, h / 2 + 18) + `<path d="M${w * 0.57} ${h / 2}h${w * 0.05}" stroke="#ddd" stroke-width="3"/>`,
    pins: [{ n: 'DO', role: 'in' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'المسمار بيظبط الحساسية. الموديول بيطلّع LOW لما يكون في مياه، والكود متظبط على كده.'
  },
  ldr: {
    name: 'حساس ضوء LDR (موديول)', shop: 'LDR Light Sensor Module', photo: 'ldr',
    desc: 'بيعرف الدنيا ليل ولا نهار، فيشغّل النور الخارجي لوحده بالليل.',
    w: 150, h: 110,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<circle cx="34" cy="${h / 2}" r="16" fill="#f2c94c" stroke="#a0782a"/><path d="M24 ${h / 2 - 6}q5 6 10 0t10 0M24 ${h / 2 + 4}q5 6 10 0t10 0" stroke="#b33" fill="none"/>` + pot(w - 30, h / 2) + led(w / 2, h - 16),
    pins: [{ n: 'AO', role: 'analog' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'DO مش بيتوصل. الحد بين الليل والنهار بيتظبط من الأبلكيشن.'
  },
  soil: {
    name: 'حساس رطوبة التربة (Capacitive)', shop: 'Capacitive Soil Moisture Sensor v1.2', photo: 'soil',
    desc: 'بيتغرز في التربة ويقيس الرطوبة. النوع الـ Capacitive مش بيصدّي زي أبو شوكتين.',
    w: 90, h: 190,
    art: (w, h) => `<path d="M10 10h${w - 20}v${h - 60}l-${(w - 20) / 2} 40l-${(w - 20) / 2}-40z" fill="#1d1d1d" stroke="#000"/><rect x="18" y="18" width="${w - 36}" height="40" rx="3" fill="#2b2b2b"/><text x="${w / 2}" y="${h - 70}" text-anchor="middle" class="pt" style="font-size:9px">SOIL</text>`,
    pins: [{ n: 'AOUT', role: 'analog' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'اغرزه في التربة لحد الخط الأبيض بس، والجزء الإلكتروني يفضل فوق ومايتبلش.'
  },
  flame: {
    name: 'حساس لهب (Flame sensor KY-026)', shop: 'Flame Sensor Module IR KY-026', photo: 'flame',
    desc: 'بيحس بلهب النار بالأشعة تحت الحمراء من على بعد متر تقريبًا. مناسب جنب البوتاجاز والسخان.',
    w: 150, h: 100,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<rect x="${w - 40}" y="${h / 2 - 9}" width="30" height="18" rx="9" fill="#111"/><circle cx="${w - 14}" cy="${h / 2}" r="7" fill="#222" stroke="#555"/>` + pot(36, h / 2) + led(20, h - 16, '#ff5252') + led(36, h - 16, '#4caf50'),
    pins: [{ n: 'DO', role: 'in' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'لفّ المسمار الأزرق لحد ما لمبة DO تطفي في الوضع العادي وتولّع لما تقرّب ولاعة. AO مش بيتوصل.'
  },
  vibration: {
    name: 'حساس اهتزاز SW-420', shop: 'SW-420 Vibration Sensor Module', photo: 'vibration',
    desc: 'بيحس بالخبط والاهتزاز. ينفع على الخزنة أو الشباك أو الباب ضد الكسر، أو على الغسالة يعرف إنها خلصت.',
    w: 150, h: 90,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<rect x="${w - 54}" y="${h / 2 - 12}" width="40" height="24" rx="4" fill="#c0c4c8" stroke="#777"/>` + pot(34, h / 2) + led(20, h - 14, '#ff5252'),
    pins: [{ n: 'DO', role: 'in' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'الحساسية بتتظبط من المسمار الأزرق. ثبّته كويس بشريط لاصق دبل فيس على السطح.'
  },
  ds18b20: {
    name: 'حساس حرارة مية DS18B20 (مقاوم للمية) + مقاومة 4.7k', shop: 'DS18B20 Waterproof Temperature Probe + 4.7K resistor', photo: 'ds18b20',
    desc: 'مجس حرارة معدن مقفول بيتحط جوه المية أو السخان أو الحوض، وبيقيس من -55 لـ 125 درجة بدقة نص درجة.',
    w: 180, h: 70,
    art: (w, h) => `<rect x="10" y="${h / 2 - 7}" width="44" height="14" rx="7" fill="#c9ccd1" stroke="#888"/><path d="M54 ${h / 2}C90 ${h / 2 - 20} 120 ${h / 2 + 20} ${w - 20} ${h / 2}" stroke="#222" stroke-width="6" fill="none"/>`,
    pins: [{ n: 'DATA', role: 'in' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'السلك الأصفر DATA، والأحمر VCC، والأسود GND. حط مقاومة 4.7k بين DATA و VCC، من غيرها مش هيقرا.',
    bom: [{ name: 'مقاومة 4.7kΩ', shop: '4.7K ohm resistor', qty: 1 }]
  },
  rain: {
    name: 'حساس مطر (لوحة + موديول)', shop: 'Raindrop Sensor Module FC-37 / YL-83', photo: 'rain',
    desc: 'لوحة بتتحط بره في السما مايلة شوية. أول ما المية تنزل عليها البوردة بتعرف إنها بتمطر.',
    w: 170, h: 110,
    art: (w, h) => `<rect x="6" y="10" width="90" height="${h - 20}" rx="4" fill="#1d5ea8"/>` + [0, 1, 2, 3, 4, 5].map(i => `<path d="M16 ${22 + i * 13}h70" stroke="#d8c26a" stroke-width="4"/>`).join('') + `<rect x="${w - 64}" y="${h / 2 - 20}" width="58" height="40" rx="4" fill="#1d5ea8"/>` + pot(w - 35, h / 2),
    pins: [{ n: 'AO', role: 'analog' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'اللوحة بره والموديول الصغير جوه في علبة مقفولة بعيد عن المية.'
  },
  laser: {
    name: 'موديول ليزر KY-008', shop: 'KY-008 Laser Module 5V', photo: 'laser',
    desc: 'بيطلّع شعاع ليزر أحمر بيتوجّه على حساس الضوء. لما حد يقطع الشعاع، الإنذار يضرب.',
    w: 140, h: 80,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<rect x="${w - 46}" y="${h / 2 - 12}" width="40" height="24" rx="4" fill="#c9c9c9" stroke="#777"/><circle cx="${w - 6}" cy="${h / 2}" r="5" fill="#e53935"/>`,
    pins: [{ n: 'S', role: 'out' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'متبصش في الشعاع ومتوجهوش على عين حد.'
  },
  hcsr04: {
    name: 'حساس مسافة HC-SR04 + مقاومتين (1k و 2k)', shop: 'Ultrasonic HC-SR04 + 1K + 2K resistors', photo: 'hcsr04',
    desc: 'بيقيس المسافة بالموجات فوق الصوتية. بيتركب في غطا الخزان فوق، ويعرف مستوى المياه.',
    w: 200, h: 120,
    art: (w, h) => pcb(w, h, '#1d5ea8') + [w * 0.27, w * 0.73].map(x => `<circle cx="${x}" cy="${h / 2 - 6}" r="30" fill="url(#metal)" stroke="#777" stroke-width="2"/><circle cx="${x}" cy="${h / 2 - 6}" r="22" fill="url(#mesh)"/>`).join('') + `<rect x="${w / 2 - 10}" y="${h / 2 - 20}" width="20" height="10" rx="2" fill="#ccc"/>` + T(w / 2, h - 10, 'HC-SR04', 'pt'),
    pins: [{ n: 'TRIG', role: 'out' }, { n: 'ECHO', role: 'in' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    noteEsp: 'ECHO بيطلّع 5 فولت. عشان كده: ECHO ← مقاومة 1k ← البوردة، ومن نفس نقطة البوردة مقاومة 2k ← الأرضي.',
    note: 'خليه في نص غطا الخزان، ووشّه لتحت.',
    bomEsp: [{ name: 'مقاومة 1kΩ', shop: '1K ohm resistor', qty: 1 }, { name: 'مقاومة 2kΩ', shop: '2K ohm resistor', qty: 1 }]
  },
  reed: {
    name: 'حساس باب مغناطيسي (MC-38)', shop: 'Magnetic Door Sensor MC-38', photo: 'reed',
    desc: 'قطعتين: واحدة على الباب وواحدة على الحلق. بيعرف الباب مفتوح ولا مقفول.',
    w: 150, h: 100,
    art: (w, h) => `<rect x="10" y="${h / 2 - 16}" width="64" height="32" rx="5" fill="#f5f5f5" stroke="#aaa"/><rect x="${w - 62}" y="${h / 2 - 16}" width="44" height="32" rx="5" fill="#f5f5f5" stroke="#aaa"/>` + T(42, h / 2 + 4, 'MC-38', 'pt', 'middle', 'fill="#555"') + `<path d="M${w - 40} ${h / 2 - 8}v16" stroke="#c33" stroke-width="5"/>`,
    pins: [{ n: 'W1', role: 'in' }, { n: 'W2', role: 'gnd' }],
    note: 'السلكين ملهمش اتجاه. القطعة اللي فيها السلك على الحلق، والمغناطيس على الباب، والمسافة بينهم أقل من 1.5 سم.'
  },


  // ------------------------------------------------------------ v3: مكونات إضافية
  keypad: {
    name: 'كيباد 4×4 (Membrane Keypad)', shop: '4x4 Membrane Keypad', photo: 'keypad',
    desc: 'لوحة أزرار لكتابة كود سري. بتكتب الكود وبعدين # فالباب يفتح، و * بتمسح اللي كتبته.',
    w: 190, h: 240,
    art: (w, h) => `<rect x="6" y="6" width="${w - 12}" height="${h - 30}" rx="8" fill="#1b1b1b"/>` + '123A456B789C*0#D'.split('').map((k, i) => { const x = 16 + (i % 4) * ((w - 32) / 4), y = 16 + Math.floor(i / 4) * ((h - 50) / 4); return `<rect x="${x}" y="${y}" width="${(w - 32) / 4 - 6}" height="${(h - 50) / 4 - 6}" rx="5" fill="${/[A-D]/.test(k) ? '#c62828' : '#eceff1'}"/>` + T(x + ((w - 32) / 4 - 6) / 2, y + ((h - 50) / 4 - 6) / 2 + 5, k, 'pt', 'middle', `style="font-size:14px;fill:${/[A-D]/.test(k) ? '#fff' : '#222'}"`); }).join('') + `<rect x="${w / 2 - 34}" y="${h - 24}" width="68" height="20" fill="#d9b44a"/>`,
    pins: [{ n: 'R1', role: 'out' }, { n: 'R2', role: 'out' }, { n: 'R3', role: 'out' }, { n: 'R4', role: 'out' }, { n: 'C1', role: 'in' }, { n: 'C2', role: 'in' }, { n: 'C3', role: 'in' }, { n: 'C4', role: 'in' }],
    note: 'الشريط ليه 8 أطراف: أول 4 من الشمال صفوف (R1 لـ R4)، والـ 4 اللي بعدهم أعمدة (C1 لـ C4). الكود الافتراضي 1234، وغيّره من الإعدادات.'
  },
  servo: {
    name: 'موتور سيرفو SG90 (أو MG996R للتقيل)', shop: 'Servo Motor SG90 / MG996R', photo: 'servo',
    desc: 'موتور بيلف لزاوية محددة من 0 لـ 180 درجة. بيفتح شباك أو ترباس صغير أو بوابة لعبة.',
    w: 170, h: 110,
    art: (w, h) => `<rect x="20" y="30" width="${w - 40}" height="50" rx="4" fill="#1f5fae"/><rect x="8" y="46" width="${w - 16}" height="10" rx="3" fill="#1f5fae"/><circle cx="50" cy="55" r="14" fill="#fff"/><path d="M50 55h60" stroke="#fff" stroke-width="10" stroke-linecap="round"/>` + T(w / 2 + 20, 92, 'SG90', 'pt'),
    pins: [{ n: 'SIG', role: 'out' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'السلك البرتقالي إشارة، والأحمر 5V، والبني GND. السيرفو التقيل (MG996R) محتاج باور 5V لوحده، 2A على الأقل.'
  },
  ws2812: {
    name: 'شريط ليد RGB ذكي WS2812B (5V)', shop: 'WS2812B LED Strip 5V 60 LED/m', photo: 'ws2812',
    desc: 'كل ليدة بتنوّر بأي لون لوحدها، وفيه تأثيرات زي قوس قزح. ينفع للديكور والإضاءة المخفية.',
    w: 220, h: 90,
    art: (w, h) => `<rect x="4" y="${h / 2 - 16}" width="${w - 8}" height="32" rx="4" fill="#f5f5f5" stroke="#ccc"/>` + Array.from({ length: 6 }, (_, i) => { const c = ['#ff5252', '#ffab40', '#ffee58', '#69f0ae', '#40c4ff', '#b388ff'][i]; return `<rect x="${16 + i * ((w - 32) / 6)}" y="${h / 2 - 9}" width="18" height="18" rx="2" fill="#fff" stroke="#999"/><circle cx="${25 + i * ((w - 32) / 6)}" cy="${h / 2}" r="6" fill="${c}"/>`; }).join(''),
    pins: [{ n: 'DIN', role: 'out' }, { n: '5V', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    note: 'حط مقاومة 330Ω على سلك DIN. الشريط اللي فيه أكتر من 30 ليدة محتاج باور 5V لوحده (كل 60 ليدة عايزة حوالي 3A)، وأرضي الباور يتوصل بأرضي البوردة.',
    bom: [{ name: 'مقاومة 330Ω', shop: '330 ohm resistor', qty: 1 }]
  },
  bme280: {
    name: 'حساس BME280 (حرارة + رطوبة + ضغط جوي)', shop: 'BME280 I2C Sensor Module 3.3V', photo: 'bme280',
    desc: 'أدق من DHT22، وكمان بيقيس الضغط الجوي. بيتوصل بسلكين بس (I2C).',
    w: 130, h: 100,
    art: (w, h) => pcb(w, h, '#6a1b9a') + `<rect x="${w / 2 - 12}" y="${h / 2 - 16}" width="24" height="24" rx="2" fill="url(#metal)" stroke="#777"/><circle cx="${w / 2 + 6}" cy="${h / 2 - 10}" r="2" fill="#555"/>` + T(w / 2, h - 12, 'BME280', 'pt'),
    pins: [{ n: 'SDA', role: 'i2c_SDA' }, { n: 'SCL', role: 'i2c_SCL' }, { n: 'VCC', role: 'v3' }, { n: 'GND', role: 'gnd' }],
    note: 'اشتري نسخة 3.3V. لو مكتوب عليها BMP280 يبقى من غير رطوبة.'
  },
  pzem: {
    name: 'عداد كهربا PZEM-004T v3 (100A + الحلقة)', shop: 'PZEM-004T V3.0 100A with CT coil', photo: 'pzem',
    desc: 'بيقيس الفولت والأمبير والواط والكيلووات ساعة لاستهلاك البيت أو أي جهاز، وتشوف الاستهلاك على الموبايل.',
    w: 190, h: 140,
    art: (w, h) => `<rect x="6" y="6" width="${w - 12}" height="${h - 12}" rx="6" fill="#263238"/>` + terminal(14, 14, 4, ['V', 'V', 'CT', 'CT']) + `<circle cx="${w - 50}" cy="${h / 2 + 10}" r="30" fill="none" stroke="#111" stroke-width="12"/>` + T(60, h - 30, 'PZEM-004T', 'pt'),
    pins: [{ n: 'TX', role: 'in' }, { n: 'RX', role: 'out' }, { n: '5V', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'خطر: طرفين V بيتوصلوا بكهربا 220، والحلقة (CT) بتتركب حوالين السلك الحي بس. افصل البريكر قبل التركيب، وخلي فني كهربا يركّب الجزء ده.'
  },
  flow: {
    name: 'حساس تدفق مياه YF-S201 (½ بوصة)', shop: 'YF-S201 Water Flow Sensor 1/2 inch', photo: 'flow',
    desc: 'بيتركب على ماسورة المياه، وبيقيس كام لتر بيعدّي في الدقيقة وإجمالي الاستهلاك. وبيكشف لو في تسريب.',
    w: 180, h: 100,
    art: (w, h) => `<rect x="4" y="${h / 2 - 14}" width="${w - 8}" height="28" rx="6" fill="#111"/><rect x="${w / 2 - 30}" y="${h / 2 - 34}" width="60" height="58" rx="8" fill="#222"/><circle cx="${w / 2}" cy="${h / 2 - 6}" r="16" fill="#eee" opacity=".2"/>` + T(w / 2, h - 6, 'YF-S201', 'pt'),
    pins: [{ n: 'SIG', role: 'in' }, { n: 'VCC', role: 'v5' }, { n: 'GND', role: 'gnd' }],
    noteEsp: 'السلك الأصفر (SIG) بيطلّع 5 فولت، والبوردة تستحمل 3.3 بس. عشان كده هتعمل مقسّم جهد: SIG ← مقاومة 10k ← البوردة، ومن نفس نقطة البوردة مقاومة 20k ← الأرضي.',
    note: 'السهم اللي على الحساس لازم يكون في نفس اتجاه المياه.',
    bomEsp: [{ name: 'مقاومة 10kΩ', shop: '10K ohm resistor', qty: 1 }, { name: 'مقاومة 20kΩ', shop: '20K ohm resistor', qty: 1 }]
  },
  ir_rx: {
    name: 'مستقبل ريموت IR (VS1838B موديول)', shop: 'IR Receiver Module VS1838B 38KHz', photo: 'ir_rx',
    desc: 'بيخلّي أي ريموت قديم عندك (ريموت التلفزيون مثلاً) يشغّل النور أو أي حاجة. بيتعلّم كود كل زرار لوحده.',
    w: 130, h: 90,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<rect x="${w / 2 - 14}" y="18" width="28" height="30" rx="3" fill="#111"/><circle cx="${w / 2}" cy="30" r="9" fill="#333"/>` + led(w / 2, h - 18),
    pins: [{ n: 'OUT', role: 'in' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'بعد ما تحرق: وجّه الريموت على المستقبل ودوس أي زرار، وكوده هيظهر في الحالة. وبعدين اعمل أمر تلقائي بالكود ده.'
  },
  ir_tx: {
    name: 'مرسل IR (ليد أشعة تحت حمرا KY-005)', shop: 'IR Transmitter Module KY-005', photo: 'ir_tx',
    desc: 'بيبعت أوامر زي الريموت، فتشغّل التكييف أو التلفزيون من الموبايل أو في ميعاد.',
    w: 130, h: 90,
    art: (w, h) => pcb(w, h, '#1d5ea8') + `<rect x="${w / 2 - 6}" y="14" width="12" height="22" rx="6" fill="#b3c7ff" stroke="#556"/><path d="M${w / 2 + 10} 22l14-6M${w / 2 + 10} 28l16 0M${w / 2 + 10} 34l14 6" stroke="#ff5252" stroke-width="2"/>`,
    pins: [{ n: 'SIG', role: 'out' }, { n: 'VCC', role: 'vio' }, { n: 'GND', role: 'gnd' }],
    note: 'مداه حوالي 2 لـ 3 متر، ولازم يكون موجّه على الجهاز. لو عايزه يوصل لمسافة أبعد، شغّل الليد بترانزستور.'
  },

  // ------------------------------------------------------------ كهربا
  cap: {
    name: 'مكثف 1000µF 16V', shop: 'Electrolytic Capacitor 1000uF 16V', photo: 'cap',
    desc: 'بيمنع البوردة تعمل ريستارت لما الريلاي يشتغل. الريلاي بيسحب تيار عالي فجأة، فالمكثف بيعوّضه.',
    w: 110, h: 110,
    art: (w, h) => `<rect x="${w / 2 - 24}" y="10" width="48" height="${h - 30}" rx="8" fill="#1f3b73"/><rect x="${w / 2 + 10}" y="10" width="10" height="${h - 30}" fill="#9fb3d9"/>` + T(w / 2 + 15, h / 2 - 6, '−', 'pt', 'middle', 'fill="#123"') + T(w / 2 - 6, h / 2, '1000µF', 'pt', 'middle', 'style="font-size:8px" transform="rotate(-90 ' + (w / 2 - 6) + ' ' + (h / 2) + ')"'),
    pins: [{ n: '+', role: 'v5' }, { n: '−', role: 'gnd' }],
    note: 'خلي بالك من الاتجاه: الرجل الطويلة (+) على 5V، والجنب اللي عليه الشريط (−) على GND. لو اتعكس ممكن يفرقع.'
  },
  hlk: {
    name: 'باور من الكهربا 220V لـ 5V (HLK-PM01)', shop: 'HLK-PM01 220V to 5V 3W', photo: 'hlk',
    desc: 'بيحوّل كهربا البيت لـ 5 فولت، وبيتركب جوه البوكس. ده للتركيب الدائم، وبدل الشاحن.',
    w: 150, h: 110,
    art: (w, h) => `<rect x="10" y="10" width="${w - 20}" height="${h - 20}" rx="6" fill="#111"/>` + T(w / 2, h / 2 - 4, 'HLK-PM01', 'pt') + T(w / 2, h / 2 + 14, '220V→5V', 'pt', 'middle', 'style="font-size:9px;fill:#ffb199"'),
    pins: [{ n: '+Vo', role: 'vsrc' }, { n: '-Vo', role: 'gnd' }],
    note: 'خطر: طرفين AC بيتوصلوا بكهربا 220. افصل الكهربا من البريكر قبل ما تلمس أي حاجة، وحط فيوز 1A على السلك الحي، وخلي الجزء ده بعيد عن إيدك جوه البوكس.',
    bom: [{ name: 'فيوز صغير 1A + حامل فيوز', shop: 'Fuse 1A + holder', qty: 1 }]
  },
  adapter: {
    name: 'أدابتر 5V 2A بسلكين (أو فيشة DC)', shop: 'Adapter 5V 2A + DC female jack', photo: 'adapter',
    desc: 'شاحن 5 فولت، طرفه سلكين بيتوصلوا على البوردة. ده أأمن من 220 مباشرة.',
    w: 140, h: 110,
    art: (w, h) => `<rect x="14" y="14" width="${w - 50}" height="${h - 28}" rx="8" fill="#2b2b2b"/>` + T((w - 36) / 2 + 7, h / 2 + 4, '5V 2A', 'pt') + `<path d="M${w - 36} ${h / 2}h26" stroke="#111" stroke-width="6"/>`,
    pins: [{ n: '+5V', role: 'vsrc' }, { n: 'GND', role: 'gnd' }],
    note: 'اتأكد من الموجب: السلك اللي عليه خط أبيض غالباً هو الموجب، بس قيسه بالأفوميتر الأول.'
  }
};

// حاجات تتشرى بس ومش بتظهر في الرسمة
const EXTRAS = {
  wires: { name: 'أسلاك جمبر (دوبونت) فيميل-فيميل وميل-فيميل', shop: 'Jumper wires F-F + M-F 20cm', qty: '20 + 20' },
  usb: { name: 'شاحن موبايل 5V 2A + كابل USB مناسب للبوردة', shop: 'Charger 5V 2A + Micro USB / Type-C cable', qty: 1 },
  box: { name: 'بوكس بلاستيك للتجميع', shop: 'Plastic project box', qty: 1 },
  wago: { name: 'وصلات Wago (لتوزيع 5V والأرضي)', shop: 'Wago 221-413 connectors', qty: 2 },
  shrink: { name: 'جلبة حرارية + كاوية ولحام', shop: 'Heat shrink tubes', qty: 'شوية' }
};
