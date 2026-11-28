const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const ts = require('typescript');
const assert = require('node:assert/strict');
const state = { isAuthenticated: true, contextoActivo: { rolUI: 'SUBLIDER_CDP' } };
let requests = 0;
global.window = { dispatchEvent: () => {} };
global.fetch = async () => { requests++; return new Response('[]', { status: 200 }); };
const file = path.resolve(__dirname, '../src/preview-ui/read-only-fetch.ts');
const loaded = new Module(file, module);
loaded.require = id => {
  assert.equal(id, '@/store/auth.store');
  return { useAuthStore: { getState: () => state } };
};
const source = fs.readFileSync(file, 'utf8').replace('import.meta.env.VITE_SUPABASE_URL', JSON.stringify('https://supabase.invalid'));
loaded._compile(ts.transpileModule(source, { compilerOptions: { module: ts.ModuleKind.CommonJS } }).outputText, file);
const send = loaded.exports.readOnlyFetch;
(async () => {
  for (const name of ['fn_listar_redes', 'fn_cargo_vigente_cdp', 'fn_eventos_cdp', 'fn_cumpleanos_cdp', 'fn_proximos_cdp', 'fn_afirmacion_buscar_membresia', 'fn_es_rol_superior_de_cdp']) {
    assert.equal((await send(`https://supabase.invalid/rest/v1/rpc/${name}`, { method: 'POST' })).status, 200);
  }
  const before = requests;
  for (const name of ['fn_cdp_actualizar_horario', 'fn_asignar_cargo_cdp', 'fn_registrar_evangelizado', 'fn_registrar_ingresos_reporte']) {
    assert.equal((await send(`https://supabase.invalid/rest/v1/rpc/${name}`, { method: 'POST' })).status, 403);
  }
  assert.equal((await send('https://supabase.invalid/rest/v1/casa_de_paz', { method: 'PATCH', body: '{}' })).status, 403);
  assert.equal(requests, before, 'Subleader writes must never reach transport');
  state.contextoActivo.rolUI = 'LIDER_RED';
  assert.equal((await send('https://supabase.invalid/rest/v1/rpc/fn_eventos_cdp', { method: 'POST' })).status, 403);
  state.contextoActivo.rolUI = 'LIDER_CDP';
  assert.equal((await send('https://supabase.invalid/rest/v1/casa_de_paz', { method: 'PATCH', body: '{}' })).status, 200, 'Existing leader fence behavior must remain unchanged');
  console.log('Subleader lookups allowed; write fence and other-role restrictions preserved. No real network.');
})().catch(error => { console.error(error); process.exitCode = 1; });
