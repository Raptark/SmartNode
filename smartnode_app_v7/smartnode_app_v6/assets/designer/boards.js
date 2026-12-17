'use strict';
// ===================================================================== البوردات
// كل بوردة: ترتيب الرجول الحقيقي على الجنبين (L = شمال ، R = يمين) من فوق لتحت،
// وأي رجل هتتستخدم في إيه بالترتيب المفضّل (الأأمن الأول).
// null في الترتيب = مسافة فاضية.

const BOARDS = {
  nodemcu: {
    name: 'NodeMCU', family: 'esp8266',
    photo: 'https://protosupplies.com/wp-content/uploads/2018/07/ESP8266-NodeMCU-V1.0-ESP-12E-WiFi-Module.jpg',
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
    photo: 'https://protosupplies.com/wp-content/uploads/2019/02/ESP8266-D1-Mini-V2-ESP-12-WiFi-Module.jpg',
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
    photo: 'https://protosupplies.com/wp-content/uploads/2020/04/ESP8266-D1-R2-WiFi-with-Uno-Footprint.jpg',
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
    photo: 'https://cdn.espboards.net/boards/esp32doit-devkit-v1/cover-376.png?v=f3be9392',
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
    photo: 'https://store.arduino.cc/cdn/shop/files/A000066_03.front_934x700.jpg?v=1727098250',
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
    photo: 'https://store.arduino.cc/cdn/shop/files/A000005_03.front_934x700.jpg?v=1777476619',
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


// ===================================================================== بوردات إضافية
Object.assign(BOARDS, {
  esp32_38: {
    name: 'ESP32 DevKitC (38 رجل)', family: 'esp32', short: 'ESP32-38',
    photo: 'https://docs.espressif.com/projects/esp-dev-kits/en/latest/esp32/_images/esp32-devkitc-v4-functional-overview.png',
    chip: 'esp32', wifi: true, logic: 3.3,
    desc: 'نفس ESP32 بس النسخة الأصلية من Espressif، وفيها 38 رجل. الرجول مكتوب عليها رقم الـ GPIO على طول.',
    shop: 'ESP32-DevKitC V4 38 pin (ESP32-WROOM-32)',
    w: 210, color: '#1c1c1c',
    L: ['3V3', 'EN', 'VP', 'VN', 'IO34', 'IO35', 'IO32', 'IO33', 'IO25', 'IO26', 'IO27', 'IO14', 'IO12', 'GND', 'IO13', 'SD2', 'SD3', 'CMD', '5V'],
    R: ['GND', 'IO23', 'IO22', 'TX', 'RX', 'IO21', 'GND', 'IO19', 'IO18', 'IO5', 'IO17', 'IO16', 'IO4', 'IO0', 'IO2', 'IO15', 'SD1', 'SD0', 'CLK'],
    gpio: { VP: 36, VN: 39, IO34: 34, IO35: 35, IO32: 32, IO33: 33, IO25: 25, IO26: 26, IO27: 27, IO14: 14, IO12: 12, IO13: 13, IO23: 23, IO22: 22, TX: 1, RX: 3, IO21: 21, IO19: 19, IO18: 18, IO5: 5, IO17: 17, IO16: 16, IO4: 4, IO0: 0, IO2: 2, IO15: 15 },
    use: {
      out: ['IO26', 'IO27', 'IO25', 'IO33', 'IO32', 'IO14', 'IO13', 'IO4', 'IO16', 'IO17'],
      in: ['IO33', 'IO32', 'IO27', 'IO14', 'IO13', 'IO4', 'IO16', 'IO17', 'IO25', 'IO26'],
      analog: ['IO34', 'IO35', 'IO32', 'IO33', 'VP', 'VN'],
      i2c: { SDA: 'IO21', SCL: 'IO22' }, spi: { SCK: 'IO18', MISO: 'IO19', MOSI: 'IO23', SS: 'IO5' }, rfidRst: ['IO22'],
      reset: null, v5: '5V', v3: '3V3', gnd: 'GND'
    },
    notes: { IO12: 'IO12 لازم تفضل LOW وقت التشغيل.', IO0: 'IO0 هي زرار BOOT.' },
    buttons: [{ label: 'EN', y: 'bottom', x: -45 }, { label: 'BOOT', y: 'bottom', x: 45 }]
  },

  mega: {
    name: 'Arduino Mega 2560', family: 'avr', short: 'Mega',
    photo: 'https://store.arduino.cc/cdn/shop/files/A000067_00.front_934x700.jpg?v=1727098253',
    chip: 'avr', wifi: false, logic: 5,
    desc: 'الأكبر في عيلة أردوينو: 54 رجل و16 مدخل أنالوج. للمشاريع اللي فيها مكونات كتير ومن غير واي فاي.',
    shop: 'Arduino Mega 2560 R3 + كابل USB',
    w: 250, color: '#00878f',
    L: ['IOREF', 'RESET', '3.3V', '5V', 'GND', 'GND', 'VIN', null, 'A0', 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', null, 'A8', 'A9', 'A10', 'A11', 'A12', 'A13', 'A14', 'A15'],
    R: ['AREF', 'GND', '13', '12', '11', '10', '9', '8', null, '7', '6', '5', '4', '3', '2', null, '14', '15', '16', '17', '18', '19', '20', '21', null, '22', '23', '24', '25', '26', '27', '28', '29', '30', '31', null, '50', '51', '52', '53'],
    gpio: Object.assign({}, ...Array.from({ length: 54 }, (_, i) => ({ [String(i)]: i })), ...Array.from({ length: 16 }, (_, i) => ({ ['A' + i]: 'A' + i }))),
    use: {
      out: ['22', '23', '24', '25', '26', '27', '28', '29', '7', '6', '5', '4'],
      in: ['30', '31', '2', '3', '8', '9', '14', '15', '16', '17', 'A8', 'A9'],
      analog: ['A0', 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7'],
      i2c: { SDA: '20', SCL: '21' }, spi: { SCK: '52', MISO: '50', MOSI: '51', SS: '53' }, rfidRst: ['10', '9'],
      reset: null, v5: '5V', v3: '3.3V', gnd: 'GND'
    },
    notes: {},
    buttons: [{ label: 'RESET', y: 'top', x: -40 }]
  }
});

// ESP32-CAM (AI-Thinker): بتظهر بس للمشاريع اللي محتاجاها (قراية العداد بالكاميرا)
Object.assign(BOARDS, {
  esp32cam: {
    name: 'ESP32-CAM (AI-Thinker)', family: 'esp32', short: 'ESP32-CAM', special: true,
    chip: 'esp32', wifi: true, logic: 3.3,
    desc: 'بوردة ESP32 صغيرة عليها كاميرا OV2640 وفتحة كارت ميموري وفلاش LED. مفيهاش USB، فبتتحرق بموديول ESP32-CAM-MB أو محوّل USB-TTL.',
    shop: 'ESP32-CAM AI-Thinker OV2640 + ESP32-CAM-MB',
    w: 170, color: '#1c1c1c',
    L: ['5V', 'GND', 'IO12', 'IO13', 'IO15', 'IO14', 'IO2', 'IO4'],
    R: ['3V3', 'IO16', 'IO0', 'GND', 'VCC', 'U0R', 'U0T', 'GND'],
    gpio: { IO12: 12, IO13: 13, IO15: 15, IO14: 14, IO2: 2, IO4: 4, IO16: 16, IO0: 0, U0R: 3, U0T: 1 },
    use: { out: [], in: [], analog: [], i2c: {}, spi: {}, rfidRst: [], reset: null, v5: '5V', v3: '3V3', gnd: 'GND' },
    notes: { IO0: 'IO0 لازم يتوصل بـ GND وقت الحرق بس (موديول MB بيعملها لوحده).' },
    buttons: [{ label: 'RST', y: 'bottom', x: 0 }]
  }
});

// ---------------------------------------------------------------- KinCony
// بوردات جاهزة على قضيب DIN: ESP32 + ريلايهات + مداخل معزولة + بازر على نفس البوردة.
// الريلايهات والمداخل اللي على شرائح PCF8574 بتاخد أرقام افتراضية من 100 (السوفت بيفهمها).
// relays/dins: [label, gpio]. الأطراف اللي على الجناب (L و R) هي اللي بتوصل عليها حساسات.
function kincony(o) {
  const gpio = {}, L = [], R = [];
  (o.dins || []).forEach(([l, g]) => { gpio[l] = g; L.push(l); });
  if (o.dins && o.dins.length) L.push('GND');
  (o.analog || []).forEach(([l, g]) => { gpio[l] = g; L.push(l); });
  (o.io || []).forEach(([l, g]) => { gpio[l] = g; R.push(l); });
  R.push('5V', '3V3', 'GND');
  (o.relays || []).forEach(([l, g]) => { gpio[l] = g; });
  if (o.i2c) { gpio.SDA = o.i2c[0]; gpio.SCL = o.i2c[1]; }
  const io = (o.io || []).map(x => x[0]);
  return Object.assign({
    family: 'kincony', chip: 'esp32', wifi: true, logic: 3.3, kincony: true,
    w: 250, color: '#0d4f3c',
    L, R, gpio,
    use: {
      out: io.slice(), in: io.slice(), din: (o.dins || []).map(x => x[0]), analog: (o.analog || []).map(x => x[0]),
      i2c: o.i2c ? { SDA: 'SDA', SCL: 'SCL' } : {}, spi: {}, rfidRst: [], reset: null, v5: '5V', v3: '3V3', gnd: 'GND'
    },
    notes: {}, buttons: [{ label: 'RESET', y: 'bottom', x: -45 }, { label: 'DL', y: 'bottom', x: 45 }]
  }, o);
}
const R8 = (base, n = 8, pfx = 'R') => Array.from({ length: n }, (_, i) => [pfx + (i + 1), base + i]);
const KC_PHOTO = 'https://shop.kincony.com/cdn/shop/files/';
Object.assign(BOARDS, {
  kc_a2: kincony({
    name: 'KinCony KC868-A2', short: 'KC868-A2', photo: KC_PHOTO + '1.webp?v=1713525489',
    desc: 'ريلايين 10A ومدخلين معزولين على بوردة DIN، ومعاها مكان لموديول 4G. مناسبة لبوابة أو موتور مياه.',
    shop: 'KinCony KC868-A2 ESP32 2CH relay', relays: [['R1', 15], ['R2', 2]], relayInv: false,
    dins: [['DI1', 36], ['DI2', 39]], io: [['IO1', 33], ['IO2', 14]], analog: []
  }),
  kc_a4: kincony({
    name: 'KinCony KC868-A4', short: 'KC868-A4', photo: KC_PHOTO + 'a4-1.webp?v=1713526504',
    desc: '4 ريلايهات و4 مداخل معزولة و4 مداخل أنالوج، وجواها بازر ومستقبل ومرسل ريموت IR. أشهر بوردة KinCony.',
    shop: 'KinCony KC868-A4 ESP32 4CH relay', relays: [['R1', 2], ['R2', 15], ['R3', 5], ['R4', 4]], relayInv: false,
    dins: [['DI1', 36], ['DI2', 39], ['DI3', 27], ['DI4', 14]], io: [['TEMP', 13]],
    analog: [['A1', 34], ['A2', 35], ['A3', 32], ['A4', 33]], buzzer: 18, onboard: { ir_rx: 23, ir_tx: 22 }
  }),
  kc_a4s: kincony({
    name: 'KinCony KC868-A4S', short: 'KC868-A4S', photo: KC_PHOTO + 'main1_6f8e8d52-892e-4e5f-9750-65943195d358.jpg?v=1713527999',
    desc: '4 ريلايهات و12 مدخل معزول و4 أنالوج، وفيها مكان لشريحة GSM للرسايل والمكالمات.',
    shop: 'KinCony KC868-A4S ESP32 4CH GSM relay', i2c: [4, 16], sys: { i2c: [[4, 16]], pcf: [{ a: 0x24 }, { a: 0x22 }] },
    relays: R8(100, 4), relayInv: true, dins: R8(108, 8, 'DI'), dinInv: true,
    io: [['IO1', 5], ['IO2', 14]], analog: [['A1', 36], ['A2', 39], ['A3', 34], ['A4', 35]]
  }),
  kc_a6: kincony({
    name: 'KinCony KC868-A6', short: 'KC868-A6', photo: KC_PHOTO + 'main1_53367f27-c5f1-4037-9502-b7bcbb51b042.jpg?v=1713528460',
    desc: '6 ريلايهات و6 مداخل معزولة و4 أنالوج ومخرجين أنالوج، وفيها ساعة RTC وشاشة.',
    shop: 'KinCony KC868-A6 ESP32 6CH relay', i2c: [4, 15], sys: { i2c: [[4, 15]], pcf: [{ a: 0x24 }, { a: 0x22 }] },
    relays: R8(100, 6), relayInv: true, dins: R8(108, 6, 'DI'),
    io: [['IO1', 32], ['IO2', 33]], analog: [['A1', 36], ['A2', 39], ['A3', 34], ['A4', 35]]
  }),
  kc_a8: kincony({
    name: 'KinCony KC868-A8', short: 'KC868-A8', photo: KC_PHOTO + '1_b2cd2140-232d-4e3b-b385-eab189562102.webp?v=1713747630',
    desc: '8 ريلايهات و8 مداخل معزولة و4 أطراف لحساسات الحرارة، وفيها منفذ إيثرنت.',
    shop: 'KinCony KC868-A8 ESP32 8CH relay', i2c: [4, 5], sys: { i2c: [[4, 5]], pcf: [{ a: 0x24 }, { a: 0x22 }] },
    relays: R8(100), relayInv: true, dins: R8(108, 8, 'DI'),
    io: [['HT1', 14], ['HT2', 13], ['HT3', 32], ['HT4', 33]], analog: [['A1', 34], ['A2', 35]]
  }),
  kc_a8s: kincony({
    name: 'KinCony KC868-A8S', short: 'KC868-A8S', photo: KC_PHOTO + 'main1_673a1d2f-2a83-40cf-80ac-23eef3d519ea.jpg?v=1713919505',
    desc: '8 ريلايهات و8 مداخل معزولة و4 أنالوج، وجواها بازر ومكان لشريحة GSM.',
    shop: 'KinCony KC868-A8S ESP32 8CH GSM relay', i2c: [4, 5], sys: { i2c: [[4, 5]], pcf: [{ a: 0x24 }, { a: 0x22 }] },
    relays: R8(100), relayInv: true, dins: R8(108, 8, 'DI'),
    io: [['HT1', 14], ['LED', 12]], analog: [['A1', 36], ['A2', 39], ['A3', 34], ['A4', 35]], buzzer: 2
  }),
  kc_a16: kincony({
    name: 'KinCony KC868-A16', short: 'KC868-A16', photo: KC_PHOTO + 'a16-main1.jpg?v=1713921656',
    desc: '16 مخرج MOSFET (بيشغّلوا ريلايهات 12V أو ليد) و16 مدخل معزول و4 أنالوج. للبيوت والمشاريع الكبيرة.',
    shop: 'KinCony KC868-A16 ESP32 16CH', i2c: [4, 5], sys: { i2c: [[4, 5]], pcf: [{ a: 0x24 }, { a: 0x25 }, { a: 0x22 }, { a: 0x21 }] },
    relays: R8(100, 16, 'Y'), relayInv: true, dins: R8(116, 16, 'X'),
    io: [['HT1', 32], ['HT2', 33], ['HT3', 14]], analog: [['A1', 36], ['A2', 34], ['A3', 35], ['A4', 39]]
  }),
  kc_a16s: kincony({
    name: 'KinCony KC868-A16S', short: 'A16S', photo: KC_PHOTO + 'main1_e60f65c4-aab1-4f3e-88bf-f8cecab0f0ce.jpg?v=1714955985',
    desc: '16 ريلاي و16 مدخل معزول و4 أنالوج، ومكان لموديول 4G.',
    shop: 'KinCony A16S ESP32 16CH 4G relay', i2c: [4, 5], sys: { i2c: [[4, 5]], pcf: [{ a: 0x24 }, { a: 0x25 }, { a: 0x22 }, { a: 0x23 }] },
    relays: R8(100, 16), relayInv: true, dins: R8(116, 16, 'DI'),
    io: [], analog: [['A1', 36], ['A2', 34], ['A3', 35], ['A4', 39]]
  }),
  kc_a32: kincony({
    name: 'KinCony KC868-A32', short: 'KC868-A32', photo: KC_PHOTO + 'main1_5cf49106-7b01-4b94-86e3-80a171bd1b09.jpg?v=1713922859',
    desc: '32 ريلاي و32 مدخل معزول و4 أنالوج. لوحة توزيع بيت كامل.',
    shop: 'KinCony KC868-A32 ESP32 32CH relay',
    sys: { i2c: [[15, 13], [4, 5]], pcf: [{ a: 0x24 }, { a: 0x25 }, { a: 0x21 }, { a: 0x22 }, { a: 0x24, b: 1 }, { a: 0x25, b: 1 }, { a: 0x21, b: 1 }, { a: 0x22, b: 1 }] },
    relays: R8(100, 32), relayInv: true, dins: R8(132, 32, 'DI'),
    io: [['HT1', 32], ['HT2', 33], ['HT3', 14]], analog: [['A1', 39], ['A2', 34], ['A3', 36], ['A4', 35]]
  }),
  kc_e16s: kincony({
    name: 'KinCony KC868-E16S', short: 'E16S',
    desc: '16 ريلاي و16 مدخل معزول و4 أنالوج وبازر، ومنفذ إيثرنت.',
    shop: 'KinCony KC868-E16S ESP32 16CH relay', i2c: [16, 15], sys: { i2c: [[16, 15]], pcf: [{ a: 0x21 }, { a: 0x25 }, { a: 0x22 }, { a: 0x24 }] },
    relays: R8(100, 16), relayInv: true, dins: R8(116, 16, 'DI'),
    io: [['IO1', 14], ['IO2', 33]], analog: [['A1', 36], ['A2', 35], ['A3', 34], ['A4', 39]], buzzer: 2
  })
});
// المداخل اللي بتظهر على الجنب الشمال: أول 8 بس عشان الرسمة متبقاش طويلة
for (const k in BOARDS) {
  const b = BOARDS[k];
  if (!b.kincony) continue;
  const extra = b.L.filter(l => /^(DI|X)\d+$/.test(l)).slice(8);
  if (extra.length) b.L = b.L.filter(l => !extra.includes(l));
  b.use.din = b.use.din.filter(l => b.L.includes(l));
  b.allRelays = b.relays.length; b.allDins = (b.dins || []).length;
}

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
  if (b.kincony) {
    // بوردة KinCony: موديول ESP32 فوق، والريلايهات الزرقا تحت بعض في النص
    const mw = w * 0.5, mx = (w - mw) / 2;
    s += `<rect x="${mx}" y="14" width="${mw}" height="56" rx="3" fill="url(#metal)" stroke="#777"/><text x="${w / 2}" y="47" text-anchor="middle" class="chiptxt">ESP32</text>`;
    const n = Math.min(b.relays.length, 8), rh = Math.min(34, (h - 190) / Math.max(n, 1) - 6);
    for (let i = 0; i < n; i++) {
      const y = 90 + i * (rh + 6);
      s += `<rect x="${w / 2 - 36}" y="${y}" width="72" height="${rh}" rx="3" fill="#1565c0" stroke="#0d47a1"/><text x="${w / 2}" y="${y + rh / 2 + 4}" text-anchor="middle" class="bpin" fill="#e3f2fd">${b.relays[i][0]}</text>`;
    }
    if (b.relays.length > 8) s += `<text x="${w / 2}" y="${90 + n * (rh + 6) + 14}" text-anchor="middle" class="bpin" fill="#cde">+ ${b.relays.length - 8} ريلاي</text>`;
  } else if (b.chip === 'esp8266' || b.chip === 'esp32') {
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
  if (b.kincony) s += `<text x="${w / 2}" y="${h - 84}" text-anchor="middle" class="bpin" fill="#9fd" style="font-size:13px;font-weight:700">${b.short}</text>`;
  else s += `<text x="${w / 2}" y="${ny}" text-anchor="middle" class="bname" transform="rotate(-90 ${w / 2} ${ny})">${b.short}</text>`;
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
function boardSvg(key) {
  const geo = boardGeometry(BOARDS[key]);
  return `<svg viewBox="-20 -20 ${geo.w + 40} ${geo.h + 40}" class="thumb">${SVG_DEFS}${boardArt(key, geo)}</svg>`;
}
// صورة البوردة الحقيقية، ولو مفتحتش (مفيش نت مثلاً) الرسمة بتظهر مكانها
function boardThumb(key) {
  const b = BOARDS[key];
  if (!b.photo) return boardSvg(key);
  return `<div class="real"><img src="${b.photo}" alt="${b.name}" loading="lazy" referrerpolicy="no-referrer" onerror="this.parentNode.outerHTML=boardSvg('${key}')"></div>`;
}

// مجموعات البوردات حسب نوع الشريحة
const FAMILIES = [
  { key: 'esp8266', name: 'ESP8266', tag: '📶 واي فاي', chipNote: 'شريحة ESP8266 (ESP-12E / ESP-12F)',
    desc: 'الأرخص والأشهر. فيها واي فاي فبتتحكم فيها من الموبايل من أي مكان، بس فيها مدخل أنالوج واحد. الـ 3 دول نفس الشريحة بالظبط، الفرق في الحجم والشكل بس.',
    boards: ['nodemcu', 'd1mini', 'd1r2'],
    info: [{ name: 'ESP-01 / ESP-01S', photo: 'https://protosupplies.com/wp-content/uploads/2018/05/ESP8266-ESP-01-Module-2.jpg', text: 'موديول صغير فيه رجلين بس. مناسب لموديول "ESP-01 Relay" الجاهز. بتحرقه من صفحة الحرق (زرار ESP-01)، وبتظبط الريلاي من صفحة الجهاز.' }] },
  { key: 'esp32', name: 'ESP32', tag: '📶 واي فاي + بلوتوث', chipNote: 'شريحة ESP32 (ESP-WROOM-32)',
    desc: 'أقوى وفيها رجول ومداخل أنالوج أكتر. الأنسب للمشاريع الكبيرة، والوحيدة اللي بتشغّل تليجرام مع سيرفر مشفّر براحتها.',
    boards: ['esp32', 'esp32_38', 'esp32cam'] },
  { key: 'kincony', name: 'KinCony (ESP32 جاهزة)', tag: '🏭 بوردة صناعية جاهزة', chipNote: 'ESP32 + ريلايهات + مداخل معزولة على قضيب DIN',
    desc: 'بوردات جاهزة للتركيب في لوحة الكهربا: الريلايهات والمداخل والبازر على نفس البوردة، فمفيش موديولات ولا أسلاك جمبر. بتشتغل على 12 فولت، وبتتبرمج بأردوينو. SmartNode بيشتغل عليها على طول.',
    boards: ['kc_a2', 'kc_a4', 'kc_a4s', 'kc_a6', 'kc_a8', 'kc_a8s', 'kc_a16', 'kc_a16s', 'kc_a32', 'kc_e16s'],
    info: [{ name: 'إصدارات v3 و B-series (ESP32-S3)', text: 'زي KC868-A2v3 و A6v3 و A8v3 و A16v3 و B4. شريحتها ESP32-S3، ولسه مش مدعومة في SmartNode.' }] },
  { key: 'avr', name: 'Arduino (ATmega)', tag: '🔌 من غير واي فاي', chipNote: 'ATmega328P / ATmega2560',
    desc: 'المشروع بيشتغل لوحده من غير موبايل. الكود بيترفع من Arduino IDE.',
    boards: ['uno', 'nano', 'mega'] }
];
const familyOf = k => FAMILIES.find(f => f.boards.includes(k));

// بوردات KinCony فيها مدخل I2C (SDA و SCL) على كونكتور جنب الشاشة: نرسمه في الصورة عشان حساس BME280 والشاشات يتوصلوا عليه
for (const k in BOARDS) {
  const b = BOARDS[k];
  if (!b.kincony || !b.use || !b.use.i2c || !b.use.i2c.SDA) continue;
  for (const n of [b.use.i2c.SDA, b.use.i2c.SCL]) if (!b.L.includes(n) && !b.R.includes(n)) b.R.push(n);
}
