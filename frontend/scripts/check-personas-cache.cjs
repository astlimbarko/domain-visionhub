const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const ts = require('typescript');
const invalidated = [];
const queryClient = { invalidateQueries: ({ queryKey }) => { invalidated.push(queryKey); return Promise.resolve(); } };
function load(name) {
  const file = path.resolve(__dirname, `../src/hooks/${name}.ts`);
  const loaded = new Module(file, module);
  loaded.require = id => {
    if (id === '@tanstack/react-query') return { useQuery: value => value, useMutation: value => value, useQueryClient: () => queryClient };
    if (id.startsWith('@/services/')) return {};
    throw new Error(`Unexpected dependency: ${id}`);
  };
  loaded._compile(ts.transpileModule(fs.readFileSync(file, 'utf8'), { compilerOptions: { module: ts.ModuleKind.CommonJS } }).outputText, file);
  return loaded.exports;
}
const people = load('usePersonas');
assert.equal(people.usePersonasDeCdp('casa-a').staleTime, 60_000);
assert.notDeepEqual(people.usePersonasDeCdp('casa-a').queryKey, people.usePersonasDeCdp('casa-b').queryKey);
for (const [name, params] of [
  ['useActualizarIdentidad', ['persona-a']],
  ['useCrearPersonaCdp', ['casa-a']],
  ['useMoverPersonaRed', ['persona-a']],
  ['useActualizarFechaNacimientoBasica', []],
]) {
  invalidated.length = 0;
  people[name](...params).onSuccess({}, { personaId: 'persona-a' });
  assert(invalidated.some(key => key[0] === 'personas'), `${name}: missing roster invalidation`);
  assert(invalidated.some(key => key[0] === 'dashboard'), `${name}: missing dashboard invalidation`);
  assert(invalidated.some(key => key[0] === 'calendario' && key[1] === 'cumpleanos'), `${name}: missing birthdays invalidation`);
  console.log(`${name}: dependent caches invalidated without executing a mutation`);
}
const calendar = load('useCalendario');
invalidated.length = 0;
calendar.useCrearEvento('casa-a').onSuccess();
assert(invalidated.some(key => key[1] === 'eventos' && key[2] === 'casa-a'));
assert(invalidated.some(key => key[1] === 'proximos' && key[2] === 'casa-a'));
console.log('Calendar event mutation invalidates the active CdP caches');
