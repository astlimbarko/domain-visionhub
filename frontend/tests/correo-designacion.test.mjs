import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normalizarCorreoDesignacion, crearControlCorreo } from '../src/utils/correo-designacion.ts';
const persona = { id: 'existente', nombre: 'Persona existente' };
test('normaliza correo sin aceptar valores incompletos', () => {
  assert.equal(normalizarCorreoDesignacion(' Usuario@Ejemplo.com '), 'usuario@ejemplo.com');
  for (const invalido of ['', 'persona', 'a@@ejemplo.com', 'a b@ejemplo.com', 'a@ejemplo']) {
    assert.throws(() => normalizarCorreoDesignacion(invalido));
  }
});
test('con correo continúa sin abrir otra ficha ni pedir correo', async () => {
  const control = crearControlCorreo(); const recibidos = [];
  await control.verificar(persona, async id => { assert.equal(id, persona.id); return 'contacto@ejemplo.com'; }, c => recibidos.push(c), () => assert.fail('No corresponde pedir correo'));
  assert.deepEqual(recibidos, ['contacto@ejemplo.com']);
});
test('sin correo espera la confirmación y continúa una sola vez', async () => {
  const control = crearControlCorreo(); const recibidos = []; let pendiente;
  await control.verificar(persona, async () => null, c => recibidos.push(c), p => pendiente=p);
  assert.deepEqual(recibidos, []); assert.equal(pendiente.persona.id, persona.id);
  pendiente.continuar('nuevo@ejemplo.com'); pendiente.continuar('repetido@ejemplo.com');
  assert.deepEqual(recibidos, ['nuevo@ejemplo.com']);
});
test('cancelar no asigna ni crea cuentas', async () => {
  const control = crearControlCorreo(); let pendiente;
  await control.verificar(persona, async () => null, () => assert.fail('Cancelado'), p => pendiente=p);
  control.cancelar(); pendiente.continuar('nuevo@ejemplo.com');
});
test('error consultando ficha no permite continuar silenciosamente', async () => {
  const control = crearControlCorreo();
  await assert.rejects(control.verificar(persona, async () => { throw new Error('RLS'); }, () => assert.fail('No asignar'), () => assert.fail('No inventar correo faltante')), /RLS/);
});
test('cancelación descarta respuestas tardías', async () => {
  const control = crearControlCorreo(); let resolver;
  const leyendo = control.verificar(persona, () => new Promise(r => resolver=r), () => assert.fail('No asignar'), () => assert.fail('No abrir después de cancelar'));
  control.cancelar(); resolver('correo@ejemplo.com'); await leyendo;
});
test('al elegir otra persona no se continúa con la respuesta anterior', async () => {
  const control = crearControlCorreo(); let resolver; const recibidos=[];
  const anterior = control.verificar(persona, () => new Promise(r => resolver=r), () => assert.fail('Respuesta obsoleta'), () => assert.fail('Respuesta obsoleta'));
  await control.verificar({ id: 'otra', nombre: 'Otra' }, async () => 'otra@ejemplo.com', c => recibidos.push(c), () => assert.fail('Ya tiene correo'));
  resolver('anterior@ejemplo.com'); await anterior;
  assert.deepEqual(recibidos, ['otra@ejemplo.com']);
});
