# The site's design

The website is **one chat**. Friends ask questions, and Shot's screenshots and recordings answer them. It keeps Shot's yellow and logo. The tokens are at the top of `src/styles/global.css`, and the chat's own styles are in `src/styles/chat.css`.

The home page is built this way. The guide, changelog, privacy, comparison, press and not-found pages have the new header, footer, colours and type, and keep their old layouts until they're rebuilt (#1747).

## Mood

**A lively conversation on yellow.** The page is a yellow field with one white column. Questions are grey bubbles on the left; answers are ink bubbles on the right that hold real footage of Shot. Nothing on the site is drawn to look like the app.

## Palette

- Light and dark follow the system setting. There's no toggle.
- Light: yellow ground (`#FFD43B`), white sheet, grey question bubbles (`#ECEAE4`), ink answer bubbles (`#16161A`).
- Dark: near-black ground (`#141416`), `#222226` sheet, and the answer bubbles turn yellow (`#F2CC4A`) with ink text.
- Yellow is the only accent. Text on it is near-black in both themes.
- Red (`#D92D23`) marks the box to drag over, like Shot's own markup.

## Type

Headings and questions are **Gabarito 800**, self-hosted in `public/fonts/` under the SIL Open Font License. Body text is the system font at 16.5px. Code and commands are SF Mono. Caveat stays only for the sticky notes on pages not yet rebuilt.

## Shape

- The sheet has 28px top corners; bubbles 22px, with one small corner on the speaker's side.
- Bubbles cast a soft, offset shadow. The hero and footage bubbles cast a deeper one.
- The action buttons (Get Shot, Copy, Send to my Mac) are yellow pills with a 2px ink outline and a 4px drop that they press into.
- Everything you can press is at least 44px tall.
- Focus is a 3px outline in the surface's text colour (`--focus`), so it shows on white, ink and yellow in both themes.

## The shared pieces

- **Header** (`layouts/Base.astro`): the logo and Guide, What's new, Compare and GitHub, sitting on the yellow. On a narrow screen the links wrap onto a second row; there's no menu button. There's no download button anywhere: Shot isn't notarized, so a browser download trips macOS's warning.
- **Footer**: the maker's mark, "Not affiliated with Apple", and one row of links.
- **Messages** (`components/chat/Them.astro`, `Me.astro`): a question and an answer. Only questions that start a new topic are headings. On the home page the first screen comes first in the page, so the H1 leads, and Sam's opening line is drawn above it.
- **Install bar** (`InstallBar.astro`): stuck to the bottom of the sheet. "Get Shot, free" opens the three steps with the command; on a phone it offers Send to my Mac. It's a `<details>`, so it works without script.
- **Install command** (`Copy.astro`): the command in a pill with Copy, which highlights the line and says what to do next, or selects it and says "Press ⌘C" when the clipboard is blocked.
- **First screen** (`Film.astro`, `scripts/film.ts`): "A better ⇧⌘4" beside a real screenshot with a dashed box. Dragging over the order, pressing Show me or clicking the key caps plays real footage of the capture, the markup and the paste, with a caption. While it plays, the button reads Start over and a tap on the footage holds it. Then Sam replies, once with a burst of stickers. On a phone it plays by itself.
- **Clips** (`Reel.astro`, `scripts/reels.ts`): a looping recording with one button per step, each with its own progress line. There's no pause button: a tap on the clip, or on the step it's playing, stops it and another starts it again.
- **Questions**: the FAQ is chips that send the question and get an answer. Without script, every question and answer is on the page.
- **Footage**: recorded from the made-up demo app and rendered by `studio/render.py` ([re-shooting](studio/README.md)) into `public/media/chat/`, with a wide and a tall cut.
- **Weight**: under 2 MB before the visitor touches anything. A clip loads only when it's near the screen.

## Pages not yet rebuilt

- **Shared pieces they still use**, in `global.css`: `.button`, `kbd.key`, `.badge`, `.tag`, `.card`, `.ink-card`, `.tilt`, `.panel`, `.hl`, `.note` and `<Arrow>`.
- **Guide** (`layouts/Prose.astro` and `pages/docs/[page].astro`, from the board **Site · guide page**): three columns in the 1360px container.
  - Left: the pages under their groups, each group with a colour marker (Get started the accent, Capture `--tag-capture`, Edit a screenshot and Edit a recording `--tag-editor`, Organise and share `--tag-gallery`, Reference `--tag-release`, Help `--tag-help`, a light warm grey). The current page is a yellow ink chip. From 1280px the list stays on screen as you scroll, scrolling on its own when it's taller than the window.
  - Middle: the group and reading time, the title with the highlighter under its last word, and the lede. Screenshots sit on the group's pastel panel (sand, blush, sky, lilac, sage, as on the social cards). Steps are white cards on red counter badges. The Tip is a tilted sticky note, the Note a blue callout (a dark blue tint in dark mode) and Watch out a red one. Tables are quiet cards, with an ink outline when the first column holds key caps. The first column doesn't wrap, except under 560px, where a long key description would push the Action column out of sight. The page ends with a GitHub link for reporting a gap, an edit link, and the previous and next pages, where Next is the yellow ink card.
  - Right: "On this page", with the section you're reading marked in red (H2s, plus H3s on a page with fewer than three H2s), and a dark "Try it now" card with ⇧⌘4 or ⇧⌘5 on pages about screenshots or recordings.
  - The search is in the header, opens its results under the field, and takes `/` to focus. Code blocks have a Copy button that says Copied ✓ in green, or "Press ⌘C" with the code selected. It shows on hover in the code's corner, and on touch screens it sits under the code so it never covers the command.
  - Between 1000 and 1280px "On this page" moves under the page list. Under 1000px both lists become cards that open, with an arrow, side by side above the article; an open one takes the full width, and "Guide pages" names the current page. Under 600px the cards stack, and the page list opens in two columns of 44px rows, scrolled to the current page. The "Try it now" card is hidden.

- **Changelog** (`pages/changelog/index.astro` and `components/ChangelogRelease.astro`, from the board **Site · changelog**): "What's new" with the highlighter under "new", an RSS feed link, and Everything, New and Fixes filters. The filters are radio labels styled as one segmented control, and `:has()` hides the other entries, so they need no script.
  - Each release is a row on a timeline: the version in SF Mono with its date on the left, beside a dot on a grey line, and its changes in a card on the right. The latest has the ink outline, a pulsing red dot and the Latest badge. The rest are quiet cards. Under 760px the version and date sit in a row above the card.
  - Each change has a kind pill (New in ink, Fixed and Faster quiet, Changed outlined), its text, a scope tag and its pull request number. `src/lib/changelog.ts` maps release-please's headings and `**scope:**` prefixes, and gives capture, editor, gallery and release areas their tag colours. Other areas get the neutral tag.
  - A release can have a "Big one" sticky note across the top of its card, from `src/data/changelog-highlights.ts`. It's on the sticky-note yellow, so its Caveat label follows the sticky-notes-only rule.
  - The eight newest releases show, and the rest open under "Show older releases".

- **Long-form pages** (`/privacy/` and `/screenshot-apps/`, through `layouts/Prose.astro` without `pages`, from the board **Site · guide page**): the guide's article in one centred 760px column, with no side columns or card. Each page opens with a `.longform-head`: a meta line (when it was last updated, or how long it takes to read), the title with the highlighter under one word, and the lede. Sections are H2s, and the install command uses `Copy.astro`.
- **404** (`pages/404.astro`, from **Site · components and motion**): the yellow ink panel, with a 2px outline and a 5px drop, holding "404", "Nothing here to capture." as the H1, a line saying why, and a white Back home button. Under it, a line links to the guide and What's new. The page is `noindex`.

## Motion

- A message arrives with a small spring as you scroll to it, the example AI reply types itself in once, and key caps press under your fingers.
- Play once: the shutter flash when you capture, and the sticker burst after your first paste.
- Page transitions are the browser's own cross-document view transitions.
- **Reduce Motion** stops all of it: no clip plays until you press a step, a step plays once, and the phone's first screen waits for Show me.

## Social cards

`npm run og` renders the cards with headless Chrome. The home card is "A better ⇧⌘4" on the yellow, beside the first screen's real screenshot (`node scripts/og.mjs --home` renders only that one). A guide page's card shows its title, group and what the page is about.

## Rules

- One yellow action per screen area: Get Shot, or Copy beside a command.
- Real footage of Shot only. Never draw an imitation of the app.
- No pause buttons on the home page.
- No invented claims. The AI reply stays labelled as an example.
- No cards with one thick coloured edge. `scripts/lint.sh` rejects them.
- No gradient washes behind the page.
- Handwriting appears in sticky notes only.
- No script where CSS will do.
- No analytics or third-party requests, so the Content-Security-Policy in `public/_headers` stays at `'self'`. Fonts are self-hosted.
- Phone width works: no sideways scrolling.
- Copy speaks to the quick sharer first. Technical words stay in the reference pages.
