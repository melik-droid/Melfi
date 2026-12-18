import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseChangelog } from '../build-releases.mjs';

const sample = `# Changelog

## [Unreleased]

### Highlights

- Not out yet.

## [0.3.0] - 2026-12-18

### Highlights

- Savings: goals and a wish list.
- Money stays in its account.
- Buy a wish in one tap.

<!-- tr
- Birikim: hedefler ve istek listesi.
- Para hesabında kalır.
- İstek tek dokunuşla gidere dönüşür.
-->

### Added

- Long text.

## [0.2.0] - 2026-12-09

### Highlights

- English as an interface language.

### Changed

- Something.

## [0.1.0] - 2026-12-08

### Added

- First release.
`;

test('reads highlights in both languages', () => {
  const r = parseChangelog(sample);
  assert.deepEqual(r[0], {
    v: 'v0.3.0',
    date: '2026-12-18',
    en: ['Savings: goals and a wish list.', 'Money stays in its account.', 'Buy a wish in one tap.'],
    tr: ['Birikim: hedefler ve istek listesi.', 'Para hesabında kalır.', 'İstek tek dokunuşla gidere dönüşür.'],
  });
});

test('skips Unreleased', () => {
  assert.ok(parseChangelog(sample).every((r) => r.v.startsWith('v0.')));
});

test('drops a version without highlights', () => {
  assert.deepEqual(parseChangelog(sample).map((r) => r.v), ['v0.3.0', 'v0.2.0']);
});

test('falls back to English when the Turkish block is missing', () => {
  const v2 = parseChangelog(sample)[1];
  assert.deepEqual(v2.tr, ['English as an interface language.']);
});

test('strips markdown marks', () => {
  const text = '## [1.0.0] - 2027-01-01\n\n### Highlights\n\n- Press `N` for **quick** add.\n';
  assert.deepEqual(parseChangelog(text)[0].en, ['Press N for quick add.']);
});

test('the real changelog has highlights for 0.1.0 to 0.3.0', () => {
  const text = readFileSync(new URL('../../CHANGELOG.md', import.meta.url), 'utf8');
  const r = parseChangelog(text);
  assert.deepEqual(r.map((x) => x.v).slice(-3), ['v0.3.0', 'v0.2.0', 'v0.1.0']);
  for (const x of r) {
    for (const lang of ['en', 'tr']) {
      assert.ok(x[lang].length >= 1 && x[lang].length <= 3, x.v + ' ' + lang);
    }
  }
});
