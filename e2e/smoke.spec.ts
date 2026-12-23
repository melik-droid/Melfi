import { expect, test } from '@playwright/test';
import { demoCard, openApp, reload, restoreDemo } from './app';

test('loads with no errors', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (error) => errors.push(error.message));
  page.on('console', (message) => {
    if (message.type() === 'error') errors.push(message.text());
  });

  await openApp(page);

  await expect(page.getByText('Özet').first()).toBeVisible();
  expect(errors).toEqual([]);
});

// The engine and all fonts come with the app, so no other company learns who
// opens it. Only a character that no bundled font has, such as an emoji, is
// still fetched from Google's font server.
test('asks no other host for anything', async ({ page, baseURL }) => {
  const others = new Set<string>();
  page.on('request', (request) => {
    const url = new URL(request.url());
    if (['data:', 'blob:'].includes(url.protocol)) return;
    if (url.origin !== new URL(baseURL!).origin) others.add(url.origin);
  });

  await openApp(page);
  for (const path of ['/hareketler', '/cuzdan', '/ayarlar']) {
    await page.goto(`/#${path}`);
    // A font is fetched only after the first text that needs it is drawn.
    await page.waitForTimeout(1_500);
  }

  expect([...others]).toEqual([]);
});

// A build without sqlite3.wasm or drift_worker.js still draws, but loses data.
test('saves data across a reload', async ({ page }) => {
  await restoreDemo(page);
  await reload(page);

  await expect(demoCard(page)).toBeVisible();
});
