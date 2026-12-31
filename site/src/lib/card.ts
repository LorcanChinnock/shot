import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

export function cardURL(image: string, site: URL | undefined): URL {
  const url = new URL(image, site);
  const picture = readFileSync(resolve(process.cwd(), `public${image}`));
  url.searchParams.set('v', createHash('sha256').update(picture).digest('hex').slice(0, 8));
  return url;
}
