const { spawn } = require('node:child_process');
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const origin = 'http://127.0.0.1:18777';

(async () => {
  const server = spawn(process.execPath, ['node_modules/vite/bin/vite.js', 'preview', '--outDir', 'dist-perf-qa', '--base=/v2/', '--host', '127.0.0.1', '--port', '18777'], { windowsHide: true, stdio: 'ignore' });
  let browser;
  try {
    for (let i = 0; i < 50; i++) {
      try { if ((await fetch(`${origin}/v2/scripts/performance/qa.html`)).ok) break; } catch {}
      await new Promise(resolve => setTimeout(resolve, 200));
    }
    browser = await chromium.launch({ channel: 'chrome', headless: true });
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.addInitScript(() => { window.__VISIONHUB_PERF_QA__ = true; });
    await page.route('**/*', route => {
      const request = route.request(), url = new URL(request.url());
      if (url.origin === origin) return route.continue();
      if (url.pathname.startsWith('/rest/v1/')) return route.fulfill({ status: 200, contentType: 'application/json', body: request.headers().accept?.includes('object') ? 'null' : '[]' });
      return route.abort();
    });
    for (const width of [1440, 900, 768]) for (const dark of [false, true]) {
      await page.setViewportSize({ width, height: 500 });
      await page.goto(`${origin}/v2/scripts/performance/qa.html?shell=true`);
      const sidebar = page.locator('aside[data-cdp-part="sidebar"]');
      await sidebar.waitFor();
      await page.evaluate(value => document.documentElement.classList.toggle('dark', value), dark);
      const trigger = page.getByText('Probar modal', { exact: true });
      await trigger.scrollIntoViewIfNeeded();
      await trigger.focus();
      await sidebar.evaluate(element => { element.scrollTop = 100; });
      const snapshot = () => page.evaluate(() => {
        const menu = document.querySelector('aside[data-cdp-part="sidebar"]');
        return { pageY: window.scrollY, menuY: menu.getBoundingClientRect().y, menuScroll: menu.scrollTop,
          logoY: menu.querySelector('[data-cdp-logo]').getBoundingClientRect().y };
      });
      const before = await snapshot();
      await trigger.press('Enter');
      await page.getByRole('dialog').waitFor();
      const during = await snapshot();
      await page.keyboard.press('Escape');
      await page.getByRole('dialog').waitFor({ state: 'hidden' });
      const after = await snapshot();
      console.log(JSON.stringify({ width, dark, before, during, after }));
      if (!process.env.MEASURE_ONLY) {
        for (const key of Object.keys(before)) {
          assert(Math.abs(before[key] - during[key]) < 1, `Opening changes ${key}`);
          assert(Math.abs(before[key] - after[key]) < 1, `Closing changes ${key}`);
        }
      }
    }
    assert.deepEqual(errors, []);
  } finally { if (browser) await browser.close(); server.kill(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
