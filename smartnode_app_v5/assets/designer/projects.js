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
    fixedAns: { relay_type: 'low', reset: 'yes', buzzer: 'no' },
    fixPins: {
      rc522: { SDA: 'D8', SCK: 'D5', MOSI: 'D7', MISO: 'D6', RST: 'D3' },
      relay1: { IN: 'D1' }, buzzer_npn: { SIG: 'D0' }, reset_btn: { '1': 'D4' }
    },
    tips: [
      'الريلاي بيتوصل COM و NO على التوازي مع طرفين زرار الفتح في الانتركم. متقطعش أي سلك، الانتركم هيفضل شغال عادي.',
      'الريلاي Active-LOW على 5V، والسوفت بيشغّله Open-drain عشان رجل البوردة 3.3 فولت بس.',
      'الباور HLK-5M05 أو HLK-PM01 على VIN، ومعاه مكثف 1000µF + مكثف 100nF على الـ 5V، وتوزيع 5V و GND بوصلتين Wago.',
      'البازر اختياري ومقفول من الأول: لو مش عايز صوت سيب D0 فاضية. ولو ركّبته، فعّله من صفحة البوابة أو الأبلكيشن ← الإعدادات ← 🔔 فيه بازر متوصل.',
      'طرق الفتح: كارت، كود أرقام، الموبايل كمفتاح NFC (أندرويد)، أبلكيشن بيتي، تليجرام من أي مكان، ومفتاح الاختصارات (اختصار الآيفون وسيري وخبطتين على ضهر الموبايل، ستيكر NFC، ويدجت أندرويد). الشرح كامل في دليل SmartNode.',
      'آيفون مش بيقدر يبقى مفتاح NFC، فاستخدم مفتاح الاختصارات: اختصار Shortcuts بيفتح الباب بخطوة واحدة (من سيري، أو خبطتين على ضهر الموبايل، أو زرار Action).',
      'أول تشغيل: نقطة واي فاي DoorKit-XXXX باسورد 12345678، والصفحة 192.168.4.1، والدخول admin / admin1234. غيّرهم على طول.'
    ],
    questions: [{
      id: 'gbuzz', type: 'choice', def: 'no', q: 'عايز بازر يصفّر مع الكارت والفتح؟',
      help: 'البازر بيعرّفك بالصوت إن الكارت اتقرا أو اترفض. لو الانتركم أو الباب نفسه بيعمل صوت، مش محتاجه، وتوفّر بازر وترانزستور ومقاومة.',
      options: [{ v: 'no', label: 'لأ، من غير بازر', help: 'رجل D0 تفضل فاضية. الأبسط.' }, { v: 'yes', label: 'أيوه', help: 'بازر 5V بترانزستور 2N2222 ومقاومة 1k على D0.' }]
    }, {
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
      if (ctx.ans.gbuzz === 'yes') P.push({ pid: 'buzzer_npn', key: 'buzzer1', label: 'البازر', comps: () => [] });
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
      const st = [{ key: null, title: 'الكهربا: HLK-5M05 و Wago', lines: [
        'موديول الباور <b>HLK-5M05</b> (أو HLK-PM01): طرفين AC على الـ 220 من فني، وطرف <b>+5V</b> و <b>GND</b> بيروحوا على وصلتين Wago.',
        'من Wago الـ 5V: سلك لرجل <b>VIN</b> في البوردة، وسلك لـ VCC الريلاي.',
        'من Wago الـ GND: سلك لـ <b>G</b> في البوردة، وسلك لـ GND الريلاي.',
        'مكثف <b>1000µF</b> (الرجل الطويلة على 5V) ومكثف <b>100nF</b> بين 5V و GND جنب البوردة. 1000µF على 16V أو 25V أو 35V كله ينفع.'
      ], notes: ['افصل الكهربا خالص قبل ما تلمس موديول الباور. الجزء ده لفني كهربا.'] }, { key: null, title: 'الريلاي على الانتركم', lines: ['طرف <b>COM</b> وطرف <b>NO</b> بتوع الريلاي بيتوصلوا على التوازي مع طرفين زرار الفتح في سماعة الانتركم.', 'متقطعش أي سلك: الريلاي بيضغط الزرار بداله ثانية واحدة (المدة بتتغير من الإعدادات).'], notes: ['لو الانتركم شغال على 220 فولت، خلي فني يوصّله.'] }];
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
          a.gbuzz === 'yes' ? 'بعد الحرق، البوردة هتصفّر 3 صفارات قصيرة.' : null,
          'من الموبايل اتصل بالواي فاي <b dir="ltr">DoorKit-XXXX</b> (الباسورد <b dir="ltr">12345678</b>)، وافتح <b dir="ltr">192.168.4.1</b>.',
          'ادخل بـ <b dir="ltr">admin</b> و <b dir="ltr">admin1234</b>، وغيّرهم من "المستخدمين".',
          'الإعدادات ← واي فاي البيت. بعدها البوردة هتبقى على <b dir="ltr">doorkit.local</b> أو على العنوان اللي هيظهر في الحالة.',
          'الكروت ← اكتب الاسم ودوس "سجّل بالقارئ" وقرّب الكارت. ونفس الكلام للأكواد والموبايلات.',
          far ? 'الإعدادات ← القارئ البعيد ← "اربط قارئ جديد"، وبعدها في خلال دقيقة شغّل وحدة القارئ (تبويب "وحدة القارئ" فوق).' : null,
          'عشان تتحكم من أبلكيشن بيتي من أي مكان: الإعدادات ← أبلكيشن بيتي (MQTT) ← نفس بيانات السيرفر اللي في الأبلكيشن.',
          'بوت تليجرام: الإعدادات ← بوت تليجرام ← حط التوكن من BotFather.',
          'آيفون أو ستيكر NFC أو ويدجت: المستخدمين ← مفتاح الاختصارات ← اعرض المفتاح. فيه المفتاح ولينك الفتح، والتفاصيل في الدليل.'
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
    steps: ['خلي الراوتر يدي الجهاز IP ثابت.', 'افتح Terminal على الجهاز واكتب: <code dir="ltr" style="user-select:all">curl -fsSL https://raptark.github.io/SmartNode/downloads/install.sh | sudo bash</code>', 'جاوب على الأسئلة (Enter = نعم لكل حاجة). السكريبت بيركّب كل حاجة ويعمل الباسوردات.', 'في الآخر هيطبعلك بيانات MQTT: اكتبها في أجهزة SmartNode والبوابة وأبلكيشن بيتي.', 'افتح http://IP-السيرفر: صفحة فيها كل الأبلكيشنات.', 'في Home Assistant: أضف MQTT (السيرفر 127.0.0.1)، والأجهزة هتظهر لوحدها. ومن Helpers اكتب "SmartNode" عشان تفعّل الإشعارات وقفل المحبس ونور بره.'],
    links: [['الشرح الكامل للمبتدئين وكل الملفات', 'https://raptark.github.io/SmartNode/server/'], ['Home Assistant', 'https://www.home-assistant.io/'], ['awesome-selfhosted', 'https://github.com/awesome-selfhosted/awesome-selfhosted']],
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

  doorbell: {
    name: 'جرس باب ذكي', icon: '🔔', cat: 'security', level: 1,
    desc: 'زرار على الباب: الجرس بيرن جوه، وتوصلك رسالة على الموبايل أو تيليجرام حتى لو إنت بره البيت.',
    tips: ['استخدم زرار جرس عادي، أو زرار ضغط في علبة صغيرة مقفولة من المطر.', 'لو السلك طويل (أكتر من 5 متر)، استخدم كابل شبكة.', 'فعّل ntfy أو تيليجرام من صفحة الجهاز عشان الرسالة توصل.'],
    questions: [{ id: 'light', type: 'choice', def: 'no', q: 'عايز نور بره يولّع لما حد يرن بالليل؟', help: 'ريلاي بيشغّل لمبة المدخل دقيقتين.', options: [{ v: 'no', label: 'لأ' }, { v: 'yes', label: 'أيوه' }] }],
    build(ctx) {
      const P = [simple('button', 'bell1', 'زرار الجرس', pinOf => [{ type: 'button', id: 'bell1', name: 'جرس الباب', pin: pinOf('S'), pullup: true, notify: true }]), buzzer(ctx)];
      const R = [['bell1', 'PRESS', 'buzzer1', 'BEEP']];
      if (ctx.ans.light === 'yes') { P.push(relays(ctx, [{ id: 'porch1', name: 'نور المدخل' }])); R.push(['bell1', 'PRESS', 'porch1', 'ON'], ['bell1', 'PRESS', 'porch1', 'OFF', 120000]); }
      return { parts: P, rules: R };
    },
    needBuzzer: true
  },

  fire: {
    name: 'إنذار حريق للمطبخ', icon: '🔥', cat: 'security', level: 2,
    desc: 'حساس لهب وحساس غاز ودخان جنب البوتاجاز: إنذار عالي ورسالة للموبايل، وتقدر تفصل كهربا المطبخ أو تقفل محبس الغاز.',
    tips: ['حساس اللهب يبص على البوتاجاز من على بعد متر، مش فوقه على طول.', 'حساس الغاز يتحط تحت قريب من الأرض، لأن غاز البوتاجاز أتقل من الهوا.', 'لو هتفصل الكهربا، استخدم كونتاكتور أو ريلاي يشيل الحمل، والتوصيل يعمله كهربائي.'],
    questions: [{ id: 'cut', type: 'choice', def: 'no', q: 'عايز يفصل حاجة لوحده وقت الإنذار؟', help: 'الريلاي بيفصل كهربا المطبخ أو بيقفل محبس غاز كهربا (Solenoid).', options: [{ v: 'no', label: 'لأ، إنذار بس' }, { v: 'yes', label: 'أيوه، يفصل' }] }],
    build(ctx) {
      const P = [simple('flame', 'flame1', 'حساس اللهب', pinOf => [{ type: 'flame', id: 'flame1', name: 'لهب المطبخ', pin: pinOf('DO'), inverted: true }]),
        simple('mq2', 'gas1', 'حساس الغاز', pinOf => [{ type: 'gas', id: 'gas1', name: 'غاز المطبخ', pin: pinOf('AO'), high: 40, hyst: 8 }]),
        buzzer(ctx)];
      const R = [['flame1', 'ON', 'buzzer1', 'ALARM'], ['gas1', 'HIGH', 'buzzer1', 'ALARM'], ['gas1', 'NORMAL', 'buzzer1', 'OFF']];
      if (ctx.ans.cut === 'yes') { P.push(relays(ctx, [{ id: 'cut1', name: 'فصل المطبخ' }])); R.push(['flame1', 'ON', 'cut1', 'OFF'], ['gas1', 'HIGH', 'cut1', 'OFF']); }
      return { parts: P, rules: R };
    },
    needBuzzer: true
  },

  garage: {
    name: 'باب الجراج الذكي (S.Garage)', icon: '🚘', cat: 'home', level: 2,
    desc: 'تفتح وتقفل باب الجراج من الموبايل، وتعرف هو مفتوح ولا مقفول، وتوصلك رسالة لو فضل مفتوح.',
    tips: ['الريلاي بيتوصل على نفس طرفين زرار الحيطة بتاع موتور الباب (توازي)، فالزرار القديم يفضل شغال.', 'حساس المغناطيس على حلق الباب من تحت، والمغناطيس على الباب نفسه.', 'جرّب الريلاي الأول والباب مفصول، واتأكد إن نبضة نص ثانية كفاية.'],
    questions: [{ id: 'park', type: 'choice', def: 'no', q: 'تضيف حساس ركن العربية؟', help: 'بازر بيصفّر لما العربية تقرب من الحيطة.', options: [{ v: 'no', label: 'لأ' }, { v: 'yes', label: 'أيوه' }] }],
    build(ctx) {
      const P = [relays(ctx, [{ id: 'gdoor1', name: 'باب الجراج', pulse: 600 }]),
        simple('reed', 'gstate1', 'حساس الباب', pinOf => [{ type: 'door', id: 'gstate1', name: 'الجراج مفتوح', pin: pinOf('W1'), pullup: true, notify: true }])];
      const R = [];
      if (ctx.ans.park === 'yes') {
        P.push(simple('hcsr04', 'park1', 'حساس المسافة', pinOf => [{ type: 'ultrasonic', id: 'park1', name: 'مسافة العربية', trig: pinOf('TRIG'), echo: pinOf('ECHO'), low: 40, high: 300 }]), buzzer(ctx));
        R.push(['park1', 'LOW', 'buzzer1', 'ALARM'], ['park1', 'NORMAL', 'buzzer1', 'OFF'], ['park1', 'HIGH', 'buzzer1', 'OFF']);
      }
      return { parts: P, rules: R };
    },
    needBuzzer: false
  },

  greenhouse: {
    name: 'صوبة أو بلكونة زرع ذكية', icon: '🪴', cat: 'garden', level: 2,
    desc: 'حرارة ورطوبة الجو ورطوبة التربة: المروحة بتشتغل لما الجو يحر، والري بيشتغل لما التربة تنشف، وكل ده بيتسجل في الأبلكيشن.',
    tips: ['حساس الحرارة في الضل ومش لازق في الحيطة.', 'ممكن تضيف مواعيد ري من الأبلكيشن كأمان زيادة.', 'لو الموتور والمروحة 220V، الريلاي يشيلهم عادي لحد 10A.'],
    questions: [
      { id: 'temp', type: 'choice', def: '30', q: 'المروحة تشتغل من كام درجة؟', options: [{ v: '28', label: '28°' }, { v: '30', label: '30°' }, { v: '33', label: '33°' }] },
      { id: 'dry', type: 'choice', def: '35', q: 'الري يبدأ لما رطوبة التربة تقل عن؟', options: [{ v: '25', label: '25% (صبار)' }, { v: '35', label: '35% (عادي)' }, { v: '50', label: '50% (خضار)' }] }],
    build(ctx) {
      return {
        parts: [simple('dht22', 'air1', 'حساس الجو', pinOf => [{ type: 'dht22', id: 'air1', name: 'جو الصوبة', pin: pinOf('OUT'), high: +ctx.ans.temp, hyst: 1 }]),
          simple('soil', 'soil1', 'حساس التربة', pinOf => [{ type: 'soil', id: 'soil1', name: 'رطوبة التربة', pin: pinOf('AOUT'), invert: true, low: +ctx.ans.dry, hyst: 8 }]),
          relays(ctx, [{ id: 'fan1', name: 'المروحة' }, { id: 'pump1', name: 'موتور الري' }])],
        rules: [['air1', 'HIGH', 'fan1', 'ON'], ['air1', 'NORMAL', 'fan1', 'OFF'], ['soil1', 'LOW', 'pump1', 'ON'], ['soil1', 'NORMAL', 'pump1', 'OFF'], ['soil1', 'HIGH', 'pump1', 'OFF']]
      };
    }
  },

  feeder: {
    name: 'أكّالة القطط والسمك بمواعيد', icon: '🐟', cat: 'home', level: 1,
    desc: 'سيرفو بيفتح فتحة الأكل في مواعيد ثابتة كل يوم ويقفلها لوحده، وتقدر تأكّل من الموبايل وإنت مسافر.',
    tips: ['اعمل الخزان من زجاجة بلاستيك مقلوبة، والسيرفو يفتح باب صغير تحتها.', 'كمية الأكل بتتظبط بمدة الفتح: جرّب من صفحة الجهاز.', 'المواعيد بتتغير من الأبلكيشن في أي وقت.'],
    questions: [{ id: 'times', type: 'choice', def: '2', q: 'كام وجبة في اليوم؟', options: [{ v: '1', label: 'وجبة (8 الصبح)' }, { v: '2', label: 'وجبتين (8 الصبح و 8 بالليل)' }, { v: '3', label: '3 وجبات (8 و 2 و 8)' }] }],
    build(ctx) {
      const times = { 1: ['08:00'], 2: ['08:00', '20:00'], 3: ['08:00', '14:00', '20:00'] }[ctx.ans.times];
      return {
        parts: [simple('servo', 'feed1', 'سيرفو الأكل', pinOf => [{ type: 'servo', id: 'feed1', name: 'فتحة الأكل', pin: pinOf('SIG'), open: 90, close: 0 }])],
        rules: [['feed1', 'OPEN', 'feed1', 'CLOSE', 1500]],
        schedules: times.map(t => ({ time: t, days: '0123456', do: 'feed1', cmd: 'OPEN' }))
      };
    }
  },

  heater: {
    name: 'سخان بمواعيد وحرارة', icon: '♨️', cat: 'home', level: 2,
    desc: 'السخان يشتغل قبل ما تصحى ويقفل لوحده لما المية توصل للحرارة اللي عايزها، فتوفّر كهربا.',
    tips: ['السخان بيسحب تيار عالي: استخدم كونتاكتور 25A أو SSR على مشتت حرارة، والريلاي العادي يشغّل الكونتاكتور بس.', 'مجس الحرارة يتربط على ماسورة الخروج من السخان ويتغطى بعازل.', 'التوصيل الـ 220V يعمله كهربائي.'],
    questions: [
      { id: 'temp', type: 'choice', def: '55', q: 'المية تسخن لحد كام؟', options: [{ v: '45', label: '45°' }, { v: '55', label: '55°' }, { v: '65', label: '65°' }] },
      { id: 'on', type: 'choice', def: '06:00', q: 'يشتغل الساعة كام؟', options: [{ v: '05:30', label: '5:30 الصبح' }, { v: '06:00', label: '6 الصبح' }, { v: '18:00', label: '6 المغرب' }] }],
    build(ctx) {
      const [h, m] = ctx.ans.on.split(':').map(Number), off = `${String((h + 2) % 24).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
      return {
        parts: [simple('ds18b20', 'wtemp1', 'مجس الحرارة', pinOf => [{ type: 'ds18b20', id: 'wtemp1', name: 'حرارة المية', pin: pinOf('DATA'), high: +ctx.ans.temp, hyst: 3 }]),
          relays(ctx, [{ id: 'heat1', name: 'السخان' }])],
        rules: [['wtemp1', 'HIGH', 'heat1', 'OFF']],
        schedules: [{ time: ctx.ans.on, days: '0123456', do: 'heat1', cmd: 'ON' }, { time: off, days: '0123456', do: 'heat1', cmd: 'OFF' }]
      };
    }
  },

  safe: {
    name: 'إنذار خزنة أو شباك ضد الكسر', icon: '🛡️', cat: 'security', level: 1,
    desc: 'حساس اهتزاز وحساس فتح: أي خبط أو فتح للخزنة أو الشباك، الإنذار يضرب وتوصلك رسالة.',
    tips: ['حساس الاهتزاز يتلزق جوه الخزنة أو على إزاز الشباك.', 'اظبط الحساسية لحد ما خبطة الإيد الخفيفة بس هي اللي تشغّله.', 'تقدر تطفي الإنذار من الأبلكيشن وإنت في البيت.'],
    questions: [],
    build(ctx) {
      return {
        parts: [simple('vibration', 'vib1', 'حساس الاهتزاز', pinOf => [{ type: 'vibration', id: 'vib1', name: 'اهتزاز', pin: pinOf('DO') }]),
          simple('reed', 'open1', 'حساس الفتح', pinOf => [{ type: 'door', id: 'open1', name: 'اتفتح', pin: pinOf('W1'), pullup: true, notify: true }]),
          buzzer(ctx)],
        rules: [['vib1', 'ON', 'buzzer1', 'ALARM'], ['open1', 'ON', 'buzzer1', 'ALARM']]
      };
    },
    needBuzzer: true
  },

  rain: {
    name: 'حساس مطر يقفل الشباك', icon: '🌧️', cat: 'garden', level: 2,
    desc: 'أول ما تمطر الشباك أو الشمسية بتتقفل لوحدها، وتوصلك رسالة تلم الغسيل.',
    tips: ['لوحة المطر بره مايلة 30 درجة عشان المية تنزل من عليها وتنشف بسرعة.', 'السيرفو MG996R ينفع لشباك خفيف، والشباك التقيل محتاج موتور بريلاي.', 'بعد المطر الشباك مش بيتفتح لوحده: تفتحه من الأبلكيشن.'],
    questions: [],
    build(ctx) {
      return {
        parts: [simple('rain', 'rain1', 'حساس المطر', pinOf => [{ type: 'rain', id: 'rain1', name: 'المطر', pin: pinOf('AO'), invert: true, high: 30, hyst: 10, notify: true }]),
          simple('servo', 'win1', 'سيرفو الشباك', pinOf => [{ type: 'servo', id: 'win1', name: 'الشباك', pin: pinOf('SIG'), open: 90, close: 0 }])],
        rules: [['rain1', 'HIGH', 'win1', 'CLOSE']]
      };
    }
  },

  shutter: {
    name: 'شيش أو ستارة كهربا', icon: '🪟', cat: 'home', level: 2,
    desc: 'زرارين على الحيطة (فوق وتحت) والأبلكيشن: الموتور يطلع أو ينزل ويقف لوحده بعد الوقت اللي تحدده، ومستحيل الاتجاهين يشتغلوا مع بعض.',
    tips: ['موتور الشيش 220V بيبقى ليه 3 أسلاك: مشترك، طلوع، نزول. الريلاي الأول على الطلوع والتاني على النزول.', 'اقفل الاتجاه التاني بالكهربا كمان: وصّل كل ريلاي من خلال الطرف NC بتاع التاني (Interlock).', 'قيس الشيش بياخد كام ثانية من تحت لفوق، وزوّد عليهم ثانيتين.', 'التوصيل الـ 220V يعمله كهربائي.'],
    questions: [{ id: 'travel', type: 'choice', def: '25', q: 'الشيش بياخد كام ثانية من تحت لفوق؟', options: [{ v: '15', label: '15 ثانية' }, { v: '25', label: '25 ثانية' }, { v: '40', label: '40 ثانية' }, { v: '60', label: 'دقيقة' }] },
      { id: 'sched', type: 'choice', def: 'yes', q: 'يفتح الصبح ويقفل المغرب لوحده؟', options: [{ v: 'yes', label: 'أيوه (7 الصبح و 6 المغرب)' }, { v: 'no', label: 'لأ، يدوي بس' }] }],
    build(ctx) {
      const t = (+ctx.ans.travel + 2) * 1000;
      const R = [['btnup', 'PRESS', 'down1', 'OFF'], ['btnup', 'PRESS', 'up1', 'ON'], ['btnup', 'PRESS', 'up1', 'OFF', t],
        ['btndn', 'PRESS', 'up1', 'OFF'], ['btndn', 'PRESS', 'down1', 'ON'], ['btndn', 'PRESS', 'down1', 'OFF', t],
        ['up1', 'ON', 'down1', 'OFF'], ['down1', 'ON', 'up1', 'OFF'], ['up1', 'ON', 'up1', 'OFF', t], ['down1', 'ON', 'down1', 'OFF', t]];
      return {
        parts: [simple('button', 'btnup', 'زرار الطلوع', pinOf => [{ type: 'button', id: 'btnup', name: 'زرار طلوع', pin: pinOf('S'), pullup: true }]),
          simple('button', 'btndn', 'زرار النزول', pinOf => [{ type: 'button', id: 'btndn', name: 'زرار نزول', pin: pinOf('S'), pullup: true }]),
          relays(ctx, [{ id: 'up1', name: 'طلّع الشيش' }, { id: 'down1', name: 'نزّل الشيش' }])],
        rules: R,
        schedules: ctx.ans.sched === 'yes' ? [{ time: '07:00', days: '0123456', do: 'up1', cmd: 'ON' }, { time: '18:00', days: '0123456', do: 'down1', cmd: 'ON' }] : []
      };
    }
  },

  aquarium: {
    name: 'حوض سمك ذكي', icon: '🐠', cat: 'garden', level: 2,
    desc: 'حرارة المية ثابتة بالسخان، والنور والفلتر بمواعيد، والأكل بسيرفو، وإنذار لو المية سخنت زيادة.',
    tips: ['مجس DS18B20 المقاوم للمية بيتحط جوه الحوض بعيد عن السخان.', 'الريلاي يشغّل سخان الحوض العادي (عادة 50 إلى 300 وات).', 'علبة الأكل الصغيرة تتلزق على السيرفو، وفتحة صغيرة بتنزّل شوية أكل كل مرة.'],
    questions: [{ id: 'temp', type: 'choice', def: '26', q: 'حرارة المية المناسبة للسمك؟', options: [{ v: '24', label: '24°' }, { v: '26', label: '26° (أغلب سمك الزينة)' }, { v: '28', label: '28°' }] },
      { id: 'feed', type: 'choice', def: 'yes', q: 'تضيف أكّالة أوتوماتيك؟', options: [{ v: 'yes', label: 'أيوه، مرتين في اليوم' }, { v: 'no', label: 'لأ' }] }],
    build(ctx) {
      const T = +ctx.ans.temp;
      const P = [simple('ds18b20', 'wt1', 'مجس حرارة المية', pinOf => [{ type: 'ds18b20', id: 'wt1', name: 'حرارة الحوض', pin: pinOf('DATA'), low: T - 1, high: T + 2, hyst: 0.5 }]),
        relays(ctx, [{ id: 'heat1', name: 'سخان الحوض' }, { id: 'light1', name: 'نور الحوض' }, { id: 'filter1', name: 'الفلتر' }]), buzzer(ctx)];
      const R = [['wt1', 'LOW', 'heat1', 'ON'], ['wt1', 'NORMAL', 'heat1', 'OFF'], ['wt1', 'HIGH', 'heat1', 'OFF'], ['wt1', 'HIGH', 'buzzer1', 'BEEP']];
      const S = [{ time: '08:00', days: '0123456', do: 'light1', cmd: 'ON' }, { time: '20:00', days: '0123456', do: 'light1', cmd: 'OFF' }, { time: '00:00', days: '0123456', do: 'filter1', cmd: 'ON' }];
      if (ctx.ans.feed === 'yes') {
        P.push(simple('servo', 'feed1', 'سيرفو الأكل', pinOf => [{ type: 'servo', id: 'feed1', name: 'أكل السمك', pin: pinOf('SIG'), open: 90, close: 0 }]));
        R.push(['feed1', 'OPEN', 'feed1', 'CLOSE', 800]);
        S.push({ time: '09:00', days: '0123456', do: 'feed1', cmd: 'OPEN' }, { time: '19:00', days: '0123456', do: 'feed1', cmd: 'OPEN' });
      }
      return { parts: P, rules: R, schedules: S };
    },
    needBuzzer: true
  },

  fridge: {
    name: 'مراقبة التلاجة والفريزر', icon: '🧊', cat: 'kitchen', level: 1,
    desc: 'لو الفريزر سخن (الكهربا قطعت أو الباب اتساب مفتوح) يصفّر وتوصلك رسالة قبل الأكل ما يبوظ، وتشوف الحرارة في الأبلكيشن.',
    tips: ['سلك المجس رفيع ويعدي من جوان الباب عادي.', 'حساس الباب المغناطيسي يتلزق على الباب والجزء التاني على جسم التلاجة.', 'حط البوردة فوق التلاجة بعيد عن السخونية اللي ورا.'],
    questions: [{ id: 'kind', type: 'choice', def: 'freezer', q: 'هتراقب إيه؟', options: [{ v: 'freezer', label: 'فريزر (إنذار فوق -10°)' }, { v: 'fridge', label: 'تلاجة (إنذار فوق 8°)' }] }],
    build(ctx) {
      const hi = ctx.ans.kind === 'freezer' ? -10 : 8;
      return {
        parts: [simple('ds18b20', 'ft1', 'مجس الحرارة', pinOf => [{ type: 'ds18b20', id: 'ft1', name: ctx.ans.kind === 'freezer' ? 'حرارة الفريزر' : 'حرارة التلاجة', pin: pinOf('DATA'), high: hi, hyst: 2, notify: true }]),
          simple('reed', 'fdoor1', 'حساس الباب', pinOf => [{ type: 'door', id: 'fdoor1', name: 'باب التلاجة', pin: pinOf('W1'), pullup: true }]), buzzer(ctx)],
        rules: [['ft1', 'HIGH', 'buzzer1', 'ALARM'], ['ft1', 'NORMAL', 'buzzer1', 'OFF']]
      };
    },
    needBuzzer: true
  },

  stairs: {
    name: 'نور سلم أو طرقة بالحركة', icon: '🪜', cat: 'home', level: 1,
    desc: 'حساس حركة تحت وحساس فوق: النور يولّع أول ما حد يقرب من أي ناحية، ويطفي لوحده بعد ما يعدي.',
    tips: ['حط كل حساس على ارتفاع مترين تقريبًا وبيبص على أول السلم.', 'لف المسمار اللي على حساس الحركة (Time) للآخر عكس عقارب الساعة عشان التوقيت يبقى من البوردة.'],
    questions: [{ id: 'mins', type: 'choice', def: '1', q: 'النور يفضل والع قد إيه بعد آخر حركة؟', options: [{ v: '0.5', label: 'نص دقيقة' }, { v: '1', label: 'دقيقة' }, { v: '3', label: '3 دقايق' }] }],
    build(ctx) {
      const ms = Math.round(+ctx.ans.mins * 60000);
      return {
        parts: [simple('pir', 'pirdn', 'حساس تحت', pinOf => [{ type: 'pir', id: 'pirdn', name: 'حركة تحت', pin: pinOf('OUT'), timeout: ms }]),
          simple('pir', 'pirup', 'حساس فوق', pinOf => [{ type: 'pir', id: 'pirup', name: 'حركة فوق', pin: pinOf('OUT'), timeout: ms }]),
          relays(ctx, [{ id: 'slight1', name: 'نور السلم' }])],
        rules: [['pirdn', 'ON', 'slight1', 'ON'], ['pirup', 'ON', 'slight1', 'ON'], ['pirdn', 'OFF', 'slight1', 'OFF'], ['pirup', 'OFF', 'slight1', 'OFF']]
      };
    }
  },

  attendance: {
    name: 'حضور وانصراف بالكارت', icon: '🪪', cat: 'work', level: 1,
    desc: 'لمحل أو ورشة أو سنتر دروس: كل واحد يقرّب كارته، البازر يأكد، والحضور يتسجل في الأبلكيشن ويوصل على تيليجرام بالاسم والوقت.',
    tips: ['أي كارت بيتسجل برقمه. لو عايز ترفض الكروت الغريبة، سجّل كروت الموظفين من صفحة الجهاز، والغريب هيصفّر 3 مرات.', 'من صفحة الأحداث في الأبلكيشن تقدر تصدّر الحضور كملف Excel (CSV).', 'حط القارئ ورا لوح أكريليك أو خشب رفيع، بيقرا من خلالهم.'],
    questions: [],
    build(ctx) {
      return {
        parts: [simple('rc522', 'card1', 'قارئ الكروت', pinOf => [{ type: 'rfid', id: 'card1', name: 'كارت الحضور', ss: pinOf('SDA'), rst: pinOf('RST'), allowed: [], notify: true }]), buzzer(ctx)],
        rules: [['card1', 'CARD', 'buzzer1', 'BEEP:1'], ['card1', 'GRANTED', 'buzzer1', 'BEEP:1'], ['card1', 'DENIED', 'buzzer1', 'BEEP:3']]
      };
    },
    needBuzzer: true
  },

  panic: {
    name: 'زرار طوارئ لكبار السن', icon: '🆘', cat: 'security', level: 1,
    desc: 'زرار جنب السرير أو في الحمام: ضغطة واحدة تصفّر في البيت وتبعت رسالة فورًا لكل العيلة على الموبايل وتيليجرام، وضغطة طويلة توقف الإنذار.',
    tips: ['استخدم زرار كبير ملون سهل يتلاقى في الضلمة.', 'فعّل ntfy من صفحة الجهاز وخلي كل العيلة مشتركين في نفس القناة.', 'ممكن تحط أكتر من زرار على نفس البوردة (حمام، أوضة نوم).'],
    questions: [{ id: 'light', type: 'choice', def: 'no', q: 'تولّع نور كمان وقت الطوارئ؟', options: [{ v: 'no', label: 'لأ' }, { v: 'yes', label: 'أيوه، نور الطرقة' }] }],
    build(ctx) {
      const P = [simple('button', 'sos1', 'زرار الطوارئ', pinOf => [{ type: 'button', id: 'sos1', name: 'طوارئ', pin: pinOf('S'), pullup: true, notify: true }]), buzzer(ctx)];
      const R = [['sos1', 'PRESS', 'buzzer1', 'ALARM'], ['sos1', 'LONG', 'buzzer1', 'OFF']];
      if (ctx.ans.light === 'yes') { P.push(relays(ctx, [{ id: 'sosl1', name: 'نور الطوارئ' }])); R.push(['sos1', 'PRESS', 'sosl1', 'ON'], ['sos1', 'LONG', 'sosl1', 'OFF']); }
      return { parts: P, rules: R };
    },
    needBuzzer: true
  },

  bathroom: {
    name: 'حمام ذكي (شفاط ونور)', icon: '🚿', cat: 'home', level: 1,
    desc: 'الشفاط يشتغل لوحده لما الرطوبة تعلى (وقت الشاور) ويقف لما الجو ينشف، والنور يولّع بالحركة.',
    tips: ['حساس الرطوبة بعيد عن الدش مباشرة، والبوردة برا الحمام أو في علبة مقفولة.', 'الشفاط والنور 220V على الريلاي، والتوصيل يعمله كهربائي.'],
    questions: [{ id: 'hum', type: 'choice', def: '70', q: 'الشفاط يشتغل من رطوبة كام؟', options: [{ v: '60', label: '60%' }, { v: '70', label: '70%' }, { v: '80', label: '80%' }] }],
    build(ctx) {
      return {
        parts: [simple('dht22', 'bh1', 'حساس الرطوبة', pinOf => [{ type: 'dht22', id: 'bh1', name: 'رطوبة الحمام', pin: pinOf('OUT'), watch: 'humidity', high: +ctx.ans.hum, hyst: 8 }]),
          simple('pir', 'bpir1', 'حساس الحركة', pinOf => [{ type: 'pir', id: 'bpir1', name: 'حركة الحمام', pin: pinOf('OUT'), timeout: 180000 }]),
          relays(ctx, [{ id: 'bfan1', name: 'الشفاط' }, { id: 'blight1', name: 'نور الحمام' }])],
        rules: [['bh1', 'HIGH', 'bfan1', 'ON'], ['bh1', 'NORMAL', 'bfan1', 'OFF', 120000], ['bpir1', 'ON', 'blight1', 'ON'], ['bpir1', 'OFF', 'blight1', 'OFF']]
      };
    }
  },

  airq: {
    name: 'جودة هوا الأوضة أو الورشة', icon: '🌬️', cat: 'home', level: 2,
    desc: 'حرارة ورطوبة وضغط الجو، وحساس غاز ودخان: الشفاط يشتغل لوحده لما الهوا يتقل، وكل القرايات في الأبلكيشن و Home Assistant.',
    tips: ['مناسب للورشة (لحام، دهانات)، والمطبخ، وأوضة فيها دفاية غاز.', 'حساس MQ-2 محتاج 24 ساعة شغال أول مرة عشان يثبت.'],
    questions: [],
    build(ctx) {
      return {
        parts: [simple('bme280', 'air1', 'حساس الجو BME280', pinOf => [{ type: 'bme280', id: 'air1', name: 'جو الأوضة', sda: pinOf('SDA'), scl: pinOf('SCL') }]),
          simple('mq2', 'smk1', 'حساس الغاز والدخان', pinOf => [{ type: 'gas', id: 'smk1', name: 'غاز ودخان', pin: pinOf('AO'), high: 35, hyst: 8 }]),
          relays(ctx, [{ id: 'exh1', name: 'الشفاط' }]), buzzer(ctx)],
        rules: [['smk1', 'HIGH', 'exh1', 'ON'], ['smk1', 'HIGH', 'buzzer1', 'BEEP'], ['smk1', 'NORMAL', 'exh1', 'OFF', 60000]]
      };
    },
    needBuzzer: true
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
