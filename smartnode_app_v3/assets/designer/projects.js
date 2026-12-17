'use strict';
// ===================================================================== المشاريع والأسئلة
// كل سؤال: { id, q, help (فايدته), type: 'choice'|'yesno'|'multi', options:[{v,label,help}], def, when(ans,board) }
// build(ans, ctx) بيرجع { parts:[instance], rules:[[when,event,do,cmd]] }
// instance = { pid, key, label, skip:[pin names], comps(pinOf) => [SmartNode components] }

// ---- ريلاي: نوع التشغيل حسب البوردة
function relayFlags(ans, board) {
  const low = ans.relay_type !== 'high';
  if (!low) return {};
  return board.logic < 5 ? { open_drain: true } : { inverted: true };
}
function relayPid(count, ans) {
  if (ans.relay_type === 'ssr' && count === 1) return 'ssr1';
  const ch = +ans.relay_ch || 0;   // المستخدم اختار حجم الموديول بنفسه
  if (ch >= count && [1, 2, 4, 8, 16].includes(ch)) return 'relay' + ch;
  return count === 1 ? 'relay1' : count === 2 ? 'relay2' : count <= 4 ? 'relay4' : count <= 8 ? 'relay8' : 'relay16';
}
// موديول ريلاي واحد لكذا ريلاي
function relays(ctx, list) { // list: [{id, name, pulse}]
  const pid = relayPid(list.length, ctx.ans);
  const pinNames = PARTS[pid].pins.filter(p => p.role === 'out').map(p => p.n);
  // القنوات الزيادة في الموديول: مفاتيح احتياطي في الأبلكيشن (لو فيه رجول فاضية)، أو متسابة
  const spare = ctx.ans.relay_spare === 'no' ? [] : pinNames.slice(list.length).map((n, i) => ({ id: 'out' + (list.length + i + 1), name: 'مخرج ' + (list.length + i + 1), spare: true }));
  const all = list.concat(spare);
  return {
    pid, key: 'relays', label: list.map(r => r.name).join(' + ') + (spare.length ? ` (+ ${spare.length} احتياطي)` : ''),
    skip: pinNames.slice(all.length),
    optional: pinNames.slice(list.length, all.length),
    used: list.length,
    comps: pinOf => all.map((r, i) => Object.assign({ type: 'relay', id: r.id, name: r.name, pin: pinOf(pinNames[i]) },
      relayFlags(ctx.ans, ctx.board), r.pulse ? { pulse_ms: r.pulse } : {})).filter(c => c.pin !== undefined)
  };
}
function buzzer(ctx, id = 'buzzer1', name = 'البازر') {
  const npn = ctx.ans.buzzer_type === 'npn';
  return {
    pid: npn ? 'buzzer_npn' : 'buzzer_mod', key: id, label: name,
    comps: pinOf => [Object.assign({ type: 'buzzer', id, name, pin: pinOf(npn ? 'SIG' : 'I/O') }, npn ? {} : { inverted: true })]
  };
}
const simple = (pid, key, label, make) => ({ pid, key, label, comps: make });

// ---- أسئلة مشتركة
const Q_BUZZER = {
  id: 'buzzer', type: 'yesno', def: 'yes',
  q: 'عايز بازر (صفارة)؟',
  help: 'بيدّيك صوت: صفارة قصيرة لما الكارت يتقبل، وصفارات كتير لما يترفض. وفي الإنذارات بيصفّر بصوت عالي لحد ما المشكلة تتحل. من غيره هتعرف من الموبايل بس.'
};
const Q_BUZZER_TYPE = {
  id: 'buzzer_type', type: 'choice', def: 'mod',
  q: 'نوع البازر؟',
  help: 'الاتنين بيعملوا نفس الحاجة. الفرق في سهولة التركيب وعلو الصوت.',
  options: [
    { v: 'mod', label: 'موديول بازر (3 رجول)', help: 'أسهل حاجة: بيتوصل بأسلاك جمبر من غير لحام. صوته متوسط.' },
    { v: 'npn', label: 'بازر 5V + ترانزستور', help: 'صوته أعلى، بس محتاج لحام 3 قطع صغيرة. ده اللي في كيت البوابة.' }
  ],
  when: (a, b) => (a.buzzer === 'yes' || a._needBuzzer) && !(b && b.kincony && b.buzzer != null)
};

const PROJECTS = {
  gate: {
    name: 'فتح بوابة / باب بالكارت', icon: '🚪',
    desc: 'تلمس الكارت للقارئ فالباب يفتح. ولو البوردة فيها واي فاي، تقدر تفتح كمان من الموبايل.',
    questions: [
      {
        id: 'access', type: 'choice', def: 'card', q: 'هتدخل بإيه؟',
        help: 'الكارت أسهل وأسرع. الكيباد مش محتاج حاجة في جيبك، بس بياخد 8 رجول، فلو اخترت الاتنين مع بعض هتحتاج ESP32 أو Arduino Uno.',
        options: [
          { v: 'card', label: 'كارت / ميدالية RFID', help: 'بتلمس الكارت للقارئ فالباب يفتح.' },
          { v: 'keypad', label: 'كيباد بكود سري', help: 'بتكتب الكود وبعدين # فالباب يفتح.' },
          { v: 'both', label: 'الاتنين', help: 'كارت أو كود، أيهم.' }
        ]
      },
      {
        id: 'open_type', type: 'choice', def: 'intercom', q: 'الباب بيفتح إزاي؟',
        help: 'الريلاي بيقفل لحظات زي ما تكون بتضغط زرار. المدة بتختلف حسب نوع الباب.',
        options: [
          { v: 'intercom', label: 'زرار فتح في الانتركم', help: 'الريلاي بيضغط زرار الانتركم ثانية واحدة. ده أسهل تركيب، والقفل والانتركم بيفضلوا زي ما هما.' },
          { v: 'lock', label: 'قفل كهربا مباشرة (12V)', help: 'الريلاي بيوصّل كهربا القفل 3 ثواني. القفل محتاج باور 12V خاص بيه.' }
        ]
      },
      Q_BUZZER,
      { id: 'exit', type: 'yesno', def: 'no', q: 'عايز زرار خروج من جوه؟', help: 'زرار بيتركب جوه جنب الباب، بتدوس عليه فالباب يفتح من غير كارت. مفيد لو مفيش انتركم.' },
      { id: 'door_sensor', type: 'yesno', def: 'no', q: 'عايز حساس يعرف الباب مفتوح ولا مقفول؟', help: 'على الموبايل هتعرف الباب مفتوح ولا مقفول، وتشوف في سجل الأحداث كل مرة اتفتح فيها.', when: (a, b) => b.wifi }
    ],
    build(ctx) {
      const a = ctx.ans, P = [], R = [];
      const card = a.access !== 'keypad', keys = a.access !== 'card';
      if (card) P.push(simple('rc522', 'rfid1', 'قارئ الكروت', pinOf => [{ type: 'rfid', id: 'rfid1', name: 'قارئ الكروت', ss: pinOf('SDA'), rst: pinOf('RST'), allowed: [] }]));
      if (keys) P.push(simple('keypad', 'keys1', 'الكيباد', pinOf => [{ type: 'keypad', id: 'keys1', name: 'الكيباد', rows: ['R1', 'R2', 'R3', 'R4'].map(pinOf), cols: ['C1', 'C2', 'C3', 'C4'].map(pinOf), codes: ['1234'] }]));
      P.push(relays(ctx, [{ id: 'lock1', name: a.open_type === 'lock' ? 'القفل' : 'فتح الباب', pulse: a.open_type === 'lock' ? 3000 : 1000 }]));
      const src = [card && 'rfid1', keys && 'keys1'].filter(Boolean);
      src.forEach(x => R.push([x, 'GRANTED', 'lock1', 'ON']));
      if (a.buzzer === 'yes') { P.push(buzzer(ctx)); src.forEach(x => R.push([x, 'GRANTED', 'buzzer1', 'BEEP:1'], [x, 'DENIED', 'buzzer1', 'BEEP:4'])); }
      if (a.exit === 'yes') { P.push(simple('exit_btn', 'exit1', 'زرار الخروج', pinOf => [{ type: 'button', id: 'exit1', name: 'زرار الخروج', pin: pinOf('NO'), pullup: true }])); R.push(['exit1', 'PRESS', 'lock1', 'ON']); }
      if (a.door_sensor === 'yes') P.push(simple('reed', 'door1', 'حساس الباب', pinOf => [{ type: 'door', id: 'door1', name: 'الباب', pin: pinOf('W1'), pullup: true }]));
      return { parts: P, rules: R };
    }
  },

  lights: {
    name: 'تحكم في النور والأجهزة', icon: '💡',
    desc: 'تشغّل وتطفي من 1 لـ 4 حاجات (نور، سخان، مروحة) من الموبايل أو من مفاتيح الحيطة. زي كنترولر S.Garage بالظبط.',
    questions: [
      {
        id: 'count', type: 'choice', def: '1', q: 'هتتحكم في كام حاجة؟', help: 'كل حاجة ليها ريلاي. ولو اخترت 3 أو 4، هنستخدم موديول 4 ريلاي.',
        options: [{ v: '1', label: 'حاجة واحدة' }, { v: '2', label: 'حاجتين' }, { v: '3', label: '3 حاجات' }, { v: '4', label: '4 حاجات' }]
      },
      {
        id: 'wall', type: 'choice', def: 'none', q: 'عايز تتحكم من الحيطة كمان؟',
        help: 'عشان لو النت فصل أو الموبايل مش معاك، تقدر برضه تشغّل وتطفي من الحيطة.',
        options: [
          { v: 'none', label: 'لأ، الموبايل كفاية' },
          { v: 'button', label: 'زرار ضغط لكل حاجة', help: 'ضغطة بتشغّل وضغطة بتطفي.' },
          { v: 'switch', label: 'مفتاح الحيطة القديم', help: 'أي تقليبة بتعكس الحالة. خطر: لازم تفصل منه كهربا الـ 220 خالص.' }
        ]
      },
      Object.assign({}, Q_BUZZER, { def: 'no', help: 'بيصفّر لما تشغّل أو تطفي من الموبايل، فتعرف إن الأمر وصل. وتقدر تشغّله لوحده من الأبلكيشن كإنذار. زي البازر اللي في كنترولر S.Garage.' })
    ],
    build(ctx) {
      const a = ctx.ans, n = +a.count, P = [], R = [];
      const names = ['النور 1', 'النور 2', 'النور 3', 'النور 4'];
      const list = Array.from({ length: n }, (_, i) => ({ id: 'light' + (i + 1), name: names[i] }));
      P.push(relays(ctx, list));
      if (a.wall !== 'none') list.forEach((r, i) => {
        const id = (a.wall === 'switch' ? 'sw' : 'btn') + (i + 1);
        const pid = a.wall === 'switch' ? 'wall_switch' : 'button';
        P.push(simple(pid, id, (a.wall === 'switch' ? 'مفتاح ' : 'زرار ') + r.name, pinOf => [{ type: a.wall === 'switch' ? 'switch' : 'button', id, name: (a.wall === 'switch' ? 'مفتاح ' : 'زرار ') + r.name, pin: pinOf(PARTS[pid].pins[0].n), pullup: true }]));
        R.push([id, a.wall === 'switch' ? '*' : 'PRESS', r.id, 'TOGGLE']);
      });
      if (a.buzzer === 'yes') { P.push(buzzer(ctx)); list.forEach(r => R.push([r.id, '*', 'buzzer1', 'BEEP:1'])); }
      return { parts: P, rules: R };
    }
  },

  motion: {
    name: 'نور يشتغل بالحركة', icon: '🚶',
    desc: 'أول ما حد يعدّي النور يشتغل، ويطفي لوحده بعد ما الحركة تخلص. مناسب للسلم والطرقة والجراج.',
    questions: [{
      id: 'timeout', type: 'choice', def: '60', q: 'النور يفضل شغال قد إيه بعد آخر حركة؟', help: 'كل ما حد يتحرك العداد يبدأ من الأول.',
      options: [{ v: '30', label: '30 ثانية' }, { v: '60', label: 'دقيقة' }, { v: '180', label: '3 دقايق' }, { v: '600', label: '10 دقايق' }]
    }],
    build(ctx) {
      return {
        parts: [simple('pir', 'pir1', 'حساس الحركة', pinOf => [{ type: 'pir', id: 'pir1', name: 'حساس الحركة', pin: pinOf('OUT'), timeout: +ctx.ans.timeout }]),
          relays(ctx, [{ id: 'light1', name: 'النور' }])],
        rules: [['pir1', 'ON', 'light1', 'ON'], ['pir1', 'OFF', 'light1', 'OFF']]
      };
    }
  },

  gas: {
    name: 'إنذار تسريب غاز', icon: '🔥',
    desc: 'لو في تسريب غاز أو دخان في المطبخ البازر يصفّر، ويوصلك إشعار على الموبايل.',
    questions: [
      { id: 'gas_relay', type: 'yesno', def: 'no', q: 'عايز ريلاي يشغّل شفاط أو يقفل محبس الغاز؟', help: 'وقت التسريب الريلاي يشغّل الشفاط يطلّع الغاز بره، أو يقفل محبس غاز كهربا (Solenoid). ده بيزوّد الأمان كتير.' },
      { id: 'sens', type: 'choice', def: '40', q: 'الحساسية؟', help: 'الرقم ده نسبة قراءة الحساس اللي بعدها الإنذار يشتغل. ابدأ بالمتوسط، ولو صفّر من غير سبب زوّده.', options: [{ v: '30', label: 'عالية (30%)' }, { v: '40', label: 'متوسطة (40%)' }, { v: '55', label: 'قليلة (55%)' }] }
    ],
    build(ctx) {
      const a = ctx.ans, P = [], R = [];
      P.push(simple('mq2', 'gas1', 'حساس الغاز', pinOf => [{ type: 'gas', id: 'gas1', name: 'حساس الغاز', pin: pinOf('AO'), high: +a.sens, hyst: 5 }]));
      P.push(buzzer(ctx, 'alarm1', 'الإنذار')); R.push(['gas1', 'HIGH', 'alarm1', 'ALARM'], ['gas1', 'NORMAL', 'alarm1', 'OFF']);
      if (a.gas_relay === 'yes') { P.push(relays(ctx, [{ id: 'fan1', name: 'الشفاط / المحبس' }])); R.push(['gas1', 'HIGH', 'fan1', 'ON'], ['gas1', 'NORMAL', 'fan1', 'OFF']); }
      return { parts: P, rules: R };
    },
    needBuzzer: true
  },

  leak: {
    name: 'إنذار تسريب مياه', icon: '💧',
    desc: 'حساس على الأرض جنب الغسالة أو السخان، ولو في مياه بيصفّر ويبعتلك إشعار.',
    questions: [{ id: 'valve', type: 'yesno', def: 'no', q: 'عايز ريلاي يقفل محبس المياه؟', help: 'محبس مياه كهربا (Solenoid valve) بيقفل لوحده أول ما يحصل تسريب، فالمياه متغرقش الشقة وإنت بره.' }],
    build(ctx) {
      const P = [], R = [];
      P.push(simple('water', 'leak1', 'حساس المياه', pinOf => [{ type: 'water', id: 'leak1', name: 'حساس المياه', pin: pinOf('DO'), inverted: true }]));
      P.push(buzzer(ctx, 'alarm1', 'الإنذار')); R.push(['leak1', 'ON', 'alarm1', 'ALARM'], ['leak1', 'OFF', 'alarm1', 'OFF']);
      if (ctx.ans.valve === 'yes') { P.push(relays(ctx, [{ id: 'valve1', name: 'محبس المياه' }])); R.push(['leak1', 'ON', 'valve1', 'ON']); }
      return { parts: P, rules: R };
    },
    needBuzzer: true
  },

  climate: {
    name: 'مروحة / تكييف بالحرارة', icon: '🌡️',
    desc: 'يقيس الحرارة والرطوبة، ولما الجو يسخن يشغّل المروحة لوحده.',
    questions: [{ id: 'temp', type: 'choice', def: '30', q: 'المروحة تشتغل عند كام درجة؟', help: 'المروحة بتطفي لوحدها لما الحرارة تنزل درجة تحت الرقم ده.', options: [{ v: '27', label: '27°' }, { v: '30', label: '30°' }, { v: '33', label: '33°' }] }],
    build(ctx) {
      return {
        parts: [simple('dht22', 'dht1', 'حساس الحرارة', pinOf => [{ type: 'dht22', id: 'dht1', name: 'الحرارة', pin: pinOf('OUT'), high: +ctx.ans.temp, hyst: 1 }]),
          relays(ctx, [{ id: 'fan1', name: 'المروحة' }])],
        rules: [['dht1', 'HIGH', 'fan1', 'ON'], ['dht1', 'NORMAL', 'fan1', 'OFF']]
      };
    }
  },

  night: {
    name: 'نور يفتح بالليل', icon: '🌙',
    tips: ['وجّه الحساس للسما، بعيد عن النور اللي هيشغّله، وإلا هيفتكر إن الدنيا نهار.', 'عدّل حد الظلمة من صفحة الجهاز لو النور بيفتح بدري أو متأخر.'],
    desc: 'نور البلكونة أو الواجهة يشتغل لوحده لما الشمس تغيب، ويطفي الصبح.',
    questions: [],
    build(ctx) {
      return {
        parts: [simple('ldr', 'ldr1', 'حساس الضوء', pinOf => [{ type: 'ldr', id: 'ldr1', name: 'حساس الضوء', pin: pinOf('AO'), invert: true, low: 30, hyst: 8 }]),
          relays(ctx, [{ id: 'light1', name: 'النور الخارجي' }])],
        rules: [['ldr1', 'LOW', 'light1', 'ON'], ['ldr1', 'NORMAL', 'light1', 'OFF']]
      };
    }
  },

  tank: {
    name: 'موتور مياه أوتوماتيك', icon: '🛢️',
    tips: ['ثبّت الحساس في غطا الخزان من جوه، بعيد عن مكان نزول المية.', 'الحساس مش ضد المية؛ خليه فوق أعلى مستوى بـ 10 سم على الأقل.', 'ضيف تنبيه تليجرام لو الموتور اشتغل أكتر من ساعة (ممكن مشكلة في المية).'],
    desc: 'يقيس مستوى المياه في الخزان، فيشغّل الموتور لما يقرب يفضى ويطفيه لما يتملا.',
    questions: [{ id: 'depth', type: 'choice', def: '120', q: 'ارتفاع الخزان من الحساس لقاعه تقريباً؟', help: 'الموتور بيشتغل لما المياه تبعد عن الحساس 80% من الارتفاع، وبيطفي لما تقرب منه 20 سم.', options: [{ v: '80', label: '80 سم' }, { v: '120', label: '120 سم' }, { v: '180', label: '180 سم' }] }],
    build(ctx) {
      const d = +ctx.ans.depth;
      return {
        parts: [simple('hcsr04', 'tank1', 'حساس الخزان', pinOf => [{ type: 'ultrasonic', id: 'tank1', name: 'مستوى الخزان', trig: pinOf('TRIG'), echo: pinOf('ECHO'), high: Math.round(d * 0.8), low: 20 }]),
          relays(ctx, [{ id: 'pump1', name: 'الموتور' }])],
        rules: [['tank1', 'HIGH', 'pump1', 'ON'], ['tank1', 'LOW', 'pump1', 'OFF']]
      };
    }
  },

  rgb: {
    name: 'إضاءة ليد RGB ذكية', icon: '🌈',
    desc: 'شريط ليد بأي لون وتأثيرات قوس قزح، وبتتحكم فيه من الموبايل أو بزرار. ممكن كمان يشتغل لوحده في ميعاد.',
    questions: [
      { id: 'leds', type: 'choice', def: '60', q: 'طول الشريط؟', help: 'الشريط العادي فيه 60 ليدة في المتر. وكل ما الشريط يطول، محتاج باور أقوى.', options: [{ v: '30', label: 'نص متر (30 ليدة)' }, { v: '60', label: 'متر (60)' }, { v: '150', label: '2.5 متر (150)' }, { v: '300', label: '5 متر (300)' }] },
      { id: 'btn', type: 'yesno', def: 'yes', q: 'عايز زرار جنبه؟', help: 'ضغطة بتشغّل أو تطفي، وضغطتين بيقلب قوس قزح. مفيد لو الموبايل مش معاك.' }
    ],
    build(ctx) {
      const a = ctx.ans, P = [], R = [];
      P.push(simple('ws2812', 'strip1', 'شريط الليد', pinOf => [{ type: 'ws2812', id: 'strip1', name: 'شريط الليد', pin: pinOf('DIN'), count: +a.leds }]));
      if (a.btn === 'yes') { P.push(simple('button', 'btn1', 'الزرار', pinOf => [{ type: 'button', id: 'btn1', name: 'الزرار', pin: pinOf('S'), pullup: true }])); R.push(['btn1', 'PRESS', 'strip1', 'TOGGLE'], ['btn1', 'DOUBLE', 'strip1', 'RAINBOW']); }
      return { parts: P, rules: R };
    }
  },

  energy: {
    name: 'عداد استهلاك الكهربا', icon: '⚡',
    desc: 'تعرف البيت أو التكييف بيسحب كام واط، وصرفت كام كيلووات، على الموبايل. ولو الاستهلاك عدّى الحد يصفّر وينبهك. محتاج بوردة فيها واي فاي.',
    questions: [
      { id: 'limit', type: 'choice', def: '3000', q: 'ينبهك لو الاستهلاك عدّى كام؟', help: 'الحد ده عشان تعرف لو في جهاز نسيته شغال، أو لو الحمل هيوقّع السكينة.', options: [{ v: '2000', label: '2000 واط' }, { v: '3000', label: '3000 واط' }, { v: '5000', label: '5000 واط' }] },
      Object.assign({}, Q_BUZZER, { def: 'no', help: 'بيصفّر لو الاستهلاك عدّى الحد. ومن غيره هيوصلك إشعار على الموبايل وتليجرام بس.' })
    ],
    build(ctx) {
      const a = ctx.ans, P = [], R = [];
      P.push(simple('pzem', 'power1', 'عداد الكهربا', pinOf => [{ type: 'pzem', id: 'power1', name: 'عداد الكهربا', rx: pinOf('TX'), tx: pinOf('RX'), high: +a.limit, hyst: 200 }]));
      if (a.buzzer === 'yes') { P.push(buzzer(ctx, 'alarm1', 'الإنذار')); R.push(['power1', 'HIGH', 'alarm1', 'BEEP:6']); }
      return { parts: P, rules: R };
    }
  },

  ir: {
    name: 'ريموت IR: تكييف وتلفزيون ونور', icon: '📺',
    desc: 'أي ريموت قديم عندك يشغّل النور، والموبايل يشغّل التكييف أو التلفزيون، أو في ميعاد زي "شغّل التكييف 5 العصر". محتاج بوردة فيها واي فاي.',
    questions: [
      { id: 'ir_in', type: 'yesno', def: 'yes', q: 'عايز ريموت يتحكم في الريلاي (النور)؟', help: 'مستقبل صغير بيقرا أي ريموت، وكل زرار تقدر تربطه بأمر. يعني الريموت القديم يبقى ريموت للنور.' },
      { id: 'ir_out', type: 'yesno', def: 'yes', q: 'عايز تبعت أوامر للتكييف أو التلفزيون؟', help: 'ليد IR بيبعت أوامر زي الريموت بالظبط. بتتعلّم كود الزرار الأول بالمستقبل، وبعدين تبعته من الموبايل أو في ميعاد.' }
    ],
    build(ctx) {
      const a = ctx.ans, P = [];
      if (a.ir_in === 'yes') P.push(simple('ir_rx', 'ir1', 'مستقبل الريموت', pinOf => [{ type: 'ir_rx', id: 'ir1', name: 'الريموت', pin: pinOf('OUT') }]));
      if (a.ir_out === 'yes') P.push(simple('ir_tx', 'irtx1', 'مرسل IR', pinOf => [{ type: 'ir_tx', id: 'irtx1', name: 'التكييف / التلفزيون', pin: pinOf('SIG') }]));
      P.push(relays(ctx, [{ id: 'light1', name: 'النور' }]));
      return { parts: P, rules: [] };
    }
  },

  window: {
    name: 'شباك / ستارة بموتور سيرفو', icon: '🪟',
    desc: 'سيرفو بيفتح ويقفل شباك صغير أو ترباس أو فتحة تهوية، بزرار أو من الموبايل أو في ميعاد.',
    questions: [
      { id: 'angle', type: 'choice', def: '90', q: 'يفتح لحد كام درجة؟', help: 'الزاوية اللي السيرفو بيلف لها وهو بيفتح. وبيرجع لصفر وهو بيقفل.', options: [{ v: '90', label: '90°' }, { v: '120', label: '120°' }, { v: '180', label: '180°' }] },
      { id: 'btn', type: 'yesno', def: 'yes', q: 'عايز زرار فتح وقفل؟', help: 'ضغطة بتفتح وضغطة بتقفل، من غير موبايل.' }
    ],
    build(ctx) {
      const a = ctx.ans, P = [], R = [];
      P.push(simple('servo', 'servo1', 'السيرفو', pinOf => [{ type: 'servo', id: 'servo1', name: 'الشباك', pin: pinOf('SIG'), open: +a.angle, close: 0 }]));
      if (a.btn === 'yes') { P.push(simple('button', 'btn1', 'الزرار', pinOf => [{ type: 'button', id: 'btn1', name: 'الزرار', pin: pinOf('S'), pullup: true }])); R.push(['btn1', 'PRESS', 'servo1', 'TOGGLE']); }
      return { parts: P, rules: R };
    }
  },

  doorkit: {
    name: 'بوابة الباب الكاملة (DoorKit)', icon: '🔐',
    desc: 'كروت، وأكواد أرقام، وموبايلات NFC، ومستخدمين وأدمن، وبوت تليجرام. الريلاي بيتوصل على زرار الفتح في الانتركم من غير ما تقطع أي سلك. اتجربت على بوردة حقيقية.',
    boards: ['nodemcu', 'd1mini', 'd1r2'],
    fixedAns: { relay_type: 'low', reset: 'yes', buzzer: 'yes', buzzer_type: 'npn' },
    fixPins: {
      rc522: { SDA: 'D8', SCK: 'D5', MOSI: 'D7', MISO: 'D6', RST: 'D3' },
      relay1: { IN: 'D1' }, buzzer_npn: { SIG: 'D0' }, reset_btn: { '1': 'D4' }
    },
    tips: [
      'الريلاي بيتوصل COM و NO على التوازي مع طرفين زرار الفتح في الانتركم. متقطعش أي سلك، الانتركم هيفضل شغال عادي.',
      'الريلاي Active-LOW على 5V، والسوفت بيشغّله Open-drain عشان رجل البوردة 3.3 فولت بس.',
      'الباور HLK-5M05 أو HLK-PM01 على VIN، ومعاه مكثف 1000µF + مكثف 100nF على الـ 5V، وتوزيع 5V و GND بوصلتين Wago.',
      'أول تشغيل: نقطة واي فاي DoorKit-XXXX باسورد 12345678، والصفحة 192.168.4.1، والدخول admin / admin1234. غيّرهم على طول.'
    ],
    questions: [{
      id: 'reader_at', type: 'choice', def: 'near', q: 'القارئ هيتركب فين؟',
      help: 'القارئ RC522 بيشتغل على 3.3 فولت وإشاراته سريعة، فالسلك الطويل بيبوّظ القراءة. اختار على حسب المسافة بين البوردة والقارئ.',
      options: [
        { v: 'near', label: 'جنب البوردة (في نفس العلبة)', help: 'الأسهل: القارئ ملزوق في وش العلبة، والبوردة وراه. أسلاك جمبر قصيرة.' },
        { v: 'cable', label: 'بعيد لحد متر بكابل شبكة Cat5e', help: 'البوردة جوه والقارئ برا الباب. كل لون في الكابل له رجل محددة، ومكثفين صغيرين عند القارئ، والسوفت بيقرا أبطأ شوية عشان طول السلك.' },
        { v: 'far', label: 'بعيد أكتر من متر (بوردة صغيرة جنب القارئ)', help: 'بوردة D1 mini جنب القارئ بتبعت للبوردة الأساسية من غير سلك (ESP-NOW)، حتى لو الراوتر فاصل. الكروت والأكواد والموبايلات NFC كلها شغالة.' }
      ]
    }],
    build(ctx) {
      const at = ctx.ans.reader_at, P = [];
      if (at !== 'far') {
        const r = simple('rc522', 'rfid1', at === 'cable' ? 'القارئ (بكابل Cat5e)' : 'قارئ الكروت', () => []);
        if (at === 'cable') r.colors = {
          SCK: ['#f57c00', 'برتقاني'], GND: ['#ffd8a8', 'أبيض-برتقاني'], MISO: ['#2e7d32', 'أخضر'], MOSI: ['#1565c0', 'أزرق'],
          '3.3V': ['#a5c8f0', 'أبيض-أزرق'], SDA: ['#6d4c41', 'بني'], RST: ['#e0d2c8', 'أبيض-بني']
        };
        P.push(r);
      }
      P.push({ pid: 'relay1', key: 'relays', label: 'ريلاي فتح الباب', comps: () => [] });
      P.push({ pid: 'buzzer_npn', key: 'buzzer1', label: 'البازر', comps: () => [] });
      return { parts: P, rules: [] };
    },
    unit2: a => a.reader_at === 'far' ? { project: 'doorkit_reader', board: 'd1mini' } : null,
    extraBom(a) {
      const x = [{ name: 'مكثف 100nF (سيراميك 104) جنب مكثف الـ 1000µF', shop: 'Ceramic capacitor 100nF 104', qty: 1 }];
      if (a.reader_at === 'cable') x.push({ name: 'كابل شبكة Cat5e (متر أو أقل)', shop: 'Cat5e UTP cable 1m', qty: 1 },
        { name: 'مكثف 10µF + مكثف 100nF عند القارئ (بين 3.3V و GND)', shop: '10uF electrolytic + 100nF ceramic', qty: 'واحد من كل نوع' });
      if (a.reader_at === 'far') x.push({ name: 'وحدة القارئ: شوف تبويب "وحدة القارئ" فوق', shop: 'Wemos D1 mini + RC522', qty: '—' });
      x.push({ name: 'وصلة Wago لتوزيع 5V و GND', shop: 'Wago 221-413', qty: 2 });
      return x;
    },
    extraSteps(a) {
      const st = [{ key: null, title: 'الريلاي على الانتركم', lines: ['طرف <b>COM</b> وطرف <b>NO</b> بتوع الريلاي بيتوصلوا على التوازي مع طرفين زرار الفتح في سماعة الانتركم.', 'متقطعش أي سلك: الريلاي بيضغط الزرار بداله ثانية واحدة (المدة بتتغير من الإعدادات).'], notes: ['لو الانتركم شغال على 220 فولت، خلي فني يوصّله.'] }];
      if (a.reader_at === 'cable') st.push({ key: null, title: 'كابل الشبكة (Cat5e) للقارئ', lines: [
        `<div class="cat5">${[['#f57c00', 'برتقاني', 'SCK ← D5'], ['#ffd8a8', 'أبيض-برتقاني', 'GND'], ['#2e7d32', 'أخضر', 'MISO ← D6'], ['#e8f5e9', 'أبيض-أخضر', 'GND'], ['#1565c0', 'أزرق', 'MOSI ← D7'], ['#a5c8f0', 'أبيض-أزرق', '3.3V ← 3V3'], ['#6d4c41', 'بني', 'SDA ← D8'], ['#e0d2c8', 'أبيض-بني', 'RST ← D3']].map(([c, n, p]) => `<i style="background:${c}"></i><b>${n}</b><span dir="ltr">${p}</span>`).join('')}</div>`,
        'كل سلك إشارة ماشي مع أرضي أو 3.3V في نفس الزوج، وده بيقلل التشويش.',
        'عند القارئ: مكثف <b>10µF</b> (الرجل الطويلة على 3.3V) ومكثف <b>100nF</b>، الاتنين بين 3.3V و GND وقريبين من رجول القارئ.',
        'رجل IRQ في القارئ بتفضل فاضية.'
      ], notes: ['متطولش أكتر من متر. لو محتاج أكتر، اختار "بعيد أكتر من متر".'] });
      return st;
    },
    firmware(a) {
      const cable = a.reader_at === 'cable', far = a.reader_at === 'far';
      return {
        title: 'السوفت: SmartNode Gate (DoorKit)', src: 'gate',
        intro: 'البوابة ليها سوفت خاص بيها (مش ملف إعدادات SmartNode): الكروت والأكواد والموبايلات والمستخدمين وتليجرام كلهم جوه البوردة، ومعاهم صفحة ويب وتحديث من الواي فاي (OTA).' + (cable ? ' النسخة دي بتقرا القارئ بسرعة أبطأ عشان كابل المتر.' : ''),
        manifest: cable ? 'manifest-gate-cable.json' : 'manifest-gate.json',
        steps: [
          'بعد الحرق، البوردة هتصفّر 3 صفارات قصيرة.',
          'من الموبايل اتصل بالواي فاي <b dir="ltr">DoorKit-XXXX</b> (الباسورد <b dir="ltr">12345678</b>)، وافتح <b dir="ltr">192.168.4.1</b>.',
          'ادخل بـ <b dir="ltr">admin</b> و <b dir="ltr">admin1234</b>، وغيّرهم من "المستخدمين".',
          'الإعدادات ← واي فاي البيت. بعدها البوردة هتبقى على <b dir="ltr">doorkit.local</b> أو على العنوان اللي هيظهر في الحالة.',
          'الكروت ← اكتب الاسم ودوس "سجّل بالقارئ" وقرّب الكارت. ونفس الكلام للأكواد والموبايلات.',
          far ? 'الإعدادات ← القارئ البعيد ← "اربط قارئ جديد"، وبعدها في خلال دقيقة شغّل وحدة القارئ (تبويب "وحدة القارئ" فوق).' : null,
          'عشان تتحكم من أبلكيشن بيتي من أي مكان: الإعدادات ← أبلكيشن بيتي (MQTT) ← نفس بيانات السيرفر اللي في الأبلكيشن.',
          'بوت تليجرام: الإعدادات ← بوت تليجرام ← حط التوكن من BotFather.'
        ].filter(Boolean),
        note: 'زرار الريسيت (D4): ضغطة 5 ثواني بترجّع الأدمن admin/admin1234 وباسورد الواي فاي، وضغطة 10 ثواني بتمسح كل حاجة.'
      };
    }
  },

  doorkit_reader: {
    name: 'وحدة القارئ البعيد', icon: '📡', hidden: true,
    desc: 'بوردة D1 mini جنب الباب عليها القارئ والبازر، بتبعت للبوردة الأساسية من غير سلك.',
    boards: ['d1mini'],
    fixedAns: { relay_type: 'low', reset: 'no', buzzer: 'yes', buzzer_type: 'npn' },
    fixPins: { rc522: { SDA: 'D8', SCK: 'D5', MOSI: 'D7', MISO: 'D6', RST: 'D3' }, buzzer_npn: { SIG: 'D0' }, reset_btn: { '1': 'D2' } },
    questions: [],
    build() {
      return { parts: [simple('rc522', 'rfid1', 'قارئ الكروت', () => []), { pid: 'buzzer_npn', key: 'buzzer1', label: 'البازر', comps: () => [] },
        { pid: 'reset_btn', key: 'pair1', label: 'زرار الربط (اختياري)', comps: () => [] }], rules: [] };
    },
    extraBom: () => [{ name: 'مكثف 100nF جنب مكثف الـ 1000µF', shop: 'Ceramic capacitor 100nF 104', qty: 1 }],
    extraSteps: () => [{ key: null, title: 'الربط بالبوردة الأساسية', lines: ['من صفحة البوابة: الإعدادات ← القارئ البعيد ← "اربط قارئ جديد".', 'في خلال دقيقة: شغّل وحدة القارئ. هتصفّر 5 صفارات قصيرة لما تترِبط.', 'زرار الربط: ضغطة قصيرة بتدوّر على البوردة الأساسية تاني، وضغطة 5 ثواني بتنسى الربط.'], notes: ['3 صفارات طويلة = البوردة الأساسية مش بترد. قرّبهم من بعض أو شوف الكهربا.'] }],
    firmware: () => ({
      title: 'السوفت: SmartNode Gate Reader', src: 'gate_reader', manifest: 'manifest-gate-reader.json',
      intro: 'وحدة القارئ مش بتقرر حاجة: بتقرا الكارت أو الموبايل، وتبعت للبوردة الأساسية تقرر وتفتح. كل رسالة موقّعة بمفتاح خاص، ومحدش يقدر يسجّل رسالة ويعيدها.',
      steps: ['احرق السوفت ده على الـ D1 mini.', 'من صفحة البوابة: الإعدادات ← القارئ البعيد ← "اربط قارئ جديد".', 'شغّل وحدة القارئ في خلال دقيقة. هتصفّر 5 صفارات لما تترِبط، وهتلاقيها "🟢 متصل" في الصفحة.', 'قرّب كارت متسجل: لازم تسمع صفارتين والباب يفتح.'],
      note: 'الوحدتين لازم يكونوا في مدى بعض (ESP-NOW بيوصل لعشرات الأمتار من غير حيطان). لو فيه حيطان تقيلة، حط الوحدة الأساسية أقرب.'
    })
  },

  // =========================================================== مشاريع بسوفت جاهز من مشاريع مفتوحة مشهورة
  wled: {
    group: 'ext', name: 'شريط ليد بتأثيرات (WLED)', icon: '🌈',
    desc: 'أشهر سوفت لشرايط الليد: أكتر من 100 تأثير، ومزامنة مع الموسيقى، ومواعيد. بيظهر في أبلكيشن بيتي و Home Assistant.',
    boards: ['esp32', 'esp32_38', 'nodemcu', 'd1mini', 'd1r2'],
    fixedAns: { relay_type: 'low', reset: 'no', buzzer: 'no' },
    tips: ['كل متر فيه 60 ليدة بيسحب لحد 3.6 أمبير على الأبيض الكامل. احسب الباور كويس، أو قلّل أقصى سطوع من WLED.', 'لو الشريط أطول من 2 متر، وصّل الكهربا من الناحيتين.', 'مقاومة 330Ω على سلك الإشارة ومكثف 1000µF على الباور بيحموا أول ليدة.'],
    questions: [{ id: 'leds', type: 'choice', def: '60', q: 'الشريط فيه كام ليدة؟', help: 'عشان المصمم يحسب الباور. تقدر تغيّره بعدين من صفحة WLED.', options: [{ v: '30', label: '30 (نص متر)' }, { v: '60', label: '60 (متر)' }, { v: '150', label: '150 (5 متر 30 ليدة/متر)' }, { v: '300', label: '300 (5 متر 60 ليدة/متر)' }] }],
    build(ctx) { return { parts: [simple('ws2812', 'strip1', 'شريط الليد', () => [])], rules: [] }; },
    extraBom: a => [{ name: `باور 5V ${Math.max(2, Math.ceil(+a.leds * 0.06 * 0.7))}A (على قد ${a.leds} ليدة)`, shop: '5V power supply for WS2812B', qty: 1 }],
    firmware: (a, plan) => ({
      external: true, url: 'https://install.wled.me', src: 'https://github.com/wled/WLED',
      title: 'السوفت: WLED', intro: 'WLED ليه صفحة حرق خاصة بيه من المتصفح. احرق منها، وبعدين اظبطه على الرجل اللي في التوصيل.',
      steps: [
        'افتح صفحة حرق WLED من الزرار، ووصّل البوردة، واختار آخر إصدار، ودوس Install.',
        'من الموبايل اتصل بالواي فاي <b dir="ltr">WLED-AP</b> (الباسورد <b dir="ltr">wled1234</b>)، وهتفتح صفحته.',
        'WiFi Setup: اختار شبكة البيت.',
        `Config ← LED Preferences: رقم الرجل (GPIO) <b dir="ltr">${plan ? (plan.board.gpio[(plan.parts[0] || { map: {} }).map.DIN] ?? '?') : '?'}</b>، وعدد الليدات ${a.leds}.`,
        'Config ← Sync Interfaces ← MQTT: نفس سيرفر أبلكيشن بيتي، و Device Topic زي <b dir="ltr">wled/salon</b>. هيظهر في الأجهزة لوحده.',
        'Home Assistant بيلاقي WLED لوحده من غير أي إعدادات (WLED integration).'
      ]
    })
  },

  espresense: {
    group: 'ext', name: 'مين في أنهي أوضة (ESPresense)', icon: '📍',
    desc: 'بوردة ESP32 في كل أوضة بتعرف الموبايل أو الساعة بتوعك فين بالبلوتوث، فالنور والتكييف يشتغلوا لما تدخل الأوضة.',
    boards: ['esp32', 'esp32_38'],
    fixedAns: { relay_type: 'low', reset: 'no', buzzer: 'no' },
    tips: ['حط بوردة في كل أوضة، في مكان عالي بعيد عن المعادن.', 'الموبايل لازم يكون فيه أبلكيشن بيعلن عن نفسه بالبلوتوث (زي Home Assistant Companion)، أو استخدم ساعة أو سوار بلوتوث.'],
    questions: [],
    build() { return { parts: [], rules: [] }; },
    extraBom: () => [{ name: 'بوردة ESP32 لكل أوضة + شاحن موبايل قديم', shop: 'ESP32 DevKit + 5V USB charger', qty: 'واحدة لكل أوضة' }],
    firmware: () => ({
      external: true, url: 'https://espresense.com/install', src: 'https://github.com/ESPresense/ESPresense',
      title: 'السوفت: ESPresense', intro: 'البوردة لوحدها من غير أي قطع: بتسمع البلوتوث وتبعت على MQTT مين قريب منها.',
      steps: ['احرق من صفحة ESPresense.', 'اتصل بالواي فاي اللي البوردة هتعمله، واكتب شبكة البيت.', 'من صفحتها: اسم الأوضة (Room)، ونفس سيرفر MQTT بتاع بيتي.', 'في Home Assistant: استخدم "MQTT Room" أو ESPresense Companion عشان تشوف كل واحد فين، وتعمل أوامر "لما يدخل الأوضة".']
    })
  },

  meter: {
    group: 'ext', name: 'قراية عداد المية أو الغاز أو الكهربا بالكاميرا', icon: '📷',
    desc: 'كاميرا ESP32-CAM فوق العداد القديم بتقراه بالذكاء الاصطناعي كل كام دقيقة، وتبعت الرقم للأبلكيشن و Home Assistant. (AI-on-the-edge)',
    boards: ['esp32cam'],
    fixedAns: { relay_type: 'low', reset: 'no', buzzer: 'no' },
    tips: ['ثبّت الكاميرا ثابتة تمامًا فوق العداد. أي حركة بتبوّظ القراية.', 'الفلاش LED بيخليها تقرا بالليل.', 'فيه علب جاهزة للطباعة 3D مخصوص للعدادات.'],
    questions: [],
    build() { return { parts: [], rules: [] }; },
    extraBom: () => [
      { name: 'موديول ESP32-CAM-MB (للحرق من USB)', shop: 'ESP32-CAM-MB USB programmer', qty: 1 },
      { name: 'كارت microSD صغير (FAT32)', shop: 'microSD card small', qty: 1 },
      { name: 'شاحن 5V 1A + كابل', shop: '5V 1A USB charger', qty: 1 },
      { name: 'علبة تثبيت على العداد (طباعة 3D أو علبة صغيرة)', shop: 'ESP32-CAM meter mount', qty: 1 }
    ],
    firmware: () => ({
      external: true, url: 'https://jomjol.github.io/AI-on-the-edge-device/', src: 'https://github.com/jomjol/AI-on-the-edge-device',
      title: 'السوفت: AI on the Edge Device', intro: 'مشروع مفتوح بيشغّل شبكة ذكاء اصطناعي صغيرة جوه الـ ESP32-CAM نفسها، من غير سيرفر ومن غير نت.',
      steps: ['احرق من صفحة المشروع (Web Installer).', 'نزّل ملف remote-setup من صفحة الإصدارات على GitHub، وحطه على كارت الميموري زي ما الشرح بيقول.', 'افتح صفحة البوردة: حدد مكان الأرقام والعقارب في صورة العداد (ROI).', 'MQTT: نفس سيرفر بيتي، و Home Assistant بيلاقي القراية لوحده.']
    })
  },

  // =========================================================== أدلة: أنظمة وأجهزة جاهزة تتربط ببيتي
  g_server: {
    group: 'guide', guide: true, name: 'سيرفر البيت الكامل (كل حاجة بأمر واحد)', icon: '🖥️',
    desc: 'جهاز واحد في البيت عليه Home Assistant وسيرفر MQTT و Zigbee والكاميرات و ESPresense وأبلكيشنات الصور والأفلام والباسوردات والمصروف، وصفحة بداية لكل ده.',
    need: ['Mini PC (Intel N100، 16 جيجا رام، SSD) أو Raspberry Pi 5 بـ 8 جيجا', 'Ubuntu Server أو Raspberry Pi OS 64-bit', 'اختياري: دونجل Zigbee، كاميرات RTSP، Google Coral، هارد كبير'],
    steps: ['خلي الراوتر يدي الجهاز IP ثابت.', 'افتح Terminal على الجهاز واكتب: <code dir="ltr" style="user-select:all">curl -fsSL https://raw.githubusercontent.com/Raptark/SmartNode/main/server/install.sh | sudo bash</code>', 'جاوب على الأسئلة (Enter = نعم لكل حاجة). السكريبت بيركّب كل حاجة ويعمل الباسوردات.', 'في الآخر هيطبعلك بيانات MQTT: اكتبها في أجهزة SmartNode والبوابة وأبلكيشن بيتي.', 'افتح http://IP-السيرفر: صفحة فيها كل الأبلكيشنات.', 'في Home Assistant: أضف MQTT (السيرفر 127.0.0.1)، والأجهزة هتظهر لوحدها. ومن Helpers اكتب "SmartNode" عشان تفعّل الإشعارات وقفل المحبس ونور بره.'],
    links: [['الشرح الكامل والملفات', 'https://github.com/Raptark/SmartNode/tree/main/server'], ['Home Assistant', 'https://www.home-assistant.io/'], ['awesome-selfhosted', 'https://github.com/awesome-selfhosted/awesome-selfhosted']],
    warn: 'المستوى الكامل تقيل: Frigate و Immich محتاجين جهاز قوي. على Raspberry Pi شغّل الأساسي والأبلكيشنات الخفيفة الأول.'
  },
  g_tuya: {
    group: 'guide', guide: true, name: 'حوّل أي جهاز Tuya لجهاز بيتي (OpenBeken)', icon: '🔄',
    desc: 'البريزة والمفتاح واللمبة الـ Tuya الرخيصة اللي في السوق: تغيّر السوفت بتاعها فتشتغل على سيرفرك من غير سحابة الشركة.',
    need: ['الجهاز نفسه (بريزة، مفتاح، لمبة...)', 'محوّل USB-TTL 3.3V (CH340 أو CP2102)', 'كمبيوتر ويندوز', 'أحيانًا: كاوية لحام صغيرة'],
    steps: ['افتح الجهاز وشوف الموديول: لو مكتوب عليه CB2S أو CB3S أو WB2S أو WB3S يبقى شريحة BK7231 (اشتغل بـ OpenBeken). لو ESP يبقى Tasmota أسهل.', 'نزّل BK7231 GUI Flash Tool، ووصّل TX و RX و GND و 3.3V من المحوّل للموديول.', 'اعمل نسخة احتياطية الأول، وبعدين احرق OpenBeken.', 'اتصل بالواي فاي اللي الجهاز هيعمله، وافتح 192.168.4.1، واكتب شبكة البيت.', 'Config ← MQTT: نفس سيرفر بيتي. خلي اسم الجهاز يبدأ بـ obk عشان يظهر في الأبلكيشن لوحده.', 'Home Assistant: فعّل Home Assistant Discovery من صفحة الجهاز.'],
    links: [['OpenBeken على GitHub', 'https://github.com/openshwprojects/OpenBK7231T_App'], ['أداة الحرق BK7231 GUI Flash Tool', 'https://github.com/openshwprojects/BK7231GUIFlashTool'], ['لستة الأجهزة المدعومة', 'https://openbekeniot.github.io/webapp/devicesList.html']],
    warn: 'افصل الجهاز من الكهربا 220 خالص قبل ما تفتحه، والحرق بيتعمل من المحوّل بس.'
  },
  g_tasmota: {
    group: 'guide', guide: true, name: 'أجهزة Sonoff و Shelly وأي جهاز ESP (Tasmota)', icon: '🔁',
    desc: 'أي جهاز ذكي جواه شريحة ESP8266 أو ESP32 تقدر تحط عليه Tasmota، ويظهر في أبلكيشن بيتي لوحده.',
    need: ['الجهاز (Sonoff Basic، Shelly...)', 'محوّل USB-TTL 3.3V، أو كابل USB لو البوردة فيها USB', 'Chrome أو Edge'],
    steps: ['افتح صفحة حرق Tasmota من المتصفح، ووصّل الجهاز (GPIO0 على GND وقت التوصيل لو مفيهوش زرار).', 'احرق Tasmota، واتصل بالواي فاي tasmota-xxxx، واكتب شبكة البيت.', 'Configuration ← MQTT: نفس سيرفر بيتي.', 'Console: اكتب SetOption19 0 عشان يعلن نفسه، وهيظهر في أبلكيشن بيتي و Home Assistant.'],
    links: [['صفحة حرق Tasmota', 'https://tasmota.github.io/install/'], ['Tasmota على GitHub', 'https://github.com/arendst/Tasmota'], ['قوالب الأجهزة', 'https://templates.blakadder.com/']]
  },
  g_zigbee: {
    group: 'guide', guide: true, name: 'حساسات ومفاتيح Zigbee (Zigbee2MQTT)', icon: '🐝',
    desc: 'حساسات صغيرة ببطارية تعيش سنة أو أكتر: باب، وحركة، وحرارة، وتسريب مياه، ومفاتيح ولمبات. بتظهر في أبلكيشن بيتي و Home Assistant.',
    need: ['دونجل Zigbee USB (Sonoff ZBDongle-E أو ZBDongle-P، أو SLZB-06)', 'جهاز شغال على طول: كمبيوتر قديم أو Raspberry Pi أو جهاز Home Assistant', 'حساسات Zigbee (Aqara، Sonoff، Tuya Zigbee...)'],
    steps: ['ركّب Zigbee2MQTT (أو إضافة Zigbee2MQTT جوه Home Assistant).', 'في إعداداته: نفس سيرفر MQTT بتاع بيتي، والتوبيك zigbee2mqtt.', 'دوس "Permit join" وقرّب الحساس واضغط زرار الربط بتاعه.', 'أبلكيشن بيتي بيقرا لستة الأجهزة لوحده (الإعدادات ← أجهزة من مشاريع تانية ← توبيك Zigbee2MQTT).'],
    links: [['Zigbee2MQTT', 'https://www.zigbee2mqtt.io/'], ['الأجهزة المدعومة', 'https://www.zigbee2mqtt.io/supported-devices/'], ['على GitHub', 'https://github.com/Koenkk/zigbee2mqtt']]
  },
  g_ha: {
    group: 'guide', guide: true, name: 'Home Assistant: عقل البيت كله', icon: '🏠',
    desc: 'أشهر نظام بيت ذكي مفتوح. كل أجهزة SmartNode والبوابات وأجهزة Tasmota و WLED و Zigbee بتظهر فيه لوحدها، وتعمل بيهم أوامر ولوحات وفويس.',
    need: ['جهاز شغال على طول: Raspberry Pi 4/5، أو كمبيوتر صغير (Mini PC)، أو جهاز Home Assistant Green', 'كارت ميموري أو SSD'],
    steps: ['نزّل Home Assistant OS على الجهاز من صفحة التركيب، وشغّله على شبكة البيت.', 'من المتصفح: homeassistant.local:8123، واعمل حساب.', 'الإعدادات ← الأجهزة والخدمات ← أضف MQTT: نفس سيرفر بيتي واليوزر والباسورد.', 'أجهزة SmartNode هتظهر لوحدها باسمها (MQTT Discovery). ولو جهاز ماظهرش: أبلكيشن بيتي ← الإعدادات ← Home Assistant ← "خلّي كل الأجهزة تعلن نفسها تاني".', 'نزّل أبلكيشن Home Assistant على الموبايل للوحات والإشعارات.'],
    links: [['تركيب Home Assistant', 'https://www.home-assistant.io/installation/'], ['MQTT في Home Assistant', 'https://www.home-assistant.io/integrations/mqtt/'], ['على GitHub', 'https://github.com/home-assistant/core']]
  },
  g_cameras: {
    group: 'guide', guide: true, name: 'كاميرات مراقبة بذكاء اصطناعي (Frigate)', icon: '🎥',
    desc: 'بيسجّل كاميرات البيت ويعرف إذا كان اللي قدامها شخص ولا عربية ولا قطة، وينبّهك. كله جوه البيت من غير سحابة.',
    need: ['كاميرات IP بتدعم RTSP', 'كمبيوتر شغال على طول (والأحسن معاه Google Coral أو كارت شاشة)', 'هارد للتسجيل'],
    steps: ['ركّب Frigate (Docker أو إضافة Home Assistant).', 'ضيف الكاميرات بلينك RTSP بتاعها.', 'في إعداداته: نفس سيرفر MQTT، فالأحداث توصل لأبلكيشن بيتي و Home Assistant.', 'اعمل أمر: "شخص قدام الباب بالليل" ← شغّل النور الخارجي من SmartNode.'],
    links: [['Frigate', 'https://frigate.video/'], ['الشرح', 'https://docs.frigate.video/'], ['على GitHub', 'https://github.com/blakeblackshear/frigate']]
  },
  g_ntfy: {
    group: 'guide', guide: true, name: 'إشعارات الموبايل وهو مقفول (ntfy)', icon: '🔔',
    desc: 'تطبيق مجاني بيوصلك إنذارات الغاز والتسريب والدخان والكارت المرفوض حتى والموبايل نايم.',
    need: ['تطبيق ntfy على الموبايل (مجاني)'],
    steps: ['نزّل ntfy على الموبايل، ودوس + واكتب اسم قناة صعب، زي sn-k8f2m9x4qp.', 'أبلكيشن بيتي ← الإعدادات ← إشعارات وهو مقفول ← نفس الاسم ← "ابعته لكل الأجهزة".', 'أو من صفحة الجهاز نفسه: الإعدادات ← ntfy topic.', 'جرّب: قرّب ولاعة من حساس الغاز أو كارت مش متسجل للقارئ.'],
    links: [['ntfy', 'https://ntfy.sh/'], ['على GitHub', 'https://github.com/binwiederhier/ntfy']]
  },

  parking: {
    name: 'حساس ركن العربية', icon: '🚗',
    desc: 'حساس مسافة على حيطة الجراج: البازر بيصفّر لما العربية تقرب من الحيطة عشان توقف في الوقت الصح.',
    tips: ['ثبّت الحساس على ارتفاع الشنطة أو الإكصدام، ووجّهه لقدام بالظبط.', 'جرّب المسافة الأول بالعربية وعدّلها من صفحة الجهاز (الحد الأدنى).', 'لو الجراج فيه نور، ممكن تضيف ريلاي يشغّل النور أول ما العربية تقرب.'],
    questions: [{ id: 'stop', type: 'choice', def: '40', q: 'تقف على بعد كام من الحيطة؟', help: 'البازر بيصفّر لما المسافة تقل عن الرقم ده، ويسكت لما العربية تبعد.', options: [{ v: '25', label: '25 سم' }, { v: '40', label: '40 سم' }, { v: '60', label: '60 سم' }] }],
    build(ctx) {
      const st = +ctx.ans.stop;
      return {
        parts: [simple('hcsr04', 'park1', 'حساس المسافة', pinOf => [{ type: 'ultrasonic', id: 'park1', name: 'مسافة العربية', trig: pinOf('TRIG'), echo: pinOf('ECHO'), low: st, high: 300 }]),
          buzzer(ctx)],
        rules: [['park1', 'LOW', 'buzzer1', 'ALARM'], ['park1', 'NORMAL', 'buzzer1', 'OFF'], ['park1', 'HIGH', 'buzzer1', 'OFF']]
      };
    },
    needBuzzer: true
  },

  irrigation: {
    name: 'ري الزرع أوتوماتيك', icon: '🌱',
    desc: 'حساس رطوبة في التربة: لما الزرع يعطش، الموتور أو المحبس بيفتح، ولما التربة ترتوي بيقفل.',
    tips: ['ابدأ بمحبس كهربا 12V أو موتور صغير، وخلي الريلاي هو اللي يشغّله.', 'ضيف ميعاد من الأبلكيشن (مثلاً 6 الصبح) كأمان زيادة لو الحساس باظ.', 'الحساس الـ Capacitive بيعيش أكتر بكتير من أبو شوكتين.'],
    questions: [{ id: 'dry', type: 'choice', def: '35', q: 'الزرع بيحب المية قد إيه؟', help: 'الري بيبدأ لما الرطوبة تقل عن الرقم ده، وبيقف لما تزيد عنه شوية.', options: [{ v: '25', label: 'قليل (صبار ونباتات صحراوية)' }, { v: '35', label: 'متوسط (أغلب نباتات البيت)' }, { v: '50', label: 'كتير (خضار وشتلات)' }] }],
    build(ctx) {
      return {
        parts: [simple('soil', 'soil1', 'حساس التربة', pinOf => [{ type: 'soil', id: 'soil1', name: 'رطوبة التربة', pin: pinOf('AOUT'), invert: true, low: +ctx.ans.dry, hyst: 8 }]),
          relays(ctx, [{ id: 'pump1', name: 'موتور الري' }])],
        rules: [['soil1', 'LOW', 'pump1', 'ON'], ['soil1', 'NORMAL', 'pump1', 'OFF'], ['soil1', 'HIGH', 'pump1', 'OFF']]
      };
    }
  },

  laser: {
    name: 'إنذار ليزر للباب أو الممر', icon: '🔦',
    desc: 'شعاع ليزر على حساس ضوء. أي حد يعدّي ويقطع الشعاع، الإنذار يضرب وتوصلك رسالة.',
    tips: ['ثبّت الليزر والحساس كويس، لأن أي حركة بسيطة بتطلّع الشعاع برا الحساس.', 'غطّي الحساس بأنبوبة صغيرة سودا عشان نور الأوضة مايأثرش عليه.', 'من الأبلكيشن تقدر تطفي الليزر والإنذار وإنت في البيت.'],
    questions: [],
    build(ctx) {
      return {
        parts: [simple('laser', 'laser1', 'الليزر', pinOf => [{ type: 'relay', id: 'laser1', name: 'الليزر', pin: pinOf('S'), default_on: true }]),
          simple('ldr', 'beam1', 'حساس الشعاع', pinOf => [{ type: 'ldr', id: 'beam1', name: 'الشعاع', pin: pinOf('AO'), invert: true, low: 40, hyst: 10 }]),
          buzzer(ctx)],
        rules: [['beam1', 'LOW', 'buzzer1', 'ALARM'], ['laser1', 'OFF', 'buzzer1', 'OFF']]
      };
    },
    needBuzzer: true
  },

  bin: {
    name: 'سلة زبالة بتفتح لوحدها', icon: '🗑️',
    desc: 'تقرّب إيدك من السلة، الغطا يفتح بالسيرفو، ويقفل لوحده بعد ثواني.',
    tips: ['ثبّت الحساس في وش السلة من برا، والسيرفو جنب مفصلة الغطا.', 'لو الغطا تقيل استخدم سيرفو MG996R بدل SG90.', 'ممكن تشغّلها ببطارية 5V (باور بانك).'],
    questions: [{ id: 'open_s', type: 'choice', def: '4', q: 'الغطا يفضل مفتوح قد إيه؟', help: 'بعد الوقت ده الغطا بيقفل لوحده.', options: [{ v: '3', label: '3 ثواني' }, { v: '4', label: '4 ثواني' }, { v: '7', label: '7 ثواني' }] }],
    build(ctx) {
      return {
        parts: [simple('hcsr04', 'hand1', 'حساس الإيد', pinOf => [{ type: 'ultrasonic', id: 'hand1', name: 'الإيد', trig: pinOf('TRIG'), echo: pinOf('ECHO'), low: 20, high: 300 }]),
          simple('servo', 'lid1', 'سيرفو الغطا', pinOf => [{ type: 'servo', id: 'lid1', name: 'الغطا', pin: pinOf('SIG'), open: 100, close: 0, pulse_ms: +ctx.ans.open_s * 1000 }])],
        rules: [['hand1', 'LOW', 'lid1', 'OPEN']]
      };
    }
  },

  custom: {
    name: 'مشروع على مزاجك', icon: '🧩',
    desc: 'اختار المكونات اللي معاك، وأنا أوزّعها على البوردة وأطلّعلك التوصيل والكود. الأوامر التلقائية تعملها بعدين من الأبلكيشن.',
    questions: [
      { id: 'c_relays', type: 'choice', def: '1', q: 'كام ريلاي؟', help: 'كل ريلاي بيشغّل حاجة واحدة.', options: [{ v: '0', label: 'ولا واحد' }, { v: '1', label: '1' }, { v: '2', label: '2' }, { v: '4', label: '4' }] },
      {
        id: 'c_parts', type: 'multi', def: [], q: 'إيه كمان معاك؟', help: 'اختار كل اللي عايزه. ولو البوردة مفيهاش مكان لكل ده، هقولك.',
        options: [
          { v: 'button', label: 'زرار ضغط' }, { v: 'pir', label: 'حساس حركة' }, { v: 'door', label: 'حساس باب' }, { v: 'water', label: 'حساس مياه' },
          { v: 'gas', label: 'حساس غاز' }, { v: 'ldr', label: 'حساس ضوء' }, { v: 'dht', label: 'حرارة ورطوبة' }, { v: 'tank', label: 'حساس مسافة' },
          { v: 'rfid', label: 'قارئ كروت' }, { v: 'buzzer', label: 'بازر' }, { v: 'keypad', label: 'كيباد' }, { v: 'servo', label: 'سيرفو' },
          { v: 'ws2812', label: 'شريط ليد RGB' }, { v: 'bme280', label: 'BME280 (واي فاي بس)' }, { v: 'pzem', label: 'عداد كهربا (واي فاي بس)' },
          { v: 'flow', label: 'تدفق مياه (واي فاي بس)' }, { v: 'ir_rx', label: 'مستقبل ريموت (واي فاي بس)' }, { v: 'ir_tx', label: 'مرسل IR (واي فاي بس)' }
        ]
      }
    ],
    build(ctx) {
      const a = ctx.ans, P = [], sel = a.c_parts || [], n = +a.c_relays;
      if (n) P.push(relays(ctx, Array.from({ length: n }, (_, i) => ({ id: 'relay' + (i + 1), name: 'ريلاي ' + (i + 1) }))));
      const add = (k, inst) => sel.includes(k) && P.push(inst);
      add('button', simple('button', 'btn1', 'الزرار', pinOf => [{ type: 'button', id: 'btn1', name: 'الزرار', pin: pinOf('S'), pullup: true }]));
      add('pir', simple('pir', 'pir1', 'حساس الحركة', pinOf => [{ type: 'pir', id: 'pir1', name: 'حساس الحركة', pin: pinOf('OUT'), timeout: 60 }]));
      add('door', simple('reed', 'door1', 'حساس الباب', pinOf => [{ type: 'door', id: 'door1', name: 'الباب', pin: pinOf('W1'), pullup: true }]));
      add('water', simple('water', 'leak1', 'حساس المياه', pinOf => [{ type: 'water', id: 'leak1', name: 'حساس المياه', pin: pinOf('DO'), inverted: true }]));
      add('gas', simple('mq2', 'gas1', 'حساس الغاز', pinOf => [{ type: 'gas', id: 'gas1', name: 'حساس الغاز', pin: pinOf('AO'), high: 40, hyst: 5 }]));
      add('ldr', simple('ldr', 'ldr1', 'حساس الضوء', pinOf => [{ type: 'ldr', id: 'ldr1', name: 'حساس الضوء', pin: pinOf('AO'), invert: true }]));
      add('dht', simple('dht22', 'dht1', 'الحرارة', pinOf => [{ type: 'dht22', id: 'dht1', name: 'الحرارة', pin: pinOf('OUT') }]));
      add('tank', simple('hcsr04', 'dist1', 'حساس المسافة', pinOf => [{ type: 'ultrasonic', id: 'dist1', name: 'المسافة', trig: pinOf('TRIG'), echo: pinOf('ECHO') }]));
      add('rfid', simple('rc522', 'rfid1', 'قارئ الكروت', pinOf => [{ type: 'rfid', id: 'rfid1', name: 'قارئ الكروت', ss: pinOf('SDA'), rst: pinOf('RST'), allowed: [] }]));
      add('keypad', simple('keypad', 'keys1', 'الكيباد', pinOf => [{ type: 'keypad', id: 'keys1', name: 'الكيباد', rows: ['R1', 'R2', 'R3', 'R4'].map(pinOf), cols: ['C1', 'C2', 'C3', 'C4'].map(pinOf), codes: ['1234'] }]));
      add('servo', simple('servo', 'servo1', 'السيرفو', pinOf => [{ type: 'servo', id: 'servo1', name: 'السيرفو', pin: pinOf('SIG'), open: 90, close: 0 }]));
      add('ws2812', simple('ws2812', 'strip1', 'شريط الليد', pinOf => [{ type: 'ws2812', id: 'strip1', name: 'شريط الليد', pin: pinOf('DIN'), count: 30 }]));
      add('bme280', simple('bme280', 'bme1', 'BME280', pinOf => [{ type: 'bme280', id: 'bme1', name: 'الجو', sda: pinOf('SDA'), scl: pinOf('SCL') }]));
      add('pzem', simple('pzem', 'power1', 'عداد الكهربا', pinOf => [{ type: 'pzem', id: 'power1', name: 'عداد الكهربا', rx: pinOf('TX'), tx: pinOf('RX') }]));
      add('flow', simple('flow', 'flow1', 'حساس التدفق', pinOf => [{ type: 'flow', id: 'flow1', name: 'المياه', pin: pinOf('SIG') }]));
      add('ir_rx', simple('ir_rx', 'ir1', 'مستقبل الريموت', pinOf => [{ type: 'ir_rx', id: 'ir1', name: 'الريموت', pin: pinOf('OUT') }]));
      add('ir_tx', simple('ir_tx', 'irtx1', 'مرسل IR', pinOf => [{ type: 'ir_tx', id: 'irtx1', name: 'مرسل IR', pin: pinOf('SIG') }]));
      if (sel.includes('buzzer')) P.push(buzzer(ctx));
      return { parts: P, rules: [] };
    }
  }
};

// ---- الأسئلة اللي بعد أسئلة المشروع
const COMMON_QUESTIONS = [
  {
    id: 'relay_type', type: 'choice', def: 'low', q: 'نوع موديول الريلاي اللي معاك؟',
    help: 'بص على الموديول: لو مكتوب عليه "Low level trigger"، أو مفيهوش جمبر H/L، يبقى العادي.',
    options: [
      { v: 'low', label: 'العادي (Low level trigger)', help: 'الأشهر في المحلات، وبيشتغل لما البوردة تطلّع LOW. لو موديولك فيه جمبر H/L، خليه على L.' },
      { v: 'high', label: 'High level trigger', help: 'بيشتغل لما البوردة تطلّع HIGH. غالباً بيبقى مكتوب عليه، أو الجمبر بتاعه على H.' },
      { v: 'ssr', label: 'SSR صامت (Omron G3MB)', help: 'من غير صوت تكة، بس للأحمال اللي شغالة على كهربا البيت (AC) بس. متاح للريلاي الواحد.' }
    ],
    when: (a, b, pre) => pre.hasRelay && !b.kincony
  },
  {
    id: 'relay_ch', type: 'choice', def: 'auto', q: 'موديول الريلاي كام قناة؟',
    help: 'على قد اللي هتشغّله: لمبة واحدة يكفيها قناة واحدة، ولوحة كهربا بيت كامل محتاجة 8 أو 16. القنوات الزيادة بتظهر "مخرج احتياطي" في الأبلكيشن، تقدر توصّل عليها أي حاجة بعدين.',
    options: [
      { v: 'auto', label: 'على قد المشروع بالظبط', help: 'أرخص حاجة: عدد القنوات = عدد الحاجات اللي المشروع بيشغّلها.' },
      { v: '1', label: 'قناة واحدة', help: 'لمبة، أو باب، أو موتور واحد.' },
      { v: '2', label: 'قناتين', help: 'نور ومروحة مثلاً.' },
      { v: '4', label: '4 قنوات', help: 'أوضة كاملة.' },
      { v: '8', label: '8 قنوات', help: 'شقة صغيرة أو دور. محتاج أدابتر 5V 2A.' },
      { v: '16', label: '16 قناة', help: 'لوحة كهربا بيت كامل. محتاج باور منفصل، والأحسن ESP32 أو بوردة KinCony A16.' }
    ],
    when: (a, b, pre) => pre.hasRelay && !b.kincony && a.relay_type !== 'ssr'
  },
  {
    id: 'relay_spare', type: 'yesno', def: 'yes', q: 'القنوات الزيادة تبقى مفاتيح احتياطي في الأبلكيشن؟',
    help: 'لو الموديول أكبر من المشروع: كل قناة زيادة بتتوصل على رجل فاضية في البوردة وتظهر "مخرج 5" مثلاً، فتوصّل عليها أي حمل بعدين من غير حرق تاني. لو الرجول خلصت، القنوات اللي فاضلة بتفضل من غير توصيل.',
    when: (a, b, pre) => pre.hasRelay && !b.kincony && a.relay_ch && a.relay_ch !== 'auto' && +a.relay_ch > (pre.relayCount || 1)
  },
  Q_BUZZER_TYPE,
  {
    id: 'reset', type: 'yesno', def: 'yes', q: 'عايز زرار ريسيت (ضبط المصنع)؟',
    help: 'لو غيّرت راوتر البيت أو نسيت الباسورد، تضغطه 5 ثواني والجهاز يرجع زي الجديد وتظبطه من الأول. البوردة فيها زرار FLASH/BOOT بيعمل نفس الحكاية، بس لو البوردة هتتقفل جوه بوكس، محتاج زرار يبقى في متناول إيدك.',
    when: (a, b) => b.wifi && !b.kincony
  },
  {
    id: 'power', type: 'choice', def: 'usb', q: 'هتشغّل المشروع بإيه؟',
    help: 'البوردة وكل المكونات محتاجين 5 فولت.',
    options: [
      { v: 'usb', label: 'شاحن موبايل + كابل', help: 'أسهل وأأمن حاجة: الشاحن بيدخل في البوردة على طول، وملوش أسلاك.' },
      { v: 'adapter', label: 'أدابتر 5V بسلكين', help: 'السلكين بيتوصلوا على البوردة. شكله أنضف جوه البوكس.' },
      { v: 'hlk', label: 'من الكهربا 220 مباشرة (HLK-PM01)', help: 'للتركيب الدائم جوه البوكس. ده فيه كهربا 220، فلازم حد عنده خبرة.' }
    ],
    when: (a, b) => !b.kincony
  }
];
