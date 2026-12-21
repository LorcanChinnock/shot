# The site's design

The site is **Shot's job pulled apart**. On the first screen the capture overlay, the editor and the pasted result hang one behind the other on Shot yellow, and scrolling presses them back into one picture. Everything below is real footage of Shot, a few plain answers and the install steps.

The styles are one file, `src/styles/site.css`, and the shared layout is `src/layouts/Site.astro`. The pieces are in `src/components/site/`.

Until the second build PR lands, the guide, What's new, privacy, compare, press and not-found pages still use the old chat look (`layouts/Base.astro`, `styles/global.css`, `styles/chat.css`, `components/chat/`). Those files go once nothing uses them.

## Mood

**A cutting mat on yellow.** The ground is Shot yellow with a fine ink dot grid. Ink type, ink controls, and white call-out boxes with thick ink borders, numbered ink discs and real key caps. The footage floats over it with deep, soft shadows. Nothing is drawn to look like the app.

## Palette

- Light and dark follow the system setting. There's no toggle.
- Light: yellow ground `#FFD43B`, ink `#141414` for type and controls, white `#FFFFFF` for call-outs and cards, dots at 16% ink.
- Dark: ground `#1B1A15`, text `#EDEBE4`, headings and controls turn yellow, dots at 13% yellow.
- The install section is ink in both themes, with yellow headings and a yellow command field.
- Yellow is the only accent.

## Type

- Headings are **Bricolage Grotesque 800**, self-hosted in `public/fonts/` under the SIL Open Font License (`BricolageGrotesque-OFL.txt`). The first screen's headline runs 64 to 120px with tight tracking.
- Body text is the system font at 17px. Commands are SF Mono.
- There's no other web font.

## Shape

- Call-outs, step chips, questions and cards have 3px ink borders.
- Controls are pills: the command field with its Copy button, Download Shot, and Get Shot, free on a phone.
- The footage tilts in 3D: the first screen's planes at `rotateX(52deg) rotateZ(-34deg)`, the feature clips a few degrees towards the text.
- Everything you can press is at least 44px tall, except links inside a sentence.
- Focus is a 3px outline in the surface's text colour (`--focus`).

## The shared pieces

- **Header** (`Site.astro`): the logo and Guide, What's new, Compare and GitHub, on the yellow. Below 420px, Compare drops out; there's no menu button.
- **Footer** (`Site.astro`): the LC_ mark and "Made by Lorcan", linking to lorcanchinnock.com, "Not affiliated with Apple", and one row of links.
- **First screen** (`HeroStack.astro`, `Plane.astro`, `scripts/home.ts`): "Grab it. Mark it. Paste it.", the free line, Download Shot and the command. The three planes each carry a numbered call-out with the keys that do it. `fitRig()` scales the stack to fill the right of the screen on a desktop and the full width under the text on a phone, and on a sideways phone it sits beside the text. Scrolling presses the planes together over 140% of the screen height. A press on the stack stops or starts the footage.
- **Footage on the first screen**: the first clip loads with the page, and each next one loads while the one before plays. After the last, the planes hop 3, 2, 1 and fade back to their first frames, then it plays again. Under Reduce Motion it doesn't start by itself and plays once when pressed.
- **Feature clips** (`Feature.astro`): a tilted, looping recording with one chip per step, each with its own progress line. Clips load only after the visitor scrolls, touches or presses a key, and play while on screen. There's no pause button: a press on the clip stops or starts it, and a chip jumps to its step.
- **Clips** (`Clip.astro`): AV1, then HEVC, then H.264, at 1600px on a desktop and 800px under 900px wide, with a WebP poster.
- **Install section** (`GetShot.astro`): Download Shot, the latest release's disk image, `Shot.dmg` (`Download.astro`, linked from `download` in `lib/install.ts`), then Terminal as the second option with the command (`InstallField.astro`). Copy highlights the line and says what to do next, or selects it and says "Press ⌘C" when the clipboard is blocked. On a phone, the download and the command hide and "Send it to your Mac" opens a mail with the site's link (`SendToMac.astro`).
- **Questions** (`Question.astro`): a `<details>` per question, so they work without script.
- **Key caps**: every `kbd` in the questions, steps and sign-off presses as you hold its keys (`scripts/site.ts`).
- **Footage source**: recorded from the made-up Acme Support app; [studio/README.md](studio/README.md) says how to re-shoot it.

## Motion

- One authored moment: the planes pressing together as you scroll, and their 3, 2, 1 hop between loops.
- The example AI reply types itself in once, and key caps press under your fingers.
- **Reduce Motion** stops all of it: the planes stay apart and still, and no clip plays until it's pressed.

## Weight

Under 2 MB before the visitor touches anything, in Chrome and in WebKit. The home page loads about 900 KB on a desktop and 630 KB on a phone. Measure with `scripts/check.mjs` (headless Chrome at six sizes, light, dark and Reduce Motion: weight, errors, other hosts, sideways scroll and small tap targets) and `scripts/webkit.swift` (weight and playing clips in WebKit). [README.md](README.md) has the commands.

## Rules

- One yellow action per screen area.
- Real footage of Shot only. Never draw an imitation of the app.
- No pause buttons.
- No invented claims. The AI reply stays labelled as an example.
- No cards with one thick coloured edge. `scripts/lint.sh` rejects them.
- No gradient washes behind the page.
- No script where CSS will do.
- No analytics or third-party requests, so the Content-Security-Policy in `public/_headers` stays at `'self'`. Fonts are self-hosted.
- Phone width works: no sideways scrolling. The stage clips its planes so Safari can't scroll sideways.
- "Free" is on the first screen.
- Plain headings. Copy speaks to the quick sharer first; technical words stay in the reference pages.
