# -*- coding: utf-8 -*-
# بيرسم كل مشهد صورة 1080x1920 (موبايل بالطول) بـ Chrome، وبعدين ffmpeg يعمل الفيديو
import html, os, subprocess, sys, json
from scenes import VIDEOS

ROOT = '/home/claude/vid2'
FR = f'{ROOT}/frames'
os.makedirs(FR, exist_ok=True)

CSS = f'''
@font-face{{font-family:Cairo;src:url({ROOT}/fonts/Cairo-Regular.ttf);font-weight:400}}
@font-face{{font-family:Cairo;src:url({ROOT}/fonts/Cairo-SemiBold.ttf);font-weight:600}}
@font-face{{font-family:Cairo;src:url({ROOT}/fonts/Cairo-Bold.ttf);font-weight:700}}
@font-face{{font-family:Cairo;src:url({ROOT}/fonts/Cairo-ExtraBold.ttf);font-weight:800}}
*{{box-sizing:border-box;margin:0;padding:0}}
html,body{{width:1080px;height:1920px;overflow:hidden}}
body{{font-family:Cairo,sans-serif;color:#eef4fb;direction:rtl;
 background:radial-gradient(900px 700px at 110% -5%,rgba(11,95,217,.55),transparent 60%),radial-gradient(800px 700px at -15% 45%,rgba(22,192,98,.32),transparent 60%),radial-gradient(900px 700px at 50% 120%,rgba(242,104,60,.28),transparent 60%),#07111f;
 position:relative}}
.top{{position:absolute;top:60px;right:64px;left:64px;display:flex;align-items:center;gap:20px}}
.logo{{width:84px;height:84px;border-radius:24px;background:linear-gradient(135deg,#16c062,#0b5fd9);display:flex;align-items:center;justify-content:center;font-size:46px;box-shadow:0 12px 30px rgba(11,95,217,.35)}}
.series{{font-size:30px;font-weight:700;color:#9fb0c3}}
.vt{{font-size:38px;font-weight:800;line-height:1.25}}
.step{{margin-inline-start:auto;font-size:30px;font-weight:800;background:rgba(255,255,255,.1);border:2px solid rgba(255,255,255,.18);border-radius:999px;padding:6px 22px;direction:ltr}}
.phone{{position:absolute;top:196px;left:50%;transform:translateX(-50%);width:540px;height:1166px;border-radius:64px;background:#0b1422;border:12px solid #1d2a3d;box-shadow:0 40px 90px rgba(0,0,0,.55),0 0 0 2px rgba(255,255,255,.08);overflow:hidden}}
.phone img{{width:100%;height:100%;object-fit:cover;object-position:top}}
.wide{{position:absolute;top:330px;left:50px;right:50px;border-radius:34px;overflow:hidden;border:3px solid rgba(255,255,255,.14);box-shadow:0 40px 90px rgba(0,0,0,.55)}}
.wide img{{width:100%;display:block}}
.cap{{position:absolute;left:54px;right:54px;bottom:70px;background:rgba(10,20,34,.88);border:2px solid rgba(255,255,255,.14);border-radius:40px;padding:34px 44px;box-shadow:0 24px 60px rgba(0,0,0,.45)}}
.cap h3{{font-size:46px;font-weight:800;color:#5ee39a;margin-bottom:6px}}
.cap p{{font-size:40px;font-weight:600;line-height:1.55}}
.clip{{position:absolute;top:226px;left:46px;width:988px;height:1183px;border-radius:44px;border:4px solid rgba(255,255,255,.2);box-shadow:0 40px 90px rgba(0,0,0,.55);background:#0c1838}}
.center{{position:absolute;top:0;bottom:0;left:70px;right:70px;display:flex;flex-direction:column;justify-content:center}}
.big{{font-size:150px;line-height:1;margin-bottom:40px}}
.t1{{font-size:84px;font-weight:800;line-height:1.25;margin-bottom:30px}}
.t2{{font-size:46px;font-weight:600;line-height:1.6;color:#c9d6e4}}
.lh{{font-size:68px;font-weight:800;margin-bottom:46px;line-height:1.3}}
.li{{font-size:44px;font-weight:600;line-height:1.5;background:rgba(255,255,255,.07);border:2px solid rgba(255,255,255,.12);border-radius:30px;padding:24px 34px;margin-bottom:22px}}
.links div{{font-size:38px;font-weight:700;background:rgba(255,255,255,.07);border-radius:24px;padding:18px 30px;margin-bottom:18px}}
.next{{margin-top:50px;font-size:42px;font-weight:800;color:#5ee39a}}
.ltr{{direction:ltr;unicode-bidi:isolate;display:inline-block;color:#7cc4ff}}
'''

def e(s): return html.escape(s)

def frame(video_title, idx, total, sc):
    kind = sc[0]
    top = f'<div class="top"><div class="logo">🏠</div><div><div class="series">شرح SmartNode</div><div class="vt">{e(video_title)}</div></div><div class="step">{idx}/{total}</div></div>'
    if kind == 'title':
        _, emo, t1, t2 = sc
        body = f'<div class="center"><div class="big">{emo}</div><div class="t1">{e(t1)}</div><div class="t2">{e(t2)}</div></div>'
        top = f'<div class="top"><div class="logo">🏠</div><div><div class="series">شرح SmartNode</div><div class="vt">{e(video_title)}</div></div></div>'
    elif kind in ('shot', 'wide'):
        _, img, h, p = sc
        src = f'{ROOT}/shots/{img}' + ('' if '.' in img else '.png')
        media = f'<div class="phone"><img src="file://{src}"></div>' if kind == 'shot' else f'<div class="wide"><img src="file://{src}"></div>'
        body = media + f'<div class="cap"><h3>{e(h)}</h3><p>{e(p)}</p></div>'
    elif kind == 'clip':
        _, rng, h, p = sc
        body = f'<div class="clip"></div><div class="cap"><h3>{e(h)}</h3><p>{e(p)}</p></div>'
    elif kind == 'list':
        _, h, items = sc
        body = f'<div class="center"><div class="lh">{e(h)}</div>' + ''.join(f'<div class="li">{e(x)}</div>' for x in items) + '</div>'
    elif kind == 'end':
        _, h, lines, nxt = sc
        def ln(x):
            if ' = ' in x:
                lab, url = x.split(' = ', 1)
                return f'<div>{e(lab)}<br><span class="ltr">{e(url)}</span></div>'
            return f'<div>{e(x)}</div>'
        body = f'<div class="center"><div class="big">✅</div><div class="lh">{e(h)}</div><div class="links">' + ''.join(ln(x) for x in lines) + f'</div><div class="next">{e(nxt)}</div></div>'
    return f'<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><style>{CSS}</style></head><body>{top}{body}</body></html>'

def words(sc):
    k = sc[0]
    if k == 'title': return len((sc[2] + ' ' + sc[3]).split())
    if k in ('shot', 'wide', 'clip'): return len((sc[2] + ' ' + sc[3]).split())
    if k == 'list': return len((sc[1] + ' ' + ' '.join(sc[2])).split())
    return len((sc[1] + ' ' + ' '.join(sc[2]) + ' ' + sc[3]).split())

plan = json.load(open(f'{FR}/plan.json')) if os.path.exists(f'{FR}/plan.json') else {}
only = sys.argv[1:]  # ممكن ترسم فيديو واحد
for vid, (title, scenes) in VIDEOS.items():
    if only and vid not in only: continue
    os.makedirs(f'{FR}/{vid}', exist_ok=True)
    total = len(scenes)
    plan[vid] = []
    for i, sc in enumerate(scenes, 1):
        out = f'{FR}/{vid}/{i:02d}.png'
        tmp = f'{FR}/_s.html'
        open(tmp, 'w').write(frame(title, i, total, sc))
        subprocess.run(['google-chrome', '--headless=new', '--no-sandbox', '--disable-gpu', '--hide-scrollbars', '--virtual-time-budget=2500',
                        '--window-size=1080,1920', f'--screenshot={out}', 'file://' + tmp], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        # مدة المشهد: وقت كفاية للقراية (حوالي 2.6 كلمة في الثانية) + ثانيتين للصورة
        dur = max(4.5, min(12.0, 2.0 + words(sc) / 2.6))
        if sc[0] == 'title': dur = max(dur, 5.0)
        if sc[0] == 'clip': plan[vid].append((out, round((sc[1][1] - sc[1][0]) / 30, 2), sc[1]))
        else: plan[vid].append((out, round(dur, 2)))
    print(vid, total, 'scenes', round(sum(x[1] for x in plan[vid]), 1), 's')
json.dump(plan, open(f'{FR}/plan.json', 'w'), ensure_ascii=False, indent=1)
