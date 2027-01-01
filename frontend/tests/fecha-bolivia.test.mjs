import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fechaBolivia, horaBolivia, rangoBolivia } from '../src/utils/fecha-bolivia.ts';
import { filtrarPorFecha } from '../src/utils/filtro-fechas.ts';

const casos = [
  ['2026-12-20T23:59:59Z', '2026-12-20'], // 19:59:59 Bolivia
  ['2026-12-21T00:00:00Z', '2026-12-20'], // 20:00 Bolivia
  ['2026-12-21T00:30:00Z', '2026-12-20'], // ejemplo Daniel
  ['2026-12-21T03:59:59Z', '2026-12-20'],
  ['2026-12-21T04:00:00Z', '2026-12-21'], // medianoche Bolivia
  ['2026-12-01T00:30:00Z', '2026-11-30'],
  ['2027-01-01T00:30:00Z', '2026-12-31'],
  ['2027-01-01T04:00:00Z', '2027-01-01'],
  ['2028-03-01T00:30:00Z', '2028-02-29'],
];
for (const [instante, esperado] of casos) {
  test(`día Bolivia ${instante}`, () => assert.equal(fechaBolivia(new Date(instante)), esperado));
}
test('hora de auditoría se presenta en Bolivia, sin mutar el instante', () => {
  const instante = '2026-12-21T00:30:00Z';
  assert.match(horaBolivia(instante), /08:30.*p/);
  assert.equal(new Date(instante).toISOString(), '2026-12-21T00:30:00.000Z');
});
test('presets usan el día Bolivia al cambiar de año UTC', () => {
  const ahora = new Date('2027-01-01T00:30:00Z');
  assert.deepEqual(rangoBolivia('HOY', ahora), { desde: '2026-12-31', hasta: '2026-12-31' });
  assert.deepEqual(rangoBolivia('AYER', ahora), { desde: '2026-12-30', hasta: '2026-12-30' });
  assert.deepEqual(rangoBolivia('ULTIMOS_7', ahora), { desde: '2026-12-25', hasta: '2026-12-31' });
  assert.deepEqual(rangoBolivia('ESTE_MES', ahora), { desde: '2026-12-01', hasta: '2026-12-31' });
  assert.equal(rangoBolivia('TODO', ahora), null);
  assert.equal(rangoBolivia('PERSONALIZADO', ahora), null);
});
test('ayer cruza correctamente año y febrero bisiesto', () => {
  assert.deepEqual(rangoBolivia('AYER', new Date('2027-01-01T04:00:00Z')), { desde: '2026-12-31', hasta: '2026-12-31' });
  assert.deepEqual(rangoBolivia('AYER', new Date('2028-03-01T04:00:00Z')), { desde: '2028-02-29', hasta: '2028-02-29' });
});
test('asistencia nocturna aparece el domingo; filtro conserva históricos y fechas manuales', () => {
  const registros = [
    { id: 'nuevo', fecha: fechaBolivia(new Date('2026-12-21T00:30:00Z')) },
    { id: 'historico', fecha: '2026-12-21' },
    { id: 'manual', fecha: '2026-11-30' },
  ];
  const antes = structuredClone(registros);
  assert.deepEqual(filtrarPorFecha(registros, rangoBolivia('HOY', new Date('2026-12-21T00:30:00Z'))).map(r => r.id), ['nuevo']);
  assert.deepEqual(filtrarPorFecha(registros, { desde: '2026-11-30', hasta: '2026-11-30' }).map(r => r.id), ['manual']);
  assert.deepEqual(registros, antes);
  assert.equal(filtrarPorFecha(registros, null), registros);
});

