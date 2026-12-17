# The site's design

The website is **one chat**. Friends ask questions, and Shot's screenshots and recordings answer them. It keeps Shot's yellow and logo. The tokens are at the top of `src/styles/global.css`, and the chat's own styles are in `src/styles/chat.css`.

Every page is built this way, except that the guide is a manual you can ask: a page list, the article and a search box where the chat's install bar would be.

## Mood

**A lively conversation on yellow.** The page is a yellow field with one white column. Questions are grey bubbles on the left; answers are ink bubbles on the right that hold real footage of Shot. Nothing on the site is drawn to look like the app.

## Palette

- Light and dark follow the system setting. There's no toggle.
- Light: yellow ground (`#FFD43B`), white sheet, grey question bubbles (`#ECEAE4`), ink answer bubbles (`#16161A`).
- Dark: near-black ground (`#141416`), `#222226` sheet, and the answer bubbles turn yellow (`#F2CC4A`) with ink text.
- Yellow is the only accent. Text on it is near-black in both themes.
- A command has its own ground, the reverse of what it sits on: ink on the sheet and in the guide, white in a light-theme answer bubble and ink in a dark one (`--command-bg`, `--command-text`).
- Red (`#D92D23`) marks the box to drag over, like Shot's own markup.

## Type

Headings and questions are **Gabarito 800**, self-hosted in `public/fonts/` under the SIL Open Font License. Body text is the system font at 16.5px. Code and commands are SF Mono. There's no other web font.

## Shape

- The sheet has 28px top corners; bubbles 22px, with one small corner on the speaker's side.
- Bubbles cast a soft, offset shadow. The hero and footage bubbles cast a deeper one.
- The action buttons (Get Shot, Copy, Send to my Mac) are yellow pills with a 2px ink outline and a 4px drop that they press into.
- Everything you can press is at least 44px tall.
- Focus is a 3px outline in the surface's text colour (`--focus`), so it shows on white, ink and yellow in both themes.

## The shared pieces

- **Widths**: the home page is 1040px, so questions and footage share one column, the guide 1180px and every other page 880px.
- **Header** (`layouts/Base.astro`): the logo and Guide, What's new, Compare and GitHub, sitting on the yellow. On a narrow screen the links wrap onto a second row; there's no menu button. There's no download button anywhere: Shot isn't notarized, so a browser download trips macOS's warning.
- **Footer**: the maker's mark, "Not affiliated with Apple", and one row of links.
- **Messages** (`components/chat/Them.astro`, `Me.astro`): a question and an answer. Only questions that start a new topic are headings. On the home page the first screen comes first in the page, so the H1 leads, and Sam's opening line is drawn above it.
- **Install bar** (`InstallBar.astro`): stuck to the bottom of the sheet. "Get Shot, free" opens the three steps with the command; on a phone it offers Send to my Mac. It's a `<details>`, so it works without script.
- **Install command** (`Copy.astro`): the command in a pill with Copy, which highlights the line and says what to do next, or selects it and says "Press ⌘C" when the clipboard is blocked.
- **First screen** (`Film.astro`, `scripts/film.ts`): "A better ⇧⌘4" and Show me above a real screenshot with a dashed box, sized so all of it sits above the install bar. Dragging over the order, pressing Show me or clicking the key caps plays real footage of the capture, the markup and the paste, with a caption. While it plays, the button reads Start over and a tap on the footage holds it. Then Sam replies, once with a burst of stickers. On a phone it plays by itself.
- **Clips** (`Reel.astro`, `scripts/reels.ts`): a looping recording with one button per step, each with its own progress line. There's no pause button: a tap on the clip, or on the step it's playing, stops it and another starts it again.
- **Questions**: the FAQ is chips that send the question and get an answer. Without script, every question and answer is on the page.
- **Footage**: recorded from the made-up demo app and rendered by `studio/render.py` ([re-shooting](studio/README.md)) into `public/media/chat/`, with a wide and a tall cut.
- **The chat answers back**: a clip watched to the end gets a sticker reaction; the first paste gets "Read", a thank-you and a burst of stickers; the first copy of the install command gets a smaller burst and "Copied! See you at ⇧⌘4.". The page signs off with "Press ⇧⌘4", whose keys press as you hold them. Nothing waits for any of it.
- **Weight**: under 2 MB before the visitor touches anything. A clip loads only when it's near the screen.

## Pages not yet rebuilt

- **Shared pieces they still use**, in `global.css`: `.button`, `kbd.key`, `.badge`, `.tag`, `.card`, `.ink-card`, `.tilt`, `.panel`, `.hl`, `.note` and `<Arrow>`.

## The other pages

- **What's new** (`pages/changelog/index.astro`, `components/ChangelogRelease.astro`): a friend asks, and each release is an answer under its date. A release with more than three changes opens with a line made from `CHANGELOG.md` (how many new features and fixes, and where most of them are) with the list folded under it; a smaller one shows its changes. `src/data/changelog-highlights.ts` replaces the made line for the big releases. Never type a summary into the page. Everything, New and Fixes are radio buttons where the install bar would be; CSS hides the rest, and a script only opens the folded lists. The eight newest releases show, and the rest open under "Show older releases".
- **Privacy, comparison and press**: questions and answers, with the install bar.
- **404**: a request for a page, "Nothing to capture here.", three ways out and "Not delivered". It's `noindex`.
- **Guide** (`pages/docs/[page].astro`, `styles/guide.css`): the page list on the left, grouped, with the current page as an answer bubble and its sections under it, marked as you read. The article is plain text on the sheet: screenshots with rounded corners, numbered steps in yellow circles, callouts as grey bubbles and key caps for keys. It ends with links to report or edit, and the previous and next pages. Under 860px the page list folds into "Guide pages".
- **Guide search** (`components/GuideSearch.astro`): "Ask the guide", stuck to the bottom. Matches appear above it as chips. `/` focuses it, and Go or Return opens the first match. It reads the Pagefind index built from the guide, and hides without script.
- **Guide clips** (`scripts/clip.ts`, shared with the home page's): a recording plays while it's on screen. A click, or Return on the focused clip, stops and starts it. Under Reduce Motion it waits for the click and says so.

## Motion

- A message arrives with a small spring as you scroll to it, the example AI reply types itself in once, and key caps press under your fingers.
- Play once: the shutter flash when you capture, the sticker bursts after your first paste and first copy, and each clip's reaction.
- Page transitions are the browser's own cross-document view transitions.
- Guide pages have no motion of their own beyond their clips and key caps.
- **Reduce Motion** stops all of it: no clip plays until you press a step, a step plays once, and the phone's first screen waits for Show me.

## Social cards

`npm run og` renders the cards with headless Chrome. The home card is "A better ⇧⌘4" on the yellow, beside the first screen's real screenshot (`node scripts/og.mjs --home` renders only that one). Guide and page cards are yellow too, with the title on the left and a white card showing what the page is about.

## Rules

- One yellow action per screen area: Get Shot, Go in the guide, or Copy beside a command.
- Real footage of Shot only. Never draw an imitation of the app.
- No pause buttons.
- No invented claims. The AI reply stays labelled as an example.
- No cards with one thick coloured edge. `scripts/lint.sh` rejects them.
- No gradient washes behind the page.
- Handwriting appears in sticky notes only.
- No script where CSS will do.
- No analytics or third-party requests, so the Content-Security-Policy in `public/_headers` stays at `'self'`. Fonts are self-hosted.
- Phone width works: no sideways scrolling.
- Copy speaks to the quick sharer first. Technical words stay in the reference pages.
