# Website and user guide

Read this before changing `site/` or the user guide. Back to the [architecture index](../../AGENTS.md#architecture).

- `site/` is the Astro marketing site, built and deployed by Cloudflare Workers Builds (see `site/README.md`).
- The site is Shot's job pulled apart: on the first screen the capture, the editor and the pasted result hang tilted on Shot yellow and press together as you scroll, with real footage of Shot below. [`site/DESIGN.md`](../../site/DESIGN.md) says how it works. The shared styles are in `site/src/styles/site.css`, and every page but the home page adds `site/src/styles/pages.css`. The layout is `site/src/layouts/Site.astro` and the pieces are in `site/src/components/site/`.
- One yellow action per screen area. `scripts/lint.sh` rejects a card with one thick coloured edge.
- The social cards (`npm run og`, `site/scripts/og.mjs`) are rendered from the built site, so run `npm run build` first. The home card shows the first screen's three planes from `public/media/home/`, each guide page's card shows that page's first screenshot, and the changelog, `/privacy/` and screenshot apps pages have `page-<name>.png` cards with one plane. Rerun it and commit the cards when a guide page is added or retitled, or when its first screenshot or the first screen's footage is reshot.
- All motion stops under Reduce Motion. There are no pause buttons: a click on a clip stops it (`site/src/scripts/home.ts` on the home page, `site/src/scripts/clip.ts` in the guide).
- The home page's footage is recorded and rendered with the scripts in [`site/studio`](../../site/studio/README.md). It never autoloads more than the 2 MB a visitor may get before touching anything.
- The user guide lives in `site/src/guide/`, one Markdown file per page at `/docs/<slug>/`, in file name order. Each file's front matter gives its `title`, a one-line `summary` and its `group`. The groups are listed in `site/src/lib/guide-files.ts`.
- A page's address comes from its title, so when you rename a page, add its old slug to an `aliases` list in its front matter and the build redirects the old address to it.
- Write pages as tasks, in second person: numbered steps, `<kbd>⇧⌘4</kbd>` for keys, and `> [!TIP]`, `> [!NOTE]` or `> [!WARNING]` callouts. The build turns steps into numbered circles, each alert into a callout bubble and a screenshot on its own line into a figure.
- Guide screenshots in `docs/media` are taken at 2×, so `mediaImage` in `site/src/lib/guide.ts` shows each at half its pixel width, the window's own size, which keeps it sharp on a Retina screen. A GIF whose name has a poster in `site/public/media` (`npm run media` makes one from the recording of the same name) plays as that looping clip instead; the Markdown keeps pointing at the GIF for GitHub.
- Link to another page's section with just its id, `(#id)`, and the build points it at the right page.
- A new file becomes a new page, and Pagefind indexes it for the guide's search after the build, so search works under `npm run preview` but not `npm run dev`. The changelog page and its feed are built from `CHANGELOG.md` by `site/src/lib/changelog.ts`. release-please ignores `site/`.

## Decisions

- **The guide's page list has room inside its edges.** It scrolls on its own, so it hides anything outside its box. The links hang 12 px to the left so their text lines up with the group names, and the padding, cancelled by an equal negative margin, keeps the highlight and the focus ring inside the box. (`.rooms` in `site/src/styles/pages.css`)
- **Section links scroll smoothly on every page,** and jump under Reduce Motion. (`html` in `site/src/styles/site.css`)
- **Yellow and white fills set their own ink text.** The page's text turns light in dark mode, and `.prose a` and the dark `.field button` would otherwise recolour the label on a fill that stays light. (`.prose .ask-chip` and `.ask .field button` in `site/src/styles/pages.css`)
