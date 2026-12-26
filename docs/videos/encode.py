import json, os, subprocess
plan = json.load(open('frames/plan.json'))
NAMES = {'01_ابدأ_من_هنا': '1 ابدأ من هنا', '02_المصمم': '2 المصمم من الفكرة للبوردة', '03_الحرق_من_الموبايل': '3 الحرق من الموبايل بكابل OTG',
         '04_أبلكيشن_بيتي': '4 أبلكيشن بيتي', '05_البوابة_وطرق_الفتح': '5 البوابة DoorKit وكل طرق الفتح', '06_سيرفر_البيت': '6 سيرفر البيت على جهاز قديم أو Raspberry', '07_العلبة_3D': '7 العلبة 3D لكل مشروع', '08_السيرفر_والغرف': '8 السيرفر والغرف', '09_الجديد_في_بيتي_9': '9 الجديد في بيتي 9'}
os.makedirs('out', exist_ok=True)
F = 0.35
for vid, scenes in plan.items():
    parts = []
    for i, (png, d, *clip) in enumerate(scenes):
        part = f'frames/{vid}/{i:02d}.mp4'
        if not (os.path.exists(part) and os.path.getmtime(part) > os.path.getmtime(png)):
            tmp = part.replace('.mp4', '.tmp.mp4')
            vf = f'format=yuv420p,loop=-1:1,trim=duration={d},fade=t=in:st=0:d={F},fade=t=out:st={d - F:.2f}:d={F}'
            src = ['-framerate', '30', '-i', png, '-vf', vf]
            if clip:  # فيلم البيت المجسم (film.py) فوق إطار ثابت
                a, z = clip[0]
                src = ['-framerate', '30', '-start_number', str(a), '-i', 'film/%04d.jpg', '-framerate', '30', '-i', png, '-filter_complex',
                       f"[1:v]loop=-1:1[bg];[0:v]trim=end_frame={z - a},scale=980:1175[f];[bg][f]overlay=50:230:shortest=1,fade=t=in:st=0:d={F},fade=t=out:st={d - F:.2f}:d={F},format=yuv420p"]
            r = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', *src, '-r', '30',
                                '-c:v', 'libx264', '-crf', '20', '-preset', 'veryfast', '-pix_fmt', 'yuv420p', tmp])
            if r.returncode == 0: os.replace(tmp, part)
        parts.append(part)
    lst = f'frames/{vid}/list.txt'
    open(lst, 'w').write(''.join(f"file '{os.path.abspath(p)}'\n" for p in parts))
    out = f'out/SmartNode {NAMES[vid]}.mp4'
    tmp = out.replace('.mp4', '.tmp.mp4')
    r = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', '-movflags', '+faststart', tmp])
    if r.returncode == 0: os.replace(tmp, out)
    print(out, round(os.path.getsize(out) / 1e6, 1), 'MB')
