// The privacy pages, Turkish and English, and what the landing page says about sync.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { TEXT } from '../public/text.js';

const file = (name) => new URL('../public/' + name, import.meta.url);
const read = (name) => (existsSync(file(name)) ? readFileSync(file(name), 'utf8') : '');
const count = (html, tag) => html.split('<' + tag + '>').length - 1;

const pages = [
  { lang: 'tr', name: 'gizlilik', other: 'privacy', otherLang: 'en', days: ['7 gün', '30 gün'] },
  { lang: 'en', name: 'privacy', other: 'gizlilik', otherLang: 'tr', days: ['7 days', '30 days'] },
];

for (const { lang, name, other, otherLang, days } of pages) {
  const html = read(name + '.html');

  test(`/${name} is there and links to the other language and home`, () => {
    assert.ok(existsSync(file(name + '.html')));
    assert.match(html, new RegExp(`<a [^>]*href="/${other}"[^>]*hreflang="${otherLang}"`));
    assert.match(html, /<a [^>]*href="\/"/);
  });

  test(`/${name} runs no script but theme.js`, () => {
    assert.deepEqual(html.match(/<script[^>]*>/g), ['<script src="theme.js">']);
  });

  test(`/${name} names who holds what, where and for how long`, () => {
    for (const word of ['Supabase', 'Frankfurt', 'Resend', 'Cloudflare', 'Google', ...days]) {
      assert.ok(html.includes(word), word);
    }
  });

  test(`/${name} gives an address to write to`, () => {
    assert.match(html, /<a href="mailto:([^"]+)">\1<\/a>/);
  });

  test(`/${name} keeps its language, whatever the reader's is`, () => {
    assert.match(html, new RegExp(`<html lang="${lang}" data-lang="${lang}">`));
    assert.equal(langAfterTheme({ page: lang, saved: otherLang, system: otherLang }), lang);
  });
}

test('the two pages have the same parts', () => {
  const [tr, en] = pages.map((p) => read(p.name + '.html'));
  assert.ok(count(tr, 'h2') > 0);
  for (const tag of ['h1', 'h2', 'p', 'li']) assert.equal(count(tr, tag), count(en, tag), tag);
});

// The owner's name and address come last. Until then this one test fails.
test('no mark is left on the privacy pages', () => {
  for (const { name } of pages) {
    assert.ok(existsSync(file(name + '.html')));
    assert.doesNotMatch(read(name + '.html'), /\{\{/);
  }
});

test('theme.js still picks the landing page language', () => {
  assert.equal(langAfterTheme({ page: null, saved: 'en', system: 'tr' }), 'en');
  assert.equal(langAfterTheme({ page: null, saved: null, system: 'tr' }), 'tr');
});

test('the landing page says that Melfi syncs', () => {
  assert.equal(TEXT.tr.phone, 'Aynı hesapla açtığın telefon ve tarayıcılar aynı kayıtları gösterir. Eşitleme isteğe bağlı; açmazsan veriler cihazında kalır.');
  assert.equal(TEXT.en.phone, 'Phones and browsers signed in to the same account show the same records. Sync is optional; without it your data stays on the device.');
  assert.doesNotMatch(read('text.js'), /henüz yok|do not sync yet/);
});

test('the footer links to the privacy page of its language', () => {
  assert.equal(TEXT.tr.privacy, 'Gizlilik');
  assert.equal(TEXT.en.privacy, 'Privacy');
  assert.equal(TEXT.tr.privacyUrl, '/gizlilik');
  assert.equal(TEXT.en.privacyUrl, '/privacy');
  const footer = read('view.js').match(/<footer[\s\S]*<\/footer>/)[0];
  assert.match(footer, /<a href=\$\{V\.t\.privacyUrl\}[^>]*>\$\{V\.t\.privacy\}<\/a>/);
});

/** Runs theme.js on a page whose <html> has data-lang=[page], and gives the lang it leaves. */
function langAfterTheme({ page, saved, system }) {
  const attrs = page ? { lang: page, 'data-lang': page } : { lang: 'en' };
  runInNewContext(read('theme.js'), {
    window: {},
    navigator: { language: system },
    localStorage: { getItem: (key) => (key === 'melfi-site-lang' ? saved : null) },
    document: {
      documentElement: {
        getAttribute: (k) => attrs[k] ?? null,
        setAttribute: (k, v) => { attrs[k] = v; },
      },
      querySelector: () => null,
    },
  });
  return attrs.lang;
}
