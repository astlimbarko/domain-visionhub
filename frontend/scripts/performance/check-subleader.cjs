const { spawn } = require('node:child_process');
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const origin = 'http://127.0.0.1:18778';

(async () => {
  const server = spawn(process.execPath, ['node_modules/vite/bin/vite.js', 'preview', '--outDir', 'dist-perf-qa', '--base=/v2/', '--host', '127.0.0.1', '--port', '18778'], { windowsHide: true, stdio: 'ignore' });
  let browser;
  try {
    for (let i = 0; i < 50; i++) {
      try { if ((await fetch(`${origin}/v2/scripts/performance/qa.html`)).ok) break; } catch {}
      await new Promise(resolve => setTimeout(resolve, 200));
    }
    browser = await chromium.launch({ channel: 'chrome', headless: true });
    for (const width of [390, 900, 1440]) for (const dark of [false, true]) {
      const context = await browser.newContext({ viewport: { width, height: 1000 }, reducedMotion: 'reduce' });
      const page = await context.newPage();
      const errors = [], writes = [];
      page.on('pageerror', error => errors.push(error.message));
      await page.addInitScript(value => { localStorage.setItem('visionhub-ui-real-mode', value ? 'dark' : 'light'); window.__VISIONHUB_PERF_QA__ = true; window.__blockedReads = 0; window.__blockedPaths = [];
        const Original = window.Request;
        window.Request = class extends Original { constructor(...args) { super(...args); window.__lastRequestedPath = new URL(this.url).pathname; } };
        window.addEventListener('preview-write-blocked', () => { window.__blockedReads++; window.__blockedPaths.push(window.__lastRequestedPath); }); }, dark);
      await page.route('**/*', route => {
        const request = route.request(), url = new URL(request.url());
        if (url.origin === origin) return route.continue();
        if (!url.pathname.startsWith('/rest/v1/')) return route.abort();
        const name = url.pathname.split('/').pop();
        if ((!url.pathname.includes('/rpc/') && !['GET', 'HEAD'].includes(request.method())) || /crear|guardar|eliminar|actualizar|registrar/.test(name)) {
          writes.push(name); return route.abort();
        }
        const single = (request.headers().accept ?? '').includes('object');
        let data = single ? null : [];
        if (name === 'fn_mi_cdp_perfil') data = { nombre: 'Casa QA', activo: true, modalidad: 'PRESENCIAL', fecha_creacion: '2026-01-01', dia_reunion: 4, hora_reunion: '20:00:00', red_nombre: 'Red QA' };
        if (name === 'fn_listar_redes') data = [{ id: 'red-qa', nombre: 'Red QA', color: '#059669' }];
        if (name === 'fn_dashboard_sublider_cdp') data = { casa_de_paz: { id: 'casa-qa', red: 'Red QA', red_color: '#059669' } };
        if (name === 'fn_criterio') data = 12;
        if (name === 'fn_config_formulario') data = {};
        if (name === 'fn_es_rol_superior_de_cdp') data = false;
        if (name === 'fn_etiqueta_cdp') data = 'Casa QA';
        if (name === 'fn_cdp_contexto_reporte') data = { etiqueta: 'Casa QA', anfitrion_nombre: 'QA', direccion: 'QA', ciudad: 'QA' };
        if (name === 'casa_de_paz_cargo') data = [{ casa_de_paz_id: 'casa-qa', cargo: { codigo: 'SUBLIDER_CDP' } }];
        if (name === 'casa_de_paz') data = single ? { id: 'casa-qa', dia_reunion: 4, activo: true } : [];
        return route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(data) });
      });
      await page.goto(`${origin}/v2/scripts/performance/qa.html?subleader=1`);
      await page.evaluate(value => document.documentElement.classList.toggle('dark', value), dark);
      await page.locator('[data-leader-mobile-host]').waitFor();
      assert.equal(await page.locator('.access-card').count(), 4);
      await page.locator('.identity-role').getByText('Sublíder de Casa de Paz', { exact: true }).waitFor();
      assert.equal(await page.getByRole('button', {name: 'Papeletas Próximamente'}).isDisabled(), true);
      const nav = page.getByRole('navigation', { name: 'QA navigation' });
      for (const [name, marker] of [
        ['Perfil', '[data-cdp-perfil="true"]'], ['Personas', '[data-cdp-personas="true"]'],
        ['Reportes', '[data-cdp-report-form="true"]'], ['Calendario', '[data-calendario-cdp="true"]'],
        ['Evangelismo', '[data-cdp-evangelismo="true"]'], ['Historial-reportes', '[data-cdp-historial="true"]'],
        ['Historial-asistencia', '[data-cdp-attendance="true"]'],
      ]) {
        await nav.getByRole('link', { name, exact: true }).click();
        await page.locator(marker).waitFor();
        await page.waitForFunction(() => window.__performanceQa.pending() === 0);
        assert.equal(await page.getByRole('button', { name: /Nueva persona|Asignar sublíder|Editar reunión|Cambiar de Red/i }).count(), 0, `Leader-only control in ${name}`);
        if (name === 'Evangelismo') assert.equal(await page.getByRole('button', { name: 'Nuevo evangelizado', exact: true }).count(), 1, 'Existing subleader evangelism registration must remain available');
        if (name === 'Personas') {
          await page.getByRole('tab', { name: 'Membresía', exact: true }).click();
          await page.locator('[data-cdp-membresia="true"]').waitFor();
        }
        if (!await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)) {
          console.log(await page.locator('body *').evaluateAll(es => es.filter(e => e.getBoundingClientRect().right > innerWidth + 1).slice(0, 12).map(e => ({ tag: e.tagName, cls: e.className, right: e.getBoundingClientRect().right }))));
          fs.mkdirSync('test-results', { recursive: true });
          await page.screenshot({ path: 'test-results/subleader-overflow.png', fullPage: true });
          throw new Error(`Horizontal overflow in ${name} at ${width}`);
        }
        if (name === 'Perfil' && dark && width !== 900) {
          fs.mkdirSync('test-results', { recursive: true });
          await page.screenshot({ path: `test-results/subleader-${width}.png`, fullPage: true });
        }
      }
      if (width >= 768) assert.equal(await page.locator('aside').getByRole('link', { name: 'Inicio', exact: true }).count(), 1, 'Inicio must remain available');
      assert.deepEqual(errors, []);
      assert.deepEqual(writes, []);
      assert.deepEqual(await page.evaluate(() => window.__blockedPaths), [], 'Required read blocked by preview fence');
      console.log(`Sublíder: 7 secciones + Membresía, ${width}px, dark=${dark}: aprobado`);
      await context.close();
    }
  } finally { if (browser) await browser.close(); server.kill(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
