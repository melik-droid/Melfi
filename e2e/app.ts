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

/** Opens the app as a new user does, through the first launch, then `path`. */
export async function openApp(page: Page, path = '/') {
  await page.clock.setFixedTime(today);
  await page.goto('/');
  await enableSemantics(page);
  const start = row(page, 'Başla');
  await start.click();
  await expect(start).toBeHidden();
  if (path !== '/') await page.goto(`/#${path}`);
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
  // The toast is not reliably in the semantics tree; the restored card is.
  // The first "Kapat" is the sheet's button, the second the barrier behind it.
  await page.getByRole('button', { name: 'Kapat' }).first().click();
  await page.goto('/#/cuzdan');
  await expect(demoCard(page)).toBeVisible();
  // The browser saves to disk after the screen has already changed.
  await page.waitForTimeout(2_000);
}

export function demoCard(page: Page) {
  return page.getByText('Demo Kart').or(page.getByLabel(/Demo Kart/)).first();
}
