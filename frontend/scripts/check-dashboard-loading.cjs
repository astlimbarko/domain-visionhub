// Real QueryObserver lifecycle with service stubs: never contacts Supabase.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const ts = require('typescript');
const { QueryClient, QueryObserver } = require('@tanstack/react-query');

const calls = [];
const services = new Proxy({}, { get: (_, name) => async () => { calls.push(name); return []; } });
const file = path.resolve(__dirname, '../src/hooks/useReporte.ts');
const loaded = new Module(file, module);
loaded.require = id => {
  if (id === '@tanstack/react-query') return { useQuery: options => options };
  if (id === '@/services/reporte.service') return services;
  throw new Error(`Unexpected dependency: ${id}`);
};
loaded._compile(ts.transpileModule(fs.readFileSync(file, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS },
}).outputText, file);

async function waitFor(predicate) {
  for (let i = 0; i < 100; i++) {
    if (predicate()) return;
    await new Promise(resolve => setTimeout(resolve, 5));
  }
  throw new Error('Query lifecycle did not settle');
}

(async () => {
  for (const name of ['useTestimoniosCdp', 'useHistorialReportes', 'useReunionesNoRealizadas']) {
    calls.length = 0;
    const hook = loaded.exports[name];
    const options = enabled => hook('casa-a', '2026-01-01', '2026-12-31', enabled);
    assert.equal(hook('casa-a', '2026-01-01', '2026-12-31').enabled, true);
    assert.equal(hook(undefined, '2026-01-01', '2026-12-31', true).enabled, false);
    assert.deepEqual(options(false).queryKey, options(true).queryKey);
    assert.notDeepEqual(options(true).queryKey, hook('casa-b', '2026-01-01', '2026-12-31', true).queryKey);
    const client = new QueryClient({ defaultOptions: { queries: { staleTime: 30_000, retry: false } } });
    const observer = new QueryObserver(client, options(false));
    const unsubscribe = observer.subscribe(() => {});
    try {
      await new Promise(resolve => setTimeout(resolve, 10));
      assert.equal(calls.length, 0, 'Closed tab must not request data');
      observer.setOptions(options(true));
      await waitFor(() => observer.getCurrentResult().isSuccess);
      assert.equal(calls.length, 1);
      observer.setOptions(options(false));
      observer.setOptions(options(true));
      assert.equal(calls.length, 1, 'Fresh cache must be reused');
      observer.setOptions(options(false));
      await client.invalidateQueries({ queryKey: options(false).queryKey });
      assert.equal(calls.length, 1, 'Invalidation must not fetch a disabled tab');
      observer.setOptions(options(true));
      await waitFor(() => calls.length === 2 && !observer.getCurrentResult().isFetching);
      console.log(`${name}: deferred entry, cache reuse, invalidation and CdP separation passed`);
    } finally {
      unsubscribe(); observer.destroy(); client.clear();
    }
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
