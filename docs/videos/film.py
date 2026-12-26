import json,subprocess,os,shutil
from playwright.sync_api import sync_playwright
exec(open('/tmp/real.py').read().split('with sync_playwright')[0])
D='/tmp/film'; shutil.rmtree(D,ignore_errors=True); os.makedirs(D)
N=360
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--allow-file-access-from-files'])
    pg=b.new_page(viewport={'width':392,'height':470},device_scale_factor=2); pg.on('pageerror',lambda e:print('ERR',e))
    pg.add_init_script("""(()=>{let t=0,q=[],tm=[],id=1;performance.now=()=>t;Date.now=()=>1.79e12+t;window.requestAnimationFrame=f=>{q.push(f);return id++};window.cancelAnimationFrame=()=>{};
      window.setTimeout=(f,d=0)=>{tm.push([t+d,f]);return id++};window.__step=d=>{t+=d;const r=tm.filter(x=>x[0]<=t);tm=tm.filter(x=>x[0]>t);r.forEach(x=>x[1]());const k=q;q=[];k.forEach(f=>f(t));};})()""")
    pg.goto('file:///home/claude/SmartNode_v3/designer/house.html')
    pg.add_style_tag(content='body{background:linear-gradient(#0c1838,#223a66)!important}')
    K=[(x['k'],x['fx'],r['id']) for r in rooms for x in r['items']]
    pg.evaluate("__step(33)"); pg.evaluate(f"snLoad({json.dumps({'rooms':rooms})})"); pg.evaluate("snHour(17)")
    sky="h=>{const m=(a,b,p)=>a.map((v,i)=>Math.round(v+(b[i]-v)*p));const p=Math.max(0,Math.min(1,(h-17)/2.6));const e=1-Math.abs(p-.4)*1.4;const a=m([47,124,201],[8,18,44],p),c=m(m([165,213,239],[30,54,98],p),[255,138,87],Math.max(0,e)*.75);document.body.style.setProperty('background',`linear-gradient(rgb(${a}),rgb(${c}))`,'important')}"
    st={}
    order=[k for k in K if k[1]!='gate']
    for f in range(N):
        s=f/30
        if s<5.5: h=17+s*.62; pg.evaluate(f"snHour({h});({sky})({h})")
        n=int((s-3)/.3) if s>3 else 0
        for k in order[:max(0,n)]:
            if k[0] not in st: st[k[0]]=[1,None]; pg.evaluate(f"snState({json.dumps(st)})")
        if f==195: pg.evaluate("snFocus('الصالة')")
        if f==270: pg.evaluate("snState({'2':1});snFocus('الجراج')") if False else pg.evaluate("snFocus('الجراج')")
        if f==285: st[[k for k in K if k[1]=='gate'][0][0]]=[1,None]; pg.evaluate(f"snState({json.dumps(st)})")
        pg.evaluate("__step(33.33)")
        pg.screenshot(path=f'{D}/{f:04d}.jpg',type='jpeg',quality=92)
    b.close()
