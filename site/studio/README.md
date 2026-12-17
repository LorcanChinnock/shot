# Re-shooting the home page footage

The home page shows real recordings of Shot with the made-up Acme Support app (`../../docs/demo`). Nothing on it is drawn to look like Shot.

| Clip | Driver script | Take | Shows |
| --- | --- | --- | --- |
| `hero` | `takes/hero.txt` | `take1.mov` | Capture, mark up, paste into a chat |
| `record` | `takes/record.txt` | `take2.mov` | Record an area |
| `trim` | `takes/trim.txt` | `take3b.mov` | Draw on a recording, trim, export a GIF |
| `find` | `takes/find.txt` | `take4.mov` | Search the library |
| `scroll` | `takes/scroll.txt`, `takes/scroll-done.txt` | `take5all.mov`, `long.png` | Scrolling capture |

`marked.webp` is the marked-up capture exported during the hero take.

## Record

1. Run ShotDev (`make run`) and the demo app (`cd docs/demo && swift run ShotDemo --scene ticket,chat --appearance light`; `--scene dashboard` for `record`, `--scene article` for `scroll`). Use a 1920 × 1243 pt display, as the driver scripts click fixed points.
2. Build the driver with `swiftc -O drive.swift -o drive`. `./drive windows` lists windows and where they are.
3. Start a screen recording with `screencapture -v take1.mov`, run `./drive takes/hero.txt`, then stop it. The driver prints the time of each `mark`.
4. For `scroll`, record `scroll.txt` and `scroll-done.txt` as two files, join them into `take5all.mov` with `ffmpeg -f concat`, and save the scrolling capture Shot made as `long.png`.

## Render

Put the takes, `long.png` and the built camera in one folder, then run the render script against it:

```sh
swiftc -O camera.swift -o ~/takes/camera
python3 render.py ~/takes          # every clip
python3 render.py ~/takes trim     # one clip
```

It writes the videos and stills to `../public/media/chat/` and the clips' step times to `../src/data/footage.json`. It needs `ffmpeg` and `cwebp`.

The camera moves are the `clips` table in `render.py`: for each shot, the source times, the speed, and where the frame is at each moment (in screen points), once for the wide clip and once for the tall one phones get. A new take lands at different times, so update `from`, `to` and the `marks` to match the driver's printed times.

The dashed box on the first screen (`.target` in `src/components/chat/Film.astro`) is placed by hand over the order in `hero-rest.webp`. Check it still lines up.

## Size budget

Visitors download under 2 MB before they touch anything. Phones play the tall hero by themselves, so keep `hero-tall.mp4` under 1.4 MB.
