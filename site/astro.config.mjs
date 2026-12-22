import { defineConfig } from 'astro/config';
import { writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import * as pagefind from 'pagefind';
import { readGuide } from './src/lib/guide-files.ts';
import { rehypeRepoLinks } from './src/lib/rehype.ts';
import { download } from './src/lib/install.ts';

const repo = 'https://github.com/LorcanChinnock/shot';

function redirects() {
  return {
    name: 'shot-redirects',
    hooks: {
      'astro:build:done': async ({ dir }) => {
        const lines = [
          '/docs /docs/get-started/ 301',
          `/github ${repo} 302`,
          '/sponsor https://github.com/sponsors/LorcanChinnock 302',
          `/releases ${repo}/releases 302`,
          `/download ${download} 302`,
          ...readGuide().flatMap((page) => page.aliases.map((alias) => `/docs/${alias} /docs/${page.slug}/ 301`)),
        ];
        await writeFile(new URL('_redirects', dir), lines.join('\n') + '\n');
      },
    },
  };
}

function search() {
  return {
    name: 'shot-search',
    hooks: {
      'astro:build:done': async ({ dir }) => {
        const { index } = await pagefind.createIndex();
        const { errors } = await index.addDirectory({ path: fileURLToPath(dir), glob: 'docs/*/index.html' });
        if (errors.length) throw new Error(`Pagefind: ${errors.join(', ')}`);
        await index.writeFiles({ outputPath: fileURLToPath(new URL('pagefind', dir)) });
        await pagefind.close();
      },
    },
  };
}

export default defineConfig({
  site: 'https://shot.lorcanwashere.com',
  trailingSlash: 'ignore',
  redirects: { '/docs': '/docs/get-started/' },
  integrations: [redirects(), search()],
  markdown: {
    rehypePlugins: [rehypeRepoLinks],
    syntaxHighlight: false,
  },
  vite: {
    server: { fs: { allow: ['..'] } },
    build: { assetsInlineLimit: 0 },
  },
});
