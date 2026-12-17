import json, pathlib, subprocess, sys

studio = pathlib.Path(__file__).resolve().parent
site = studio.parent
media = site / 'public' / 'media' / 'chat'
data = site / 'src' / 'data' / 'footage.json'
takes = pathlib.Path(sys.argv[1]).resolve()
camera = takes / 'camera'
FPS = 30
CRF = 28
PHONE_HERO_CRF = 31
REST_AT = 1.0

def keys(*rows):
    return [dict(t=t, x=x, y=y, w=w) for t, x, y, w in rows]

def shot(start, end, speed, *rows):
    return {'from': start, 'to': end, 'speed': speed, 'keys': keys(*rows)}

clips = {
    'hero': ('take1', [], [
        shot(7.15, 8.7, 1.0, (7.15, 970, 610, 860), (8.7, 970, 610, 860)),
        shot(8.7, 11.9, 1.3, (8.7, 970, 610, 860), (10.2, 480, 965, 940), (11.9, 470, 970, 900)),
        shot(12.4, 26.8, 1.6, (12.4, 960, 450, 1200), (14.0, 960, 450, 1200), (15.2, 880, 400, 760), (16.6, 880, 400, 760), (17.6, 900, 430, 900), (19.0, 840, 530, 680), (20.6, 840, 530, 680), (21.6, 900, 430, 900), (23.0, 910, 530, 680), (24.8, 910, 530, 680), (26.0, 960, 450, 1200), (26.8, 960, 450, 1200)),
        shot(27.4, 33.0, 1.0, (27.4, 1100, 640, 1500), (28.8, 1340, 700, 960), (30.4, 1452, 640, 720), (33.0, 1452, 630, 680)),
    ], [
        shot(7.15, 8.7, 1.0, (7.15, 978, 613, 520), (8.7, 978, 613, 520)),
        shot(8.7, 11.9, 1.3, (8.7, 978, 613, 520), (10.2, 180, 1030, 380), (11.9, 180, 1030, 370)),
        shot(12.4, 26.8, 1.6, (12.4, 960, 460, 620), (14.0, 960, 460, 620), (15.2, 870, 390, 420), (16.6, 870, 390, 420), (17.6, 880, 420, 480), (19.0, 830, 500, 380), (20.6, 830, 500, 380), (21.6, 850, 430, 440), (23.0, 930, 540, 420), (24.8, 930, 540, 420), (26.0, 1180, 420, 720), (26.8, 1180, 420, 720)),
        shot(27.4, 33.0, 1.0, (27.4, 1452, 640, 520), (28.8, 1452, 700, 460), (30.4, 1452, 620, 420), (33.0, 1452, 610, 400)),
    ], 9.6),
    'record': ('take2', [['Pick the area', 2.8], ['Record', 9.4], ['Copied', 16.2]], [
        shot(2.8, 9.4, 1.15, (2.8, 960, 782, 1440), (4.4, 960, 782, 1440), (5.8, 1050, 580, 1040), (7.6, 1050, 580, 1040), (9.4, 1056, 590, 940)),
        shot(9.4, 15.2, 1.0, (9.4, 1056, 590, 940), (11.2, 1070, 560, 820), (13.8, 1080, 560, 820), (15.2, 1100, 640, 940)),
        shot(16.2, 20.4, 1.2, (16.2, 960, 640, 1700), (17.6, 500, 950, 900), (20.4, 470, 960, 860)),
    ], [
        shot(2.8, 9.4, 1.15, (2.8, 960, 640, 950), (4.4, 960, 640, 950), (5.8, 1056, 560, 780), (9.4, 1056, 560, 780)),
        shot(9.4, 15.2, 1.0, (9.4, 1056, 560, 780), (11.2, 1150, 580, 620), (13.8, 1180, 580, 620), (15.2, 1150, 620, 660)),
        shot(16.2, 20.4, 1.2, (16.2, 700, 800, 800), (17.6, 170, 1090, 360), (20.4, 170, 1090, 350)),
    ], 11.0),
    'trim': ('take3b', [['Draw', 3.0], ['Trim', 8.6], ['Play', 11.8], ['GIF', 15.4]], [
        shot(3.0, 8.6, 1.15, (3.0, 960, 530, 1280), (4.6, 960, 530, 1280), (6.2, 1200, 470, 760), (8.6, 1200, 470, 720)),
        shot(8.6, 11.6, 1.0, (8.6, 960, 700, 1240), (11.6, 960, 720, 1180)),
        shot(11.8, 15.2, 1.0, (11.8, 960, 530, 1200), (15.2, 960, 520, 1120)),
        shot(15.4, 19.4, 1.0, (15.4, 960, 540, 1280), (16.4, 960, 540, 1280), (18.0, 1140, 540, 1190), (19.4, 1150, 540, 1180)),
    ], [
        shot(3.0, 8.6, 1.15, (3.0, 1060, 540, 800), (4.6, 1060, 540, 800), (6.2, 1270, 490, 420), (8.6, 1270, 490, 420)),
        shot(8.6, 11.6, 1.0, (8.6, 1360, 720, 500), (11.6, 1380, 730, 460)),
        shot(11.8, 15.2, 1.0, (11.8, 1100, 500, 760), (15.2, 1100, 500, 720)),
        shot(15.4, 19.4, 1.0, (15.4, 1200, 540, 700), (16.4, 1200, 540, 700), (18.0, 1300, 540, 520), (19.4, 1300, 540, 500)),
    ], 13.6),
    'find': ('take4', [['Library', 2.6], ['Type', 4.6], ['Found', 8.4]], [
        shot(2.6, 13.4, 1.1, (2.6, 960, 531, 1240), (3.4, 960, 531, 1240), (4.8, 1150, 270, 640), (7.4, 1150, 270, 640), (8.8, 920, 380, 920), (13.4, 920, 370, 860)),
    ], [
        shot(2.6, 13.4, 1.1, (2.6, 960, 531, 780), (3.4, 960, 531, 780), (4.8, 1170, 270, 400), (7.4, 1170, 270, 400), (8.8, 900, 420, 640), (13.4, 880, 410, 600)),
    ], 8.8),
    'scroll': ('take5all', [['Pick', 2.8], ['Scroll', 8.6], ['Done', 21.2]], [
        shot(2.8, 8.6, 1.15, (2.8, 960, 793, 1440), (4.6, 960, 793, 1440), (6.2, 1116, 620, 1340), (8.6, 1116, 620, 1340)),
        shot(8.6, 15.0, 1.1, (8.6, 1116, 620, 1340), (10.2, 1116, 610, 1340), (11.6, 1440, 565, 820), (13.4, 1440, 565, 820), (15.0, 1116, 620, 1340)),
        shot(21.2, 26.0, 1.0, (21.2, 1116, 620, 1340), (23.0, 1116, 620, 1340), (24.4, 520, 950, 1000), (26.0, 500, 960, 940)),
    ], [
        shot(2.8, 8.6, 1.15, (2.8, 960, 640, 960), (8.6, 960, 640, 960)),
        shot(8.6, 15.0, 1.1, (8.6, 960, 640, 960), (10.2, 960, 640, 960), (11.6, 1601, 562, 340), (13.4, 1601, 562, 340), (15.0, 960, 640, 960)),
        shot(21.2, 26.0, 1.0, (21.2, 960, 640, 960), (23.0, 960, 640, 960), (24.4, 170, 1070, 360), (26.0, 170, 1070, 350)),
    ], 9.4),
}

def run(source, plan, out):
    spec = takes / 'spec.json'
    spec.write_text(json.dumps(plan))
    subprocess.run([str(camera), str(source), str(spec), str(out)], check=True)

def ffmpeg(*args):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *map(str, args)], check=True)

def compress(source, out, crf=CRF):
    ffmpeg('-i', source, '-an', '-r', FPS, '-c:v', 'libx264', '-crf', crf, '-preset', 'veryslow', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out)

def still(source, at, out):
    frame = takes / 'frame.png'
    frame.unlink(missing_ok=True)
    ffmpeg('-ss', at, '-i', source, '-frames:v', 1, '-update', 1, frame)
    subprocess.run(['cwebp', '-quiet', '-q', '80', str(frame), '-o', str(out)], check=True)

def pan_down_result(recording, width, height, elapsed):
    result = takes / 'long.mp4'
    ffmpeg('-loop', 1, '-i', takes / 'long.png', '-t', 5, '-r', 30, '-vf', 'crop=1912:3286:0:0', '-pix_fmt', 'yuv420p', result)
    view = 1912 * height / width
    top, bottom = min(view, 3286) / 2, 3286 - min(view, 3286) / 2
    pan = takes / 'pan.mp4'
    run(result, {'width': width, 'height': height, 'scale': 1, 'fade': 0.0001, 'shots': [shot(0, 4.6, 1.0, (0, 956, top, 1912), (0.7, 956, top, 1912), (3.8, 956, bottom, 1912), (4.6, 956, bottom, 1912))]}, pan)
    joined = takes / 'joined.mp4'
    ffmpeg('-i', recording, '-i', pan, '-filter_complex', f'[0:v][1:v]xfade=transition=fade:duration=0.4:offset={elapsed - 0.4}', '-c:v', 'libx264', '-crf', 18, '-pix_fmt', 'yuv420p', joined)
    joined.replace(recording)

def rest_frames():
    for suffix, shots, width, height in (('', clips['hero'][2], 1600, 900), ('-tall', clips['hero'][3], 800, 1000)):
        key = shots[0]['keys'][0]
        out = takes / 'rest.mp4'
        run(takes / f"{clips['hero'][0]}.mov", {'width': width, 'height': height, 'scale': 2, 'fade': 0.0001, 'shots': [shot(REST_AT, REST_AT + 0.1, 1.0, (REST_AT, key['x'], key['y'], key['w']))]}, out)
        still(out, 0, media / f'hero-rest{suffix}.webp')

media.mkdir(parents=True, exist_ok=True)
wanted = sys.argv[2:] or list(clips)
chapters = json.loads(data.read_text()) if data.exists() else {}
for name, (take, marks, wide, tall, poster) in clips.items():
    elapsed, starts = 0.0, []
    for s in wide:
        for label, at in marks:
            if s['from'] <= at < s['to']:
                starts.append({'label': label, 'at': round(elapsed + (at - s['from']) / s['speed'], 2)})
        elapsed += (s['to'] - s['from']) / s['speed']
    if name == 'scroll':
        starts.append({'label': 'Result', 'at': round(elapsed, 2)})
    if name != 'hero':
        chapters[name] = starts
    if name not in wanted:
        continue
    for suffix, shots, width, height in (('', wide, 1600, 900 if name == 'hero' else 1000), ('-tall', tall, 800, 1000)):
        out = takes / f'{name}{suffix}.mp4'
        run(takes / f'{take}.mov', {'width': width, 'height': height, 'scale': 2, 'fade': 0.3, 'shots': shots}, out)
        if name == 'scroll':
            pan_down_result(out, width, height, elapsed)
        compress(out, media / f'{name}{suffix}.mp4', PHONE_HERO_CRF if (name, suffix) == ('hero', '-tall') else CRF)
        if name != 'hero':
            still(media / f'{name}{suffix}.mp4', poster, media / f'{name}{suffix}.webp')
if 'hero' in wanted:
    rest_frames()
data.write_text(json.dumps(chapters, indent=2) + '\n')
print(json.dumps(chapters))
