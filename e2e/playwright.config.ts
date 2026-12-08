import { defineConfig, devices } from '@playwright/test';

// Without BASE_URL the release build in ../build/web is served locally.
const baseURL = process.env.BASE_URL;

export default defineConfig({
  testDir: '.',
  // Screenshots rewrite committed images, so they only run when asked.
  testIgnore: process.env.SCREENSHOTS ? [] : ['screenshots.spec.ts'],
  timeout: 90_000,
  expect: { timeout: 30_000 },
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : 'list',
  use: {
    ...devices['Desktop Chrome'],
    baseURL: baseURL ?? 'http://127.0.0.1:8765',
    viewport: { width: 1440, height: 900 },
    locale: 'tr-TR',
    timezoneId: 'Europe/Istanbul',
    trace: 'retain-on-failure',
  },
  webServer: baseURL
    ? undefined
    : {
        command: 'python3 -m http.server 8765 --bind 127.0.0.1 --directory ../build/web',
        url: 'http://127.0.0.1:8765',
        reuseExistingServer: false,
      },
});
