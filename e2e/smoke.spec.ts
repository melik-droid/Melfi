import { expect, test } from '@playwright/test';
import { openApp, reload, restoreDemo } from './app';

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

// A build without sqlite3.wasm or drift_worker.js still draws, but loses data.
test('saves data across a reload', async ({ page }) => {
  await restoreDemo(page);
  await reload(page);
  await page.goto('/#/cuzdan');

  await expect(page.getByText('Demo Kart').or(page.getByLabel(/Demo Kart/)).first()).toBeVisible();
});
