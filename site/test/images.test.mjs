// Every picture the page names is there, and no other.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';

const root = new URL('../public/', import.meta.url);
const view = readFileSync(new URL('view.js', root), 'utf8');

test('the page and public/img hold the same pictures', () => {
  const named = [...view.matchAll(/img\/([\w-]+)\.webp/g)].map((m) => m[1]);
  // The two groups that are drawn in layers: ${[...].map((n) => ... `img/PREFIX${n}.webp`)}
  for (const [, list, prefix] of view.matchAll(/\$\{\[([^\]]+)\]\.map\(\(n[^)]*\) => html`<img[^>]*?img\/([\w-]*)\$\{n\}\.webp/g)) {
    named.push(...[...list.matchAll(/'([\w-]+)'/g)].map((m) => prefix + m[1]));
  }
  const files = readdirSync(new URL('img/', root)).map((f) => f.replace(/\.webp$/, ''));
  assert.deepEqual([...new Set(named)].sort(), files.sort());
});
