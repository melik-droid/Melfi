import { fileURLToPath } from 'node:url';
import { expect, type Page } from '@playwright/test';

const demoBackup = fileURLToPath(new URL('./demo-backup.json', import.meta.url));

/** "Today" in the demo data (test/fixtures/demo_backup_test.dart). */
const today = new Date('2026-11-25T12:00:00+03:00');

/**
 * Flutter draws to a canvas; the text and buttons a test can find come from the
 * semantics tree, which is built only once its hidden placeholder is clicked.
 */
async function enableSemantics(page: Page) {
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached' });
  await placeholder.evaluate((element: HTMLElement) => element.click());
}

export async function openApp(page: Page, path = '/') {
  await page.clock.setFixedTime(today);
  await page.goto(`/#${path}`);
  await enableSemantics(page);
}

export async function reload(page: Page) {
  await page.reload();
  await enableSemantics(page);
}

/** A list row's button. Flutter wraps it in a second one with the same name. */
function row(page: Page, name: string) {
  return page.getByRole('button', { name, exact: true }).last();
}

/** Fills the app with the demo data through its own restore screen. */
export async function restoreDemo(page: Page) {
  await openApp(page, '/ayarlar');
  await page.getByRole('button', { name: 'Verilerim' }).click();
  const chooser = page.waitForEvent('filechooser');
  await row(page, 'Yedekten geri yükle').click();
  await (await chooser).setFiles(demoBackup);
  await row(page, 'Geri yükle').click();
  await expect(page.getByText('Yedek geri yüklendi').first()).toBeVisible();
}
