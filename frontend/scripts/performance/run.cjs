const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const origin = process.env.PERF_QA_ORIGIN ?? 'http://127.0.0.1:18576';
const people = Array.from({ length: 1000 }, (_, i) => ({ persona_id: `persona-${i}`, nombre_completo: `Persona QA ${String(i).padStart(4, '0')}`,
  sexo: 'M', edad: 30, ci: null, telefono_principal: null, estado_sigla: 'CRE', estado_nombre: 'Creyente', fecha_ingreso: null,
  es_miembro_formal: true, bautizado: true, rango_miembro: 'CREYENTE', es_sublider: false, ministerios: [] }));
const dashboard = { casa_de_paz: { id: 'casa-qa', nombre: 'Casa QA', red: 'Red QA', red_color: '#059669', miembros_total: 1000, ultima_reunion: null },
  kpi: { miembros_activos: { valor: 1000, anterior: 1000, variacion_pct: 0 }, asistencia_ultima: { valor: 0, anterior: 0, variacion_pct: 0 } },
  miembros: [], alertas: { inactivos: [], reconciliados: [], simpatizantes: [] }, proximos: [] };

(async () => {
  const browser = await chromium.launch({ channel: 'chrome', headless: true });
  try {
    for (const [width, dark] of [[1440, false], [390, true]]) {
      const context = await browser.newContext({ viewport: { width, height: 1000 }, reducedMotion: 'reduce' });
      const page = await context.newPage();
      await page.addInitScript(() => { window.__VISIONHUB_PERF_QA__ = true; });
      const errors = [], requests = [], writes = [];
      page.on('pageerror', error => errors.push(error.message));
      await page.route('**/*', async route => {
        const request = route.request(), url = new URL(request.url());
        if (url.origin === origin) return route.continue();
        if (!url.pathname.startsWith('/rest/v1/')) return route.abort();
        const name = url.pathname.split('/').pop();
        if ((!url.pathname.includes('/rpc/') && !['GET', 'HEAD'].includes(request.method())) || /crear|guardar|eliminar|actualizar|registrar|recalcular/.test(name)) {
          writes.push(name); return route.abort();
        }
        requests.push(name);
        const single = (request.headers().accept ?? '').includes('object');
        let data = single ? null : [];
        if (name === 'fn_dashboard_lider_cdp') data = dashboard;
        if (name === 'fn_personas_de_cdp') data = people;
        if (name === 'fn_criterio') data = 12;
        if (name === 'fn_config_formulario') data = {};
        if (name === 'fn_etiqueta_cdp') data = 'Casa QA';
        if (name === 'fn_cdp_contexto_reporte') data = { etiqueta: 'Casa QA', anfitrion_nombre: 'QA', direccion: 'QA', ciudad: 'QA' };
        if (name === 'casa_de_paz_cargo') data = [{ casa_de_paz_id: 'casa-qa', cargo: { codigo: 'LIDER_CDP' } }];
        if (name === 'casa_de_paz') data = single ? { id: 'casa-qa', dia_reunion: 4, activo: true } : [];
        await new Promise(resolve => setTimeout(resolve, 80));
        return route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(data), headers: { 'access-control-allow-origin': '*' } });
      });
      const cdp = await context.newCDPSession(page);
      await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
      await cdp.send('Network.enable');
      await cdp.send('Network.emulateNetworkConditions', { offline: false, latency: 150, downloadThroughput: 200_000, uploadThroughput: 100_000 });
      const start = Date.now();
      await page.goto(`${origin}/v2/scripts/performance/qa.html`);
      await page.evaluate(d => document.documentElement.classList.toggle('dark', d), dark);
      await page.waitForFunction(() => window.__performanceQa && window.__performanceQa.pending() === 0);
      await page.locator('main h1').first().waitFor();
      console.log(JSON.stringify({ width, dark, page: 'Dashboard', coldMs: Date.now() - start, simulated: '4x CPU; 1.6 Mbps download; 150ms latency; 80ms mocked API delay' }));
      for (const name of ['Personas', 'Reportes', 'Calendario', 'Personas', 'Dashboard']) {
        const before = requests.length, t = Date.now();
        await page.getByRole('link', { name, exact: true }).click();
        const marker = { Personas: '[data-cdp-personas="true"]', Reportes: '[data-ui-report="leader"]',
          Calendario: '[data-calendario-cdp="true"]', Dashboard: '[data-cdp-dashboard="lider"]' }[name];
        await page.locator(marker).waitFor();
        await page.locator('main h1').first().waitFor();
        await page.waitForFunction(() => window.__performanceQa.pending() === 0);
        if (name === 'Personas') {
          const rows = await page.locator('.cdp-personas-fila').count();
          assert(rows > 0 && rows <= 20, `List DOM unbounded: ${rows}`);
        }
        console.log(JSON.stringify({ width, page: name, readyMs: Date.now() - t, mockedApiRequests: requests.length - before }));
        if (name === 'Personas') {
          await page.getByRole('button', { name: 'Nueva persona', exact: true }).click();
          await page.getByRole('dialog').waitFor();
          await page.keyboard.press('Escape');
          await page.getByRole('dialog').waitFor({ state: 'hidden' });
        }
      }
      assert.deepEqual(errors, [], 'Browser runtime errors');
      assert.deepEqual(writes, [], 'Unexpected writes');
      await context.close();
    }
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
