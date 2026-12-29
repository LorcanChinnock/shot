# Re-shooting the home page footage

The home page shows real recordings of Shot with the made-up Acme Support app (`../../docs/demo`). Nothing on it is drawn to look like Shot.

| Clip | Driver script | Take | Cut by | Shows |
| --- | --- | --- | --- | --- |
| `home/capture`, `home/editor`, `home/paste` | `takes/hero-smooth.txt` | `hero3.mov` | `planes.sh` | The three planes on the first screen: capture, mark up, paste into a chat |
| `features/record` | `takes/record-smooth.txt` | `record4.mov` | `features.sh` | Record an area |
| `features/trim` | `takes/trim-smooth.txt` | `trim4.mov` | `features.sh` | Draw on a recording, trim, export a GIF |
| `features/find` | `takes/find-smooth.txt` | `find4.mov` | `features.sh` | Search the library |
| `features/scroll` | `takes/scroll-smooth.txt`, `takes/scroll-done-smooth.txt` | `scroll5.mov`, `scroll5b.mov` | `features.sh` | Scrolling capture |

The takes live in `~/Movies/shot-site-takes` (set `SHOT_TAKES` to use another folder). `../public/media/chat/marked.webp` is the marked-up capture exported during the hero take.

## Build the tools

```sh
mkdir -p ../../build/studio
swiftc -O record.swift -o ../../build/studio/record
swiftc -O drive.swift -o ../../build/studio/drive
swiftc -O backdrop.swift -o ../../build/studio/backdrop
```

- `record` records a region of the screen with ScreenCaptureKit into ProRes, at the display's full Retina size and 60 fps.
- `drive` plays a script of `move`, `click`, `drag`, `key`, `type`, `scroll`, `wait`, `shell` and `mark` lines, gliding the pointer like a hand. `mark` prints the time since the start, and `shell` runs a command and waits for it. `take.sh` runs the driver from the repository root, so a take's `shell` lines can use paths such as `scripts/shotdev-open.sh`. `drive windows` lists windows and where they are.
- `backdrop` covers the desktop with a plain grey for the length of a take (600 seconds unless you give another number).

## Record

1. Run ShotDev (`make run`) and the demo app (`cd docs/demo && swift run ShotDemo --scene ticket,chat --appearance light`; `--scene dashboard` for `record`, `--scene article` for `scroll`). Use a 1920 × 1243 pt display, as the driver scripts click fixed points.
2. Start `../../build/studio/backdrop &` so nothing else on the desktop shows.
3. Run `./take.sh hero3 hero-smooth.txt`. It starts the recorder, plays the script, stops the recorder, and saves `hero3.mov` and the marks to `hero3.marks`. `REGION_X`, `REGION_Y`, `REGION_W` and `REGION_H` set the recorded region in points (240, 200, 1440 by 780 unless set).

## Cut

```sh
./planes.sh                        # the three planes, from hero3.mov
./planes.sh ~/Movies/shot-site-takes/hero3.mov ../public/media/home editor   # one plane
./features.sh                      # every feature clip
./features.sh ../public/media/features trim                                   # one clip
```

`ramp.py` speeds the take up between actions: pointer travel runs 2.2 times as fast and pauses 3 times, while clicks, typing and drags stay at real speed. It reads the driver script and the take's marks to know which is which. Each cut is encoded as AV1, HEVC and H.264 at 1600px and 800px wide, with a WebP poster from its first frame. The scripts need `ffmpeg` with SVT-AV1 and x265, and `cwebp`.

A new take lands at different times, so check the `from` and `to` times and crops in `planes.sh` and `features.sh` against the new marks. `features.sh` writes each clip's cut marks next to the takes (`record-cut.marks` and the rest): update the step chips' `at` times in `src/pages/index.astro` to match.

The site shows only the window in each clip. After a new cut, measure the window's left, top, width, height and corner radius in the 1600px clip and update its `frame` in `src/pages/index.astro` or `src/components/site/HeroStack.astro`. Stay 2 px inside the window's edge, and check the corners at phone width, where the 800px clip is softer.

## Size budget

Visitors download under 2 MB before they touch anything. The first plane loads with the page and the feature clips wait for the visitor to act, so `home/capture` sets most of it: about 900 KB on a desktop and 630 KB on a phone, posters included.
