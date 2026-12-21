# Shot website

The marketing site at [shot.lorcanwashere.com](https://shot.lorcanwashere.com): a static [Astro](https://astro.build) site served by Cloudflare Workers static assets. It ships no analytics, cookies or third-party requests.

```sh
cd site
npm install
npm run dev       # http://localhost:4321
npm run build     # static site in dist/
npm run preview   # build, then serve dist/ (Astro's server ignores `_redirects` and `_headers`)
```

- The user guide is `src/guide/`, one Markdown file per page at `/docs/<slug>/`, in file name order (`src/lib/guide.ts`). Front matter gives each page its `title`, `summary` and `group`. When a title changes, the old slug goes in an `aliases` list in front matter, and the build writes a 301 from `/docs/<old-slug>` to the page into `_redirects`; it fails if an alias is another page's address. A link to another page's section can use just its id, `(#id)`, and the build points it at the right page. GitHub alerts (`> [!TIP]`, `> [!NOTE]`, `> [!WARNING]`) become callouts, numbered lists become steps, tables scroll sideways when they're too wide, `<kbd>` becomes a key cap, and every code block gets a Copy button. Screenshots stay in `../docs/media/`, which the repo README uses too, and `/docs/` redirects to the start page. `/changelog/` and its feed are built from `CHANGELOG.md` by `src/lib/changelog.ts`, so they never drift from the repo. It turns release-please's headings into New, Fixed, Faster and Changed, and each `**scope:**` into a tag. Each release's summary line is made from its entries, unless `src/data/changelog-highlights.ts` has a written one, since the generated file has nowhere to put it.
- After the build, [Pagefind](https://pagefind.app) indexes the guide's pages into `dist/pagefind/` (the `search()` hook in `astro.config.mjs`). The search box at the bottom of each guide page loads that static index in the browser, so it works on the built site (`npm run preview`) but not under `npm run dev`. Pagefind runs WebAssembly, which is why the Content-Security-Policy in `public/_headers` allows `'wasm-unsafe-eval'`.
- The version shown on the site is the latest published GitHub release, read at build time (`src/lib/release.ts`).
- [DESIGN.md](DESIGN.md) says how the site looks and works: palette, type, shape, motion and the shared pieces. The styles are `src/styles/site.css`, the layout `src/layouts/Site.astro` and the pieces `src/components/site/`. The pages not yet moved to the new look still use `layouts/Base.astro`, `styles/global.css`, `styles/chat.css` and `components/chat/`.
- The home page's footage is recorded from the demo app into `public/media/home/` (the first screen's three planes) and `public/media/features/` (the feature clips), each in AV1, HEVC and H.264 at desktop and phone sizes. [studio/README.md](studio/README.md) says how to re-shoot it.
- `node scripts/check.mjs http://127.0.0.1:4321/` loads a built page in headless Chrome at six sizes, in light, dark and Reduce Motion, and prints its weight, errors, other hosts, sideways scroll and small tap targets, with screenshots in `check-output/` (`PATHS=/,/docs/get-started/` for more pages, `FULL=1` for whole-page shots). `swiftc -O scripts/webkit.swift -o /tmp/webkit && /tmp/webkit <url> 375 812` measures the same page in WebKit. Serve the build first, for example with `npm run preview`.
- `npm run media` turns the 2× recordings in `docs/media` (`capture.mp4` and `recording.mp4`) into the looping videos and posters in `public/media/` (needs ffmpeg, and `cwebp` if your ffmpeg can't write WebP). The guide plays a GIF as its clip when one exists, since the clip stays sharp on a Retina screen. `npm run icons` regenerates the favicons from `docs/icon.png`. Run them after changing those files and commit the output.
- `npm run og` renders the social cards with headless Chrome (set `CHROME` if it isn't in `/Applications`): `public/og.png` for the site and `public/og/<slug>.png` for each guide page, which the guide template passes to `Base.astro` as `image`. The cards load `src/styles/global.css`, so they follow the site. The home card uses the old first screen's screenshot, `public/media/chat/hero-rest.webp`, and each guide card shows the page's own screenshot or a drawing of its topic (`scenes` in `og.mjs`). The drawn scenes' bright fills (`--og-pink` and the rest) are defined in `og.mjs`, since the site itself keeps to yellow and ink. Run it after the brand, the first screen or a guide page's title changes, and commit the output.
- `Base.astro` writes the Open Graph and Twitter tags and links the release feed, `/changelog/rss.xml`, which is built from `CHANGELOG.md`. `noindex` keeps a page, such as the 404, out of search results. The sitemap (`src/pages/sitemap.xml.ts`) takes each page's `lastmod` from git (`src/lib/lastmod.ts`), and leaves it out in a shallow clone, which would date every page to the same commit. The landing page carries `SoftwareApplication` structured data, and each clip has a `<noscript>` still.
- `/screenshot-apps/` says what Shot does and doesn't do next to other screenshot apps. Keep its claims to what the apps' own sites and Shot's code show, and name no prices.

## Deploying

Cloudflare Workers Builds builds and deploys the site from the GitHub repo, so it uses no GitHub Actions minutes. The `shot-site` Worker is connected to the repo with:

- Root directory: `site` (the build also reads `../docs`, `../CHANGELOG.md` and `../.release-please-manifest.json`)
- Build command: `npm run build`; deploy command: `npx wrangler deploy` (Cloudflare's build provides wrangler, so it isn't a dependency)
- Production branch `main`; build watch paths `site/*`, `docs/*`, `CHANGELOG.md`
- Build variable `GITHUB_TOKEN`: a read-only token, so `src/lib/release.ts` doesn't hit GitHub's anonymous rate limit on shared build IPs

The version shown uses the latest published release as of the last build. The build after a release PR merges can run before the release is published, so it can show the previous version until the next push to `main` or a retry from the dashboard (Deployments › Retry build).

`lorcanwashere.com` and `lorcanchinnock.com` must both be zones on the same Cloudflare account; a deploy creates the `shot` custom domain and DNS record on each. The old `shot.lorcanchinnock.com` stays in `wrangler.jsonc` because links in installed copies and old install commands use it. A Redirect Rule on the `lorcanchinnock.com` zone, set up in the Cloudflare dashboard, sends it to the same path on `shot.lorcanwashere.com` with a 301. To deploy by hand: `npx wrangler login`, then `npm run build && npx wrangler deploy`.
