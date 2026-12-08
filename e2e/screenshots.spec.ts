import { fileURLToPath } from 'node:url';
import { test, type Page } from '@playwright/test';
import { reload, restoreDemo } from './app';

const folder = fileURLToPath(new URL('../docs/screenshots/', import.meta.url));

/** Opens a page afresh, so no toast is left, and lets its entrance finish. */
async function shoot(page: Page, path: string, name: string) {
  await page.goto(`/#${path}`);
  await reload(page);
  await page.waitForTimeout(5_000);
  await page.screenshot({ path: `${folder}${name}.png` });
}

test('screenshots', async ({ page }) => {
  test.setTimeout(180_000);
  await restoreDemo(page);
  // The restore is written in the background; give it time before reloading.
  await page.waitForTimeout(2_000);

  await shoot(page, '/', 'home');
  await shoot(page, '/hareketler', 'movements');
  await shoot(page, '/cuzdan', 'wallet');
  await shoot(page, '/butce', 'budget');

  await page.emulateMedia({ colorScheme: 'dark' });
  await shoot(page, '/', 'home-dark');

  await page.emulateMedia({ colorScheme: 'light' });
  await page.setViewportSize({ width: 390, height: 844 });
  await shoot(page, '/', 'home-phone');
});
