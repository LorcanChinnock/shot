# Website and user guide

Read this before changing `site/` or the user guide.

- `site/` is the Astro marketing site, built and deployed by Cloudflare Workers Builds (see `site/README.md`).
- The site is one chat: questions on one side, real footage of Shot answering on the other. [`site/DESIGN.md`](../../site/DESIGN.md) says how it works. Tokens are in `site/src/styles/global.css`, the chat's styles in `site/src/styles/chat.css` and its pieces in `site/src/components/chat/`. The guide is laid out by `site/src/styles/guide.css`.
- One yellow action per screen area. `scripts/lint.sh` rejects a card with one thick coloured edge.
- The social cards (`npm run og`, `site/scripts/og.mjs`) reuse `global.css`, and the home and page cards use the first screen's screenshot from `public/media/chat/`. Their drawn scenes' bright fills (`--og-pink`, `--og-mint` and the rest) are defined in `og.mjs`, since the site itself keeps to its pastels. Each guide page's card shows a crop of its screenshot or a drawn scene from `scenes`, and the changelog, `/privacy/` and screenshot apps pages have `page-<name>.png` cards. The script always renders the light scheme. Rerun it and commit the cards when a guide page is added or retitled, or when a screenshot a card crops is reshot.
- All motion stops under Reduce Motion. There are no pause buttons: a click on a clip stops it, from `site/src/scripts/clip.ts`.
- The home page's footage is recorded and rendered with the scripts in [`site/studio`](../../site/studio/README.md). It never autoloads more than the 2 MB a visitor may get before touching anything.
- The user guide lives in `site/src/guide/`, one Markdown file per page at `/docs/<slug>/`, in file name order. Each file's front matter gives its `title`, a one-line `summary` and its `group`. The groups, with each one's marker colour and the pastel behind its screenshots, are in `site/src/lib/guide-files.ts`.
- A page's address comes from its title, so when you rename a page, add its old slug to an `aliases` list in its front matter and the build redirects the old address to it.
- Write pages as tasks, in second person: numbered steps, `<kbd>⇧⌘4</kbd>` for keys, and `> [!TIP]`, `> [!NOTE]` or `> [!WARNING]` callouts. The build turns steps into numbered circles, each alert into a callout bubble and a screenshot on its own line into a figure.
- Guide screenshots in `docs/media` are taken at 2×, so `mediaImage` in `site/src/lib/guide.ts` shows each at half its pixel width, the window's own size, which keeps it sharp on a Retina screen. A GIF whose name has a poster in `site/public/media` (`npm run media` makes one from the recording of the same name) plays as that looping clip instead; the Markdown keeps pointing at the GIF for GitHub.
- Link to another page's section with just its id, `(#id)`, and the build points it at the right page.
- A new file becomes a new page, and Pagefind indexes it for the guide's search after the build, so search works under `npm run preview` but not `npm run dev`. The changelog page and its feed are built from `CHANGELOG.md` by `site/src/lib/changelog.ts`. release-please ignores `site/`.
