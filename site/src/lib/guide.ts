import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { createMarkdownProcessor } from '@astrojs/markdown-remark';
import { SKIP, visit } from 'unist-util-visit';
import { readGuide } from './guide-files.ts';
import { rehypeRepoLinks } from './rehype.ts';

export { groups } from './guide-files.ts';

export interface GuidePage {
  slug: string;
  title: string;
  summary: string;
  group: string;
  file: string;
  minutes: number;
  html: string;
  headings: { depth: number; slug: string; text: string }[];
}

const media = import.meta.glob<string>('../../../docs/media/*.{png,jpg,gif}', { query: '?url', import: 'default', eager: true });
const mediaUrls = new Map(Object.entries(media).map(([path, url]) => [path.split('/').pop()!, url]));

function sizeOf(file: string): [number, number] | undefined {
  const bytes = readFileSync(resolve(process.cwd(), '../docs/media', file));
  if (bytes.toString('ascii', 1, 4) === 'PNG') return [bytes.readUInt32BE(16), bytes.readUInt32BE(20)];
  if (bytes.toString('ascii', 0, 3) === 'GIF') return [bytes.readUInt16LE(6), bytes.readUInt16LE(8)];
}

function webpSize(path: string): [number, number] | undefined {
  const b = readFileSync(path);
  const chunk = b.toString('ascii', 12, 16);
  if (chunk === 'VP8X') return [1 + b.readUIntLE(24, 3), 1 + b.readUIntLE(27, 3)];
  if (chunk === 'VP8 ') return [b.readUInt16LE(26) & 0x3fff, b.readUInt16LE(28) & 0x3fff];
  if (chunk === 'VP8L') {
    const bits = b.readUInt32LE(21);
    return [1 + (bits & 0x3fff), 1 + ((bits >> 14) & 0x3fff)];
  }
}

function mediaLoop(file: string, rest: string): string | undefined {
  const name = file.replace(/\.gif$/, '');
  const poster = resolve(process.cwd(), 'public/media', `${name}.webp`);
  if (name === file || !existsSync(poster)) return;
  const size = webpSize(poster);
  const label = /\salt="([^"]*)"/.exec(rest)?.[1] ?? '';
  const dims = size ? ` width="${Math.round(size[0] / 2)}" height="${Math.round(size[1] / 2)}"` : '';
  return `<video class="loop" autoplay muted loop playsinline disablepictureinpicture preload="none" poster="/media/${name}.webp"${dims} aria-label="${label}"><source src="/media/${name}.webm" type="video/webm"><source src="/media/${name}.mp4" type="video/mp4"></video>`;
}

function mediaImage(match: string, file: string, rest: string, first: boolean) {
  const loop = mediaLoop(file, rest);
  if (loop) return loop;
  const url = mediaUrls.get(file);
  if (!url) return match;
  const size = sizeOf(file);
  const width = /\swidth="(\d+)"/.exec(rest)?.[1];
  const dims = !size ? '' : width ? ` height="${Math.round((size[1] * Number(width)) / size[0])}"` : ` width="${Math.round(size[0] / 2)}" height="${Math.round(size[1] / 2)}"`;
  return `<img src="${url}"${rest}${dims}${first ? '' : ' loading="lazy"'} decoding="async">`;
}

const callouts: Record<string, string> = { TIP: 'Tip', NOTE: 'Good to know', WARNING: 'Watch out' };
const icons: Record<string, string> = {
  NOTE: 'M12 11v6M12 7.5v.01',
  WARNING: 'M12 8v5M12 16.5v.01',
};
const icon = (d: string) => ({
  type: 'element',
  tagName: 'svg',
  properties: { className: ['callout-icon'], width: 16, height: 16, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', strokeWidth: 2.6, strokeLinecap: 'round', ariaHidden: 'true' },
  children: [{ type: 'element', tagName: 'circle', properties: { cx: 12, cy: 12, r: 9.5 }, children: [] }, { type: 'element', tagName: 'path', properties: { d }, children: [] }],
});

function rehypeCallouts() {
  return (tree: any) =>
    visit(tree, 'element', (node: any) => {
      if (node.tagName !== 'blockquote') return;
      const first = node.children.find((child: any) => child.type === 'element');
      const text = first?.tagName === 'p' && first.children[0];
      const match = text?.type === 'text' && /^\[!(\w+)\]\s*/.exec(text.value);
      if (!match || !callouts[match[1]]) return;
      text.value = text.value.slice(match[0].length);
      node.tagName = 'div';
      node.properties = { className: ['callout', `callout-${match[1].toLowerCase()}`], role: 'note' };
      const label = { type: 'element', tagName: 'p', properties: { className: ['callout-label'] }, children: [{ type: 'text', value: callouts[match[1]] }] };
      if (icons[match[1]]) label.children.unshift(icon(icons[match[1]]) as any);
      node.children.unshift(label);
    });
}

const isImage = (node: any) => node.type === 'element' && node.tagName === 'img';
const isBlank = (node: any) => node.type === 'text' && !node.value.trim();

function rehypeFigures() {
  return (tree: any) => {
    tree.children = tree.children.map((node: any) =>
      node.type === 'raw' && /^\s*<img\s[^>]*>\s*$/.test(node.value)
        ? { type: 'element', tagName: 'figure', properties: { className: ['shot', 'panel'] }, children: [{ ...node, value: node.value.trim() }] }
        : node,
    );
    visit(tree, 'element', (node: any, index, parent: any) => {
      if (!parent || index === undefined || parent.type !== 'root') return;
      const image = isImage(node) ? node : node.tagName === 'p' && node.children.filter((c: any) => !isBlank(c)).length === 1 ? node.children.find(isImage) : undefined;
      if (!image) return;
      parent.children[index] = { type: 'element', tagName: 'figure', properties: { className: ['shot', 'panel'] }, children: [image] };
      return SKIP;
    });
  };
}

function rehypeTables() {
  return (tree: any) =>
    visit(tree, 'element', (node: any, index, parent: any) => {
      if (node.tagName !== 'table' || parent?.properties?.className?.includes('table')) return;
      parent.children[index!] = { type: 'element', tagName: 'div', properties: { className: ['table'] }, children: [node] };
      return [SKIP, index! + 1];
    });
}

function rehypeCodeCopy() {
  return (tree: any) =>
    visit(tree, 'element', (node: any, index, parent: any) => {
      if (node.tagName !== 'pre' || parent?.properties?.className?.includes('code')) return;
      const button = {
        type: 'element',
        tagName: 'button',
        properties: { type: 'button', className: ['copy-code', 'button', 'small', 'white'], hidden: true, dataPagefindIgnore: '' },
        children: [{ type: 'text', value: 'Copy' }],
      };
      parent.children[index!] = { type: 'element', tagName: 'div', properties: { className: ['code'] }, children: [node, button] };
      return [SKIP, index! + 1];
    });
}

const revealTags = new Set(['figure', 'ol']);
const revealClasses = ['callout', 'table', 'code'];

function rehypeReveal() {
  return (tree: any) => {
    for (const node of tree.children) {
      if (node.type !== 'element') continue;
      const className: string[] = node.properties.className ?? [];
      if (revealTags.has(node.tagName) || revealClasses.some((name) => className.includes(name))) node.properties.className = [...className, 'reveal'];
    }
  };
}

const processor = await createMarkdownProcessor({
  rehypePlugins: [rehypeRepoLinks, rehypeCallouts, rehypeFigures, rehypeTables, rehypeCodeCopy, rehypeReveal],
  shikiConfig: { themes: { light: 'github-light', dark: 'github-dark' } },
});

const rendered = await Promise.all(
  readGuide().map(async (file) => {
    const { code, metadata } = await processor.render(file.markdown);
    return { ...file, html: code, headings: metadata.headings as GuidePage['headings'] };
  }),
);

const anchors: Record<string, string> = {};
for (const { slug } of rendered) anchors[slug] = `/docs/${slug}/`;
for (const { slug, headings } of rendered) {
  for (const h of headings) anchors[h.slug] ??= `/docs/${slug}/#${h.slug}`;
}

export const pages: GuidePage[] = rendered.map(({ slug, title, summary, group, file, markdown, headings, html }) => {
  let images = 0;
  const words = markdown.replace(/<[^>]+>|\]\([^)]*\)/g, ' ').split(/\s+/).filter(Boolean).length;
  return {
    slug,
    title,
    summary,
    group,
    file,
    minutes: Math.max(1, Math.round(words / 220)),
    headings,
    html: html
      .replace(/href="#([^"]+)"/g, (match, id) => (anchors[id] ? `href="${anchors[id]}"` : match))
      .replace(/<img src="(?:\.\.\/)+docs\/media\/([^"]+)"([^>]*?)\s*\/?>/g, (match, file, rest) => mediaImage(match, file, rest, images++ === 0)),
  };
});
