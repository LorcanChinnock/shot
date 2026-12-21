#!/usr/bin/env python3
import os
import subprocess
import sys

TRAVEL_SPEED = 2.2
WAIT_SPEED = 3.0
ACTION_SPEED = 1.0
FRAME = 1 / 60


def timeline(script, marks, offset):
    steps = []
    clock = 0.0
    anchors = dict(marks)
    for line in open(script):
        words = line.split()
        if not words:
            continue
        verb, numbers = words[0], [float(w) for w in words[1:] if w.replace('.', '', 1).isdigit()]
        if verb == 'mark' and words[1] in anchors:
            clock = anchors[words[1]]
            continue
        if verb == 'move':
            length, speed = numbers[2] / 1000, TRAVEL_SPEED
        elif verb == 'wait':
            length, speed = numbers[0] / 1000, WAIT_SPEED
        elif verb == 'drag':
            length, speed = (160 + numbers[2] + 220) / 1000, ACTION_SPEED
        elif verb in ('click', 'key'):
            length, speed = 0.12, ACTION_SPEED
        elif verb == 'type':
            length, speed = float(words[1]) * len(' '.join(words[2:])) / 1000, ACTION_SPEED
        elif verb == 'scroll':
            length, speed = max(2, int(float(words[2]) / 16)) * 0.016, ACTION_SPEED
        else:
            continue
        steps.append((clock + offset, clock + offset + length, speed))
        clock += length
    return steps


def main():
    take, start, end, crop, out = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4], sys.argv[5]
    script = os.environ['TAKE_SCRIPT']
    offset = float(os.environ.get('TAKE_OFFSET', '1.22'))
    marks = []
    for words in (line.split() for line in open(take.rsplit('.', 1)[0] + '.marks')):
        try:
            marks.append((words[0], float(words[1])))
        except (IndexError, ValueError):
            pass
    pieces = []
    cursor = start
    for a, b, speed in timeline(script, marks, offset):
        a, b = max(a, start), min(b, end)
        if b <= a:
            continue
        if a > cursor:
            pieces.append((cursor, a, ACTION_SPEED))
        pieces.append((a, b, speed))
        cursor = b
    if cursor < end:
        pieces.append((cursor, end, ACTION_SPEED))
    merged = []
    for piece in pieces:
        if merged and merged[-1][2] == piece[2] and abs(merged[-1][1] - piece[0]) < 1e-6:
            merged[-1] = (merged[-1][0], piece[1], piece[2])
        else:
            merged.append(piece)
    parts = [
        f"[0:v]trim=start={a:.4f}:end={b:.4f},setpts=(PTS-STARTPTS)/{speed},crop={crop},fps=60[s{i}]"
        for i, (a, b, speed) in enumerate(merged)
    ]
    graph = ";".join(parts) + ";" + "".join(f"[s{i}]" for i in range(len(merged))) + f"concat=n={len(merged)}:v=1:a=0[v]"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", take, "-filter_complex", graph, "-map", "[v]",
                    "-c:v", "prores_ks", "-profile:v", "1", out], check=True)
    kept = sum((b - a) / s for a, b, s in merged)
    print(f"{os.path.basename(out)}: {end - start:.1f}s -> {kept:.1f}s")
    for name, at in marks:
        moment = at + offset
        if not start <= moment <= end:
            continue
        elapsed = 0.0
        for a, b, speed in merged:
            if moment >= b:
                elapsed += (b - a) / speed
            else:
                elapsed += max(0.0, moment - a) / speed
                break
        print(f"MARK {name} {elapsed:.2f}")


main()
