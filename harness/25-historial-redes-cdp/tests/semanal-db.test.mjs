import assert from 'node:assert/strict';
import { test, beforeEach, afterEach } from 'node:test';
import { readFile } from 'node:fs/promises';
import { fileURLToPath,pathToFileURL } from 'node:url';
import path from 'node:path';
const runtime=process.env.PGLITE_RUNTIME??fileURLToPath(new URL('../node_modules/@electric-sql/pglite',import.meta.url));
const {PGlite}=await import(pathToFileURL(path.join(runtime,'dist/index.js')));
const C='00000000-0000-0000-0000-000000000001';
const D='00000000-0000-0000-0000-000000000002';
const E='00000000-0000-0000-0000-000000000003';
let db;
const scalar=async(q,p=[])=>Object.values((await db.query(q,p)).rows[0])[0];
const insert=(fecha,mega=null,noRealizada=false)=>scalar('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,fecha_reunion,evento_megafiesta_id,reunion_no_realizada) VALUES($1,$2,$3,$4) RETURNING id',[C,fecha,mega,noRealizada]);
const apply=async()=>db.exec('BEGIN;'+await readFile(new URL('../sql/04_control_semanal.propuesta.sql',import.meta.url),'utf8')+'COMMIT;');
beforeEach(async()=>{
 db=new PGlite();await db.exec(`CREATE SCHEMA private;CREATE ROLE anon;CREATE ROLE authenticated;
 CREATE TABLE casa_de_paz(id uuid PRIMARY KEY);
 INSERT INTO casa_de_paz VALUES('${C}'),('${D}');
 CREATE TABLE casa_de_paz_reporte(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),casa_de_paz_id uuid REFERENCES casa_de_paz,
 fecha_reunion date NOT NULL,fecha_creacion timestamptz DEFAULT now(),fecha_eliminacion timestamptz,
 evento_megafiesta_id uuid,reunion_no_realizada boolean DEFAULT false,comentarios text);
 CREATE UNIQUE INDEX uq_reporte_cdp_fecha ON casa_de_paz_reporte(casa_de_paz_id,fecha_reunion) WHERE fecha_eliminacion IS NULL;`);
});
afterEach(async()=>db.close());
test('instalar no altera colisiones históricas y bloquea una tercera carga',async()=>{
 await insert('2026-09-16');await insert('2026-09-17');
 const antes=(await db.query('SELECT * FROM casa_de_paz_reporte ORDER BY fecha_reunion')).rows;
 await apply();assert.deepEqual((await db.query('SELECT * FROM casa_de_paz_reporte ORDER BY fecha_reunion')).rows,antes);
 await assert.rejects(()=>insert('2026-09-18'),/REPORTE_SEMANA_OCUPADA/);
});
test('jueves y viernes de la misma semana no admiten reportes separados',async()=>{
 await apply();await insert('2026-11-05');await assert.rejects(()=>insert('2026-11-06'),/REPORTE_SEMANA_OCUPADA/);
});
test('domingo pertenece a la semana anterior y lunes inicia la siguiente',async()=>{
 await apply();await insert('2026-11-02');await assert.rejects(()=>insert('2026-11-08'),/REPORTE_SEMANA_OCUPADA/);await insert('2026-11-09');
});
test('puede cargar varias semanas el mismo día sin cambiar fecha_creacion',async()=>{
 await apply();await db.exec('BEGIN');await insert('2026-10-29');await insert('2026-11-05');await insert('2026-11-12');await db.exec('COMMIT');
 assert.equal(await scalar('SELECT count(DISTINCT fecha_creacion) FROM casa_de_paz_reporte'),1);
});
test('megafiesta sustituye la reunión ordinaria de cada casa',async()=>{
 await apply();await insert('2026-11-05',E);await assert.rejects(()=>insert('2026-11-06'),/REPORTE_SEMANA_OCUPADA/);
 await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,fecha_reunion,evento_megafiesta_id) VALUES($1,$2,$3)',[D,'2026-11-05',E]);
});
test('reunión normal impide megafiesta adicional en la misma semana',async()=>{
 await apply();await insert('2026-11-05');await assert.rejects(()=>insert('2026-11-06',E),/REPORTE_SEMANA_OCUPADA/);
});
test('no realizada ocupa la semana y no coexiste con otra celebración',async()=>{
 await apply();await insert('2026-11-05',null,true);await assert.rejects(()=>insert('2026-11-06'),/REPORTE_SEMANA_OCUPADA/);
});
test('editar el propio reporte en su semana no bloquea; moverse a otra ocupada sí',async()=>{
 await apply();const a=await insert('2026-11-05');await insert('2026-11-12');
 await db.query('UPDATE casa_de_paz_reporte SET fecha_reunion=$1 WHERE id=$2',['2026-11-06',a]);
 await assert.rejects(()=>db.query('UPDATE casa_de_paz_reporte SET fecha_reunion=$1 WHERE id=$2',['2026-11-13',a]),/REPORTE_SEMANA_OCUPADA/);
});
test('al mover a semana vacía se libera la anterior',async()=>{
 await apply();const a=await insert('2026-11-05');await db.query('UPDATE casa_de_paz_reporte SET fecha_reunion=$1 WHERE id=$2',['2026-11-12',a]);
 await insert('2026-11-06');assert.equal(await scalar('SELECT count(*) FROM private.reporte_cdp_semana_ocupada'),2);
});
test('anular el último reporte libera la semana; restaurarlo en una ocupada falla',async()=>{
 await apply();const a=await insert('2026-11-05');await db.query('UPDATE casa_de_paz_reporte SET fecha_eliminacion=now() WHERE id=$1',[a]);
 await insert('2026-11-06');await assert.rejects(()=>db.query('UPDATE casa_de_paz_reporte SET fecha_eliminacion=NULL WHERE id=$1',[a]),/REPORTE_SEMANA_OCUPADA/);
});
test('anular uno de dos antiguos no libera la ocupación del otro',async()=>{
 const a=await insert('2026-11-05');await insert('2026-11-06');await apply();
 await db.query('UPDATE casa_de_paz_reporte SET fecha_eliminacion=now() WHERE id=$1',[a]);await assert.rejects(()=>insert('2026-11-07'),/REPORTE_SEMANA_OCUPADA/);
});
test('semanas que cruzan mes o año se controlan como una sola',async()=>{
 await apply();await insert('2026-08-31');await assert.rejects(()=>insert('2026-09-06'),/REPORTE_SEMANA_OCUPADA/);
 await insert('2026-12-31');await assert.rejects(()=>insert('2027-01-03'),/REPORTE_SEMANA_OCUPADA/);
});
test('un fallo posterior del insert revierte también la reserva',async()=>{
 await apply();await db.exec("ALTER TABLE casa_de_paz_reporte ADD CONSTRAINT test_fallo CHECK(comentarios IS DISTINCT FROM 'fallar');");
 await assert.rejects(()=>db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,fecha_reunion,comentarios) VALUES($1,$2,$3)',[C,'2026-11-05','fallar']),/test_fallo/);
 await insert('2026-11-06');
});
test('revertir el control deja todos los reportes intactos',async()=>{
 await apply();await insert('2026-11-05');const antes=(await db.query('SELECT * FROM casa_de_paz_reporte')).rows;
 await db.exec('BEGIN;'+await readFile(new URL('../sql/rollback_control_semanal.propuesta.sql',import.meta.url),'utf8')+'COMMIT;');
 assert.deepEqual((await db.query('SELECT * FROM casa_de_paz_reporte')).rows,antes);
});
