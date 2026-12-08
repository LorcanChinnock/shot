import { readdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { parseFrontmatter } from '@astrojs/markdown-remark';

export const groups = [
  { name: 'Get started', color: 'accent', tone: 'sand' },
  { name: 'Capture', color: 'tag-capture', tone: 'blush' },
  { name: 'Edit a screenshot', color: 'tag-editor', tone: 'sky' },
  { name: 'Edit a recording', color: 'tag-editor', tone: 'sky' },
  { name: 'Organise and share', color: 'tag-gallery', tone: 'sage' },
  { name: 'Reference', color: 'tag-release', tone: 'lilac' },
  { name: 'Help', color: 'tertiary', tone: 'sand' },
] as const;

export interface GuideFile {
  file: string;
  slug: string;
  title: string;
  summary: string;
  group: string;
  aliases: string[];
  markdown: string;
}

const slugOf = (title: string) => title.toLowerCase().replace(/[^a-z0-9 -]/g, '').trim().replace(/ +/g, '-');

export function readGuide(siteDir = process.cwd()): GuideFile[] {
  const dir = resolve(siteDir, 'src/guide');
  const pages = readdirSync(dir)
    .filter((name) => name.endsWith('.md'))
    .sort()
    .map((name) => {
      const { frontmatter, content } = parseFrontmatter(readFileSync(resolve(dir, name), 'utf8'));
      const { title, summary, group, aliases = [] } = frontmatter as Partial<GuideFile>;
      if (!title || !summary || !groups.some((g) => g.name === group)) {
        throw new Error(`src/guide/${name} needs a title, a summary and one of these groups: ${groups.map((g) => g.name).join(', ')}`);
      }
      return { file: name, slug: slugOf(title), title, summary, group: group!, aliases, markdown: content };
    });
  const owners = new Map(pages.map((page) => [page.slug, page.file]));
  for (const page of pages) {
    for (const alias of page.aliases) {
      const owner = owners.get(alias);
      if (owner) throw new Error(`src/guide/${page.file} lists the alias "${alias}", which is already the address of ${owner}`);
      owners.set(alias, page.file);
    }
  }
  return pages;
}
