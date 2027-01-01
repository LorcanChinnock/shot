# The site's design

The site is **Shot's job pulled apart**. On the first screen the capture overlay, the editor and the pasted result hang one behind the other on Shot yellow, and scrolling presses them back into one picture. Everything below is real footage of Shot, a few plain answers and the install steps.

The shared styles are `src/styles/site.css`, and every page but the home page adds `src/styles/pages.css`. The shared layout is `src/layouts/Site.astro`. The pieces are in `src/components/site/`.

## Mood

**A cutting mat on yellow.** The ground is Shot yellow with a fine ink dot grid. Ink type, ink controls, and white boxes with thick ink borders and real key caps. The footage floats over it with deep, soft shadows. Nothing is drawn to look like the app.

## Palette

- Light and dark follow the system setting. There's no toggle.
- Light: yellow ground `#FFD43B`, ink `#141414` for type and controls, white `#FFFFFF` for call-outs and cards, dots at 16% ink.
- Dark: ground `#1B1A15`, text `#EDEBE4`, headings and controls turn yellow, dots at 13% yellow.
- The install section is ink in both themes, with yellow headings and a yellow command field.
- Yellow is the only accent.

## Type

- Headings are **Bricolage Grotesque 800**, self-hosted in `public/fonts/` under the SIL Open Font License (`BricolageGrotesque-OFL.txt`). The first screen's headline runs 52 to 92px with tight tracking, or 48 to 100px on windows 900px wide and under.
- Body text is the system font at 17px. Commands are SF Mono.
- There's no other web font.

## Shape

- Call-outs, step chips, questions and cards have 3px ink borders.
- Controls are pills: the command field with its Copy button, Download Shot, and Send to my Mac on a touch screen.
- The footage tilts in 3D: the first screen's planes at `rotateX(52deg) rotateZ(-34deg)`, the feature clips a few degrees towards the text.
- Footage and pictures take the corners of the window they show, with none of the desktop round it. Where a picture needs more than one window, the gaps are even and the outside corner is the window's radius plus the gap.
- Everything you can press is at least 44px tall, except links inside a sentence.
- Focus is a 3px outline in the surface's text colour (`--focus`).

## The shared pieces

- **Header** (`Site.astro`): the logo and Guide, What's new, Compare and GitHub, on the yellow. Below 420px, Compare drops out; there's no menu button.
- **Footer** (`Site.astro`): the Lorcan was here stamp (`Stamp.astro`), linking to lorcanwashere.com, "Not affiliated with Apple", and one row of links. The stamp is the block letters from lorcanwashere.com in the text colour. Its footprints (`Trail.astro`), in the heading colour, walk in from the left edge of the page to the stamp, then off the right edge of the page, in place of a divider line. On a phone they only walk off to the right, and the stamp lines up with the text below it. Screen readers hear "Made by Lorcan".
- **First screen** (`HeroStack.astro`, `Plane.astro`, `scripts/home.ts`): "A free screenshot app for Mac", the line on what you do with it, Download Shot and the command. The three planes carry no labels. CSS alone sizes the stack (`--u` in `site.css`) to fill the right of the screen on a desktop and the full width under the text on a phone, and on a sideways phone it sits beside the text. Scrolling presses the planes together over 140% of the screen height.
- **Footage on the first screen**: the first clip loads with the page, holds its first frame for a moment and fades into the dimmed screen, and each next one loads while the one before plays. After the last, the planes hop 3, 2, 1 and fade back to their first frames, then it plays again. Under Reduce Motion it doesn't start by itself and plays once when pressed.
- **Feature clips** (`Feature.astro`): a tilted, looping recording with nothing under it. Clips load only after the visitor scrolls, touches or presses a key, and always play while on screen. They aren't buttons.
- **Clips** (`Clip.astro`): AV1, then HEVC, then H.264, at 1600px on a desktop and 800px under 900px wide, with a WebP poster.
- **Install section** (`GetShot.astro`): Download Shot, the latest release's disk image, `Shot.dmg` (`Download.astro`, linked from `download` in `lib/install.ts`), then Terminal as the second option with the command (`InstallField.astro`). Copy highlights the line and says what to do next, or selects it and says "Press ⌘C" when the clipboard is blocked. On a touch screen, there and everywhere else on the site, the download and the command make way for "Send to my Mac" (`SendToMac.astro`), which opens the share sheet with a link to this section, or a mail where there isn't one.
- **Questions** (`Question.astro`): a `<details>` per question, so they work without script.
- **Key caps**: every `kbd` in the questions, steps and sign-off presses as you hold its keys (`scripts/site.ts`).
- **Footage source**: recorded from the made-up Acme Support app; [studio/README.md](studio/README.md) says how to re-shoot it.

## The other pages

- **Questions and answers** (`components/site/Talk.astro`, `Asked.astro`): privacy and compare open with the first question as a poster-size heading and its answer under it, then the rest of the questions on one white sheet with a 3px border. Each ends with a small ink box to get Shot (`MiniGet.astro`): Download Shot, the command and "How to install it", or just Send to my Mac on a touch screen.
- **Press kit** (`pages/press/index.astro`): "Press kit" beside three pictures lying on the mat like prints. The pictures sit straight on the mat in rows, each at its own shape so none is cropped, and each is a link that downloads it (`Take.astro`). Under the pointer, the icon's four corners close in on the picture, as if Shot were about to capture it. Then the films, the words on the white sheet with Copy buttons, the facts on ink, and the icon on white and on ink.
- **What's new** (`pages/changelog/index.astro`, `components/ChangelogRelease.astro`): each release is a white card with its date, version and changes. A release with more than three changes opens with a line made from `CHANGELOG.md`, with the list folded under it, unless `src/data/changelog-highlights.ts` has a written one. Never type a summary into the page. Everything, New and Fixes are radio buttons in a pill that sticks to the top; CSS hides the rest, and a script only opens the folded lists. The eight newest releases show, and the rest open under "Show older releases".
- **Guide** (`pages/docs/[page].astro`, `scripts/guide.ts`): the search and the page list on the left, with the current page as an ink pill; the article on a white sheet; "On this page" on the right, its current section a white pill as you read. Below 1180px "On this page" goes, and below 900px the page list folds into "Guide pages". Numbered steps sit in yellow circles, code blocks are ink with a Copy button, and recordings always play while on screen and aren't buttons (`scripts/guide-clips.ts`). Code isn't colour-highlighted.
- **Guide search** (`GuideSearch.astro`, `scripts/guide-search.ts`): a white row with a magnifying glass at the top of the page list, the same width and corners as the list's rows. Below 900px it matches the Guide pages box under it. Results replace the page list, in its style, so nothing floats over the article. `/` focuses it, and Return opens the first result. It reads the Pagefind index built from the guide, and hides without script.
- **404** (`pages/404.astro`): an outlined 404, "Nothing to capture here." and three ways out. It's `noindex`.

## Social cards

`npm run og` renders the cards with headless Chrome from the built site, so run `npm run build` first. Each card is the yellow and dot grid with a Bricolage headline on the left and footage tilted like the first screen on the right: the three planes on the home card (`node scripts/og.mjs --home` renders only that one), a guide page's first screenshot on its card, and one plane on What's new, privacy, compare and the press kit.

## Motion

- One authored moment: the planes pressing together as you scroll, and their 3, 2, 1 hop between loops.
- Key caps press under your fingers.
- In the footer, fresh footprints cross the faint trail past the logo every few seconds, and only while it's on screen.
- **Reduce Motion** stops all of it: the planes stay apart and still, the footer's trail is solid with nobody walking, and no clip plays until it's pressed. That's the only time a clip is a button.

## Weight

Under 2 MB before the visitor touches anything, in Chrome and in WebKit. The home page loads about 900 KB on a desktop and 630 KB on a phone. Measure with `scripts/check.mjs` (headless Chrome at six sizes, light, dark and Reduce Motion: weight, errors, other hosts, sideways scroll and small tap targets) and `scripts/webkit.swift` (weight and playing clips in WebKit). [README.md](README.md) has the commands.

## Rules

- One yellow action per screen area.
- Real footage of Shot only. Never draw an imitation of the app.
- No pause buttons.
- No invented claims. Nothing suggests Shot has its own AI: it marks up a capture, and the visitor pastes it into their own assistant.
- No cards with one thick coloured edge. `scripts/lint.sh` rejects them.
- No gradient washes behind the page.
- No script where CSS will do.
- No analytics or third-party requests, so the Content-Security-Policy in `public/_headers` stays at `'self'`. Fonts are self-hosted.
- Phone width works: no sideways scrolling. The stage clips its planes so Safari can't scroll sideways.
- "Free" is on the first screen.
- Plain headings. Copy speaks to the quick sharer first; technical words stay in the reference pages.
