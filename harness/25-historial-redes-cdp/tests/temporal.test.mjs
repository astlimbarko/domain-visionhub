import assert from 'node:assert/strict';
import { test, before, after, beforeEach } from 'node:test';
import { readFile } from 'node:fs/promises';
import { pathToFileURL, fileURLToPath } from 'node:url';
import path from 'node:path';

// Dependencia exclusiva de pruebas; no se instala en frontend ni se usa una URL de BD.
const runtime = process.env.PGLITE_RUNTIME ?? fileURLToPath(new URL('../node_modules/@electric-sql/pglite',import.meta.url));
const { PGlite } = await import(pathToFileURL(path.join(runtime,'dist/index.js')));
const { btree_gist } = await import(pathToFileURL(path.join(runtime,'dist/contrib/btree_gist.js')));
const db = new PGlite({ extensions: { btree_gist } });
const id = n => `00000000-0000-0000-0000-${String(n).padStart(12,'0')}`;
const I=id(1), J=id(2), K=id(10), A=id(11), O=id(12), C=id(20), U=id(90);
const sql = name => readFile(new URL(`../sql/${name}`,import.meta.url),'utf8');
const scalar = async (q,p=[]) => Object.values((await db.query(q,p)).rows[0])[0];
const actor = async (rol='admin',red=K) => {
 await db.query("SELECT set_config('test.actor',$1,false),set_config('test.rol',$2,false),set_config('test.red',$3,false)",[U,rol,red]);
};
const move = () => scalar('SELECT public.fn_trasladar_cdp_red($1,$2,$3,$4,$5)',[C,K,A,'2026-11-09','Prueba sintética']);
const summary = (red,desde='2026-11-01',hasta='2026-11-30',corte='2026-11-10') =>
 scalar('SELECT public.fn_resumen_red_historico($1,$2,$3,$4)',[red,desde,hasta,corte]);
const protectedState = () => scalar(`SELECT jsonb_build_object(
 'membresias',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_membresia t),
 'reportes',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_reporte t),
 'asistencias',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_asistencia t),
 'casa',(SELECT to_jsonb(t) FROM casa_de_paz t WHERE id='${C}'))`);

before(async()=>{
 await db.exec(await readFile(new URL('./fixture.sql',import.meta.url),'utf8'));
 // Copia exacta del helper OTP vigente, no un reemplazo que omita su control.
 const originals=await readFile(new URL('../sql/otp_actual.fixture.sql',import.meta.url),'utf8');
 await db.exec(originals);
 await db.exec(await sql('01_base_temporal.propuesta.sql'));
 await db.exec(await sql('02_reportes.propuesta.sql'));
 await db.exec(await sql('03_consumidores.propuesta.sql'));
 await db.exec(await sql('05_validacion_megafiesta.propuesta.sql'));
 await db.exec(await sql('08_consumidores_compat.propuesta.sql'));
 await db.exec(await sql('06_historial_semanal.propuesta.sql'));
 await db.exec(`ALTER TABLE casa_de_paz ADD COLUMN dia_reunion smallint;
 ALTER TABLE casa_de_paz_cargo ADD COLUMN fecha_inicio date;
 CREATE OR REPLACE VIEW v_reporte_totales AS
 SELECT r.id reporte_id,r.casa_de_paz_id,r.fecha_reunion,count(a.id) total_asistentes,'VERDE'::text estado_carga
 FROM casa_de_paz_reporte r LEFT JOIN casa_de_paz_asistencia a ON a.reporte_id=r.id AND a.fecha_eliminacion IS NULL
 WHERE r.fecha_eliminacion IS NULL AND NOT r.reunion_no_realizada GROUP BY r.id,r.casa_de_paz_id,r.fecha_reunion;
 ALTER FUNCTION fn_etiqueta_cdp(uuid) SET search_path=public;
 CREATE FUNCTION fn_puede_editar_reporte_cdp(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT public.fn_es_super_admin() $$;`);
 await db.exec(await sql('07_control_reportes_historico.propuesta.sql'));
 await db.exec(await sql('09_previsualizacion_traslado.propuesta.sql'));
 await db.exec(`INSERT INTO tipo_evento VALUES('58640324-aa09-4fb2-b581-ddf634c57c12','MEGA_FIESTA'),('${id(81)}','OTRO');
 CREATE TRIGGER test_validacion_megafiesta BEFORE INSERT OR UPDATE ON casa_de_paz_reporte
 FOR EACH ROW EXECUTE FUNCTION fn_validar_reporte_megafiesta();`);
 await db.exec(`INSERT INTO persona VALUES('${id(40)}','Persona sintética 1'),('${id(42)}','Persona sintética 3');
 INSERT INTO moneda VALUES('${id(70)}','BOB','Bs',1);
 INSERT INTO finanzas_tipo_ingreso VALUES('${id(71)}','OFRENDA',1);`);
});
after(()=>db.close());
beforeEach(async()=>{
 await db.exec(`RESET ROLE; TRUNCATE casa_de_paz_traslado,casa_de_paz_asistencia,casa_de_paz_reporte,
 casa_de_paz_membresia,casa_de_paz_red,casa_de_paz,red,iglesia,auth.users,estructura_organigrama CASCADE;
 INSERT INTO auth.users VALUES('${U}');
 INSERT INTO iglesia VALUES('${I}','Iglesia de prueba'),('${J}','Otra iglesia');
 INSERT INTO red(id,iglesia_id,nombre) VALUES('${K}','${I}','Origen'),('${A}','${I}','Destino'),('${O}','${J}','Otra');
 INSERT INTO casa_de_paz(id,iglesia_id,nombre) VALUES('${C}','${I}','Casa sintética');
 INSERT INTO casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio) VALUES('${I}','${C}','${K}','2026-08-21');
 INSERT INTO casa_de_paz_membresia(persona_id,casa_de_paz_id,iglesia_id,fecha_inicio,fecha_fin)
 VALUES('${id(40)}','${C}','${I}','2026-08-21',NULL),
 ('${id(41)}','${C}','${I}','2026-11-10',NULL),('${id(42)}','${C}','${I}','2026-08-21','2026-11-09');
 INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion,reunion_no_realizada)
 SELECT '${C}','${I}',d::date,n FROM (VALUES('2026-08-27',false),('2026-10-08',false),
 ('2026-10-29',true),('2026-11-05',false),('2026-11-06',false),('2026-11-12',false)) x(d,n);
 INSERT INTO casa_de_paz_asistencia(reporte_id,persona_id)
 SELECT id,'${id(40)}' FROM casa_de_paz_reporte WHERE NOT reunion_no_realizada;
 INSERT INTO casa_de_paz_asistencia(reporte_id,persona_id)
 SELECT id,'${id(42)}' FROM casa_de_paz_reporte WHERE fecha_reunion='2026-11-05';`);
 await actor();
});

test('traslado conserva identidad, integrantes, reportes y asistencias',async()=>{
 const before=await protectedState();await move();assert.deepEqual(await protectedState(),before);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_red'),2);
});
test('jueves 5 y viernes 6 siguen en origen; lunes 9 y jueves 12 son destino',async()=>{
 await move();for(const d of ['2026-11-05','2026-11-06','2026-11-08'])
 assert.equal(await scalar('SELECT private.fn_red_cdp_en_fecha($1,$2)',[C,d]),K);
 for(const d of ['2026-11-09','2026-11-12'])assert.equal(await scalar('SELECT private.fn_red_cdp_en_fecha($1,$2)',[C,d]),A);
});
test('sumatoria mensual reparte reuniones y conserva total individual',async()=>{
 await move();const old=await summary(K),next=await summary(A);
 assert.equal(old.asistencias_total,3);assert.equal(next.asistencias_total,1);
 assert.equal(old.asistencias_total+next.asistencias_total,Number(await scalar("SELECT sum(total_asistentes) FROM v_reporte_totales WHERE fecha_reunion BETWEEN '2026-11-01' AND '2026-11-30'")));
});
test('octubre permanece en origen y no realizada no reduce promedio como cero',async()=>{
 await move();const r=await summary(K,'2026-10-01','2026-10-31','2026-10-31');
 assert.equal(r.reportes_total,2);assert.equal(r.reuniones_no_realizadas,1);assert.equal(r.asistencia_promedio,1);
 assert.equal((await summary(A,'2026-10-01','2026-10-31','2026-10-31')).reportes_total,0);
});
test('población usa fechas de membresía y fecha de corte',async()=>{
 await move();assert.equal((await summary(K,undefined,undefined,'2026-11-08')).poblacion_corte,2);
 assert.equal((await summary(A,undefined,undefined,'2026-11-09')).poblacion_corte,1);
 assert.equal((await summary(A)).poblacion_corte,2);
});
test('personas únicas de redes no se suman para obtener únicas de iglesia',async()=>{
 await move();const k=await summary(K),a=await summary(A);
 assert.equal(k.poblacion_unica_periodo,2);assert.equal(a.poblacion_unica_periodo,2);
 assert.equal(await scalar('SELECT count(DISTINCT persona_id) FROM casa_de_paz_membresia'),3);
});
test('un reporte cargado después del traslado usa fecha de reunión anterior',async()=>{
 await move();await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES($1,$2,$3)',[C,I,'2026-11-07']);
 assert.equal((await summary(K)).reportes_total,3);assert.equal((await summary(A)).reportes_total,1);
});
test('repetición exacta es idempotente y registra una sola auditoría',async()=>{
 const x=await move(),y=await move();assert.equal(y.ya_aplicado,true);assert.equal(x.traslado_id,y.traslado_id);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_traslado'),1);
});
test('solicitud con red de origen equivocada no escribe',async()=>{
 await assert.rejects(()=>scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5)',[C,A,K,'2026-11-09','Prueba']),/ESTADO_CAMBIO/);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_red'),1);
});
test('rechaza traslado entre iglesias',async()=>{
 await assert.rejects(()=>scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5)',[C,K,O,'2026-11-09','Prueba']),/MISMA_IGLESIA/);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_red'),1);
});
test('rechaza fecha que no es lunes y motivo vacío',async()=>{
 await assert.rejects(()=>scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5)',[C,K,A,'2026-11-06','Prueba']),/LUNES/);
 await assert.rejects(()=>scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5)',[C,K,A,'2026-11-09',' ']),/DATOS_INVALIDOS/);
});
test('control de autenticación y de autorización',async()=>{
 await db.query("SELECT set_config('test.actor','',false)");await assert.rejects(move,/NO_AUTENTICADO/);
 await actor('lider',K);await assert.rejects(move,/TRASLADO_SIN_PERMISO/);
});
test('reporte histórico del líder de origen conserva su período, sin administrar la casa',async()=>{
 await move();await actor('lider',K);assert.equal((await summary(K)).asistencias_total,3);
 await assert.rejects(()=>summary(A),/HISTORIAL_SIN_PERMISO/);await assert.rejects(move,/TRASLADO_SIN_PERMISO/);
});
test('respeta OTP cuando la iglesia lo exige',async()=>{
 await db.query('INSERT INTO estructura_organigrama VALUES($1,true)',[I]);await assert.rejects(move,/OTP_ESTRUCTURA_INVALIDO/);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_red'),1);
 await scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5,$6)',[C,K,A,'2026-11-09','Prueba','otp-ficticio-valido']);
});
test('exclusión impide períodos históricos superpuestos por cualquier escritor',async()=>{
 await move();await assert.rejects(()=>db.query('INSERT INTO casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio,fecha_fin) VALUES($1,$2,$3,$4,$5)',[I,C,A,'2026-09-01','2026-10-01']),/ex_cdp_red_periodos_no_superpuestos/);
});
test('antecedente anterior al primer período sale en auditoría, no se inventa red',async()=>{
 await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES($1,$2,$3)',[C,I,'2026-08-20']);
 assert.equal(await scalar('SELECT private.fn_red_cdp_en_fecha($1,$2)',[C,'2026-08-20']),null);
 const rows=(await db.query('SELECT * FROM fn_auditar_redes_historicas($1,$2,$3)',[I,'2026-08-01','2026-12-31'])).rows;
 assert.equal(rows.length,1);assert.equal(rows[0].asignaciones,0);
});
test('fallo de auditoría revierte también cierre e inserción de períodos',async()=>{
 await db.exec("CREATE FUNCTION test_falla_auditoria() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'fallo_sintetico'; END $$; CREATE TRIGGER test_falla BEFORE INSERT ON casa_de_paz_traslado FOR EACH ROW EXECUTE FUNCTION test_falla_auditoria();");
 try {await assert.rejects(move,/fallo_sintetico/);assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_red'),1);
 assert.equal(await scalar('SELECT fecha_fin FROM casa_de_paz_red'),null);} finally {
 await db.exec('DROP TRIGGER test_falla ON casa_de_paz_traslado; DROP FUNCTION test_falla_auditoria();');}
});
test('el actor queda registrado y la auditoría no admite escrituras del cliente',async()=>{
 await move();assert.equal(await scalar('SELECT solicitado_por FROM casa_de_paz_traslado'),U);
 await db.exec('SET ROLE authenticated');
 try {await assert.rejects(()=>db.exec('DELETE FROM casa_de_paz_traslado'),/permission denied/);}finally{await db.exec('RESET ROLE');}
});

test('dashboard de líder reparte noviembre por fecha sin perder población al corte',async()=>{
 await move();await actor('lider',K);
 const old=await scalar('SELECT fn_dashboard_lider_red($1,$2)',[K,'2026-11-10']);
 assert.equal(old.kpi.asistencia_promedio,1.5);assert.equal(old.kpi.miembros_totales,0);
 await actor('lider',A);const next=await scalar('SELECT fn_dashboard_lider_red($1,$2)',[A,'2026-11-10']);
 assert.equal(next.kpi.asistencia_promedio,1);assert.equal(next.kpi.miembros_totales,2);
});
test('dashboard del supervisor distribuye asistencias y población por red',async()=>{
 await move();await actor('operativo');
 const d=await scalar('SELECT fn_dashboard_supervisor($1,$2)',[I,'2026-11-10']);
 const k=d.redes_detalle.find(x=>x.id===K),a=d.redes_detalle.find(x=>x.id===A);
 assert.equal(k.asistencia_promedio,1.5);assert.equal(a.asistencia_promedio,1);
 assert.equal(k.miembros,0);assert.equal(a.miembros,2);assert.equal(d.kpi.miembros_totales,2);
});
test('ingresos de una fecha anterior permanecen en origen tras el traslado',async()=>{
 await move();await db.query('INSERT INTO finanzas_ingreso(casa_de_paz_id,iglesia_id,tipo_ingreso_id,moneda_id,monto,fecha) VALUES($1,$2,$3,$4,100,$5),($1,$2,$3,$4,200,$6)',[C,I,id(71),id(70),'2026-11-06','2026-11-12']);
 const k=(await db.query('SELECT * FROM fn_ingresos_red($1,$2,$3)',[K,'2026-11-01','2026-11-30'])).rows;
 const a=(await db.query('SELECT * FROM fn_ingresos_red($1,$2,$3)',[A,'2026-11-01','2026-11-30'])).rows;
 assert.equal(Number(k[0].total),100);assert.equal(Number(a[0].total),200);
});
test('evangelismo se agrupa por la red en la fecha de la actividad',async()=>{
 await move();await db.query('INSERT INTO evangelismo(casa_de_paz_id,persona_id,fecha) VALUES($1,$2,$3),($1,$2,$4)',[C,id(40),'2026-11-06','2026-11-12']);
 const k=(await db.query('SELECT * FROM fn_evangelismo_red($1,$2,$3)',[K,'2026-11-01','2026-11-30'])).rows;
 assert.equal(k.length,1);assert.equal(k[0].fecha.toISOString().slice(0,10),'2026-11-06');
});
test('megafiesta cargada tarde conserva la red de su fecha',async()=>{
 await move();await scalar('SELECT fn_megafiesta_obtener_o_crear($1,$2)',[C,'2026-11-06']);
 await scalar('SELECT fn_megafiesta_obtener_o_crear($1,$2)',[C,'2026-11-12']);
 const e=(await db.query('SELECT red_id FROM evento ORDER BY fecha_inicio')).rows;
 assert.deepEqual(e.map(x=>x.red_id),[K,A]);
});
test('sin reporte semanal conserva la red de esa semana',async()=>{
 await move();await db.query("DELETE FROM casa_de_paz_asistencia WHERE reporte_id IN (SELECT id FROM casa_de_paz_reporte WHERE fecha_reunion IN ('2026-11-05','2026-11-06'))");
 await db.exec("DELETE FROM casa_de_paz_reporte WHERE fecha_reunion IN ('2026-11-05','2026-11-06');");
 const e=(await db.query('SELECT * FROM fn_cdp_sin_reporte($1,$2)',[I,'2026-11-06'])).rows;
 assert.equal(e.length,1);assert.equal(e[0].red_nombre,'Origen');
});
test('protección de lectura: rol sin cargo no consulta resúmenes ni auditorías',async()=>{
 await actor('miembro');await assert.rejects(()=>summary(K),/HISTORIAL_SIN_PERMISO/);
 await assert.rejects(()=>db.query('SELECT * FROM fn_auditar_redes_historicas($1,$2,$3)',[I,'2026-08-01','2026-12-31']),/AUDITORIA_SIN_PERMISO/);
});
test('se rechaza población futura, rangos invertidos y corte fuera del rango',async()=>{
 await assert.rejects(()=>summary(K,'2026-11-30','2026-11-01'),/RANGO_INVALIDO/);
 await assert.rejects(()=>summary(K,'2026-11-01','2026-11-30','2026-10-31'),/CORTE_INVALIDO/);
 const futuro=new Date();futuro.setUTCFullYear(futuro.getUTCFullYear()+2);
 await assert.rejects(()=>summary(K,'2026-11-01',futuro.toISOString().slice(0,10),futuro.toISOString().slice(0,10)),/CORTE_INVALIDO/);
});

const weekly=async(red,desde='2026-11-02',hasta='2026-11-15')=>
 (await db.query('SELECT *,semana_inicio::text lunes_texto FROM fn_historial_semanal_red($1,$2,$3)',[red,desde,hasta])).rows;
test('historial semanal mantiene semana del 2 en origen y la del 9 en destino',async()=>{
 await move();const k=await weekly(K),a=await weekly(A);
 assert.deepEqual(k.map(x=>x.lunes_texto),['2026-11-02']);
 assert.equal(a[0].lunes_texto,'2026-11-09');assert.equal(a[0].asistencias,1);
});
test('dos registros antiguos en una semana se señalan y no se suman como asistencia certificada',async()=>{
 await move();const k=await weekly(K);assert.equal(k[0].estado,'CONFLICTO_REPORTES');
 assert.equal(k[0].cantidad_reportes,2);assert.equal(k[0].asistencias,null);assert.equal(k[0].reportes.length,2);
});
test('la primera adscripción dentro de una semana permite ver el reporte de esa misma semana',async()=>{
 await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES($1,$2,$3)',[C,I,'2026-08-20']);
 const r=await weekly(K,'2026-08-17','2026-08-23');assert.equal(r[0].estado,'REALIZADA');
 assert.equal(r[0].reportes[0].fecha_reunion,'2026-08-20');
 assert.equal(await scalar('SELECT fecha_inicio::text FROM casa_de_paz_red'),'2026-08-21');
});
test('semanas vacías pasadas y no realizada se distinguen',async()=>{
 const vacia=await weekly(K,'2026-09-28','2026-10-04');assert.equal(vacia[0].estado,'SIN_REPORTE');assert.equal(vacia[0].asistencias,null);
 const no=await weekly(K,'2026-10-26','2026-11-01');assert.equal(no[0].estado,'NO_REALIZADA');assert.equal(no[0].asistencias,0);
});
test('semana actual vacía queda pendiente y nunca se generan semanas futuras',async()=>{
 const actual=await scalar("SELECT date_trunc('week',now() AT TIME ZONE 'America/La_Paz')::date::text");
 const casa=id(202);await db.query('INSERT INTO casa_de_paz(id,iglesia_id,nombre) VALUES($1,$2,$3)',[casa,I,'Casa actual sintética']);
 await db.query('INSERT INTO casa_de_paz_red(casa_de_paz_id,iglesia_id,red_id,fecha_inicio) VALUES($1,$2,$3,$4)',[casa,I,A,actual]);
 const fin=await scalar("SELECT ((now() AT TIME ZONE 'America/La_Paz')+interval '40 days')::date::text");
 const r=await weekly(A,actual,fin);assert.equal(r.find(x=>x.casa_de_paz_id===casa).estado,'PENDIENTE');
 assert.ok(r.every(x=>x.lunes_texto<=actual));
});
test('adscripciones distintas dentro de una misma semana se exponen como conflicto sin revelar reportes',async()=>{
 await db.query("UPDATE casa_de_paz_red SET fecha_fin='2026-10-08' WHERE casa_de_paz_id=$1",[C]);
 await db.query('INSERT INTO casa_de_paz_red(casa_de_paz_id,iglesia_id,red_id,fecha_inicio) VALUES($1,$2,$3,$4)',[C,I,A,'2026-10-08']);
 for(const red of [K,A]){const r=await weekly(red,'2026-10-05','2026-10-11');assert.equal(r[0].estado,'CONFLICTO_RED');
 assert.equal(r[0].asistencias,null);assert.equal(r[0].cantidad_reportes,null);assert.deepEqual(r[0].reportes,[]);}
});
test('líder de origen puede ver agregados anteriores, sin consultar destino',async()=>{
 await move();await actor('lider',K);assert.equal((await weekly(K)).length,1);
 await assert.rejects(()=>weekly(A),/HISTORIAL_SIN_PERMISO/);
 await actor('miembro');await assert.rejects(()=>weekly(K),/HISTORIAL_SIN_PERMISO/);
 await db.query("SELECT set_config('test.actor','',false)");await assert.rejects(()=>weekly(K),/NO_AUTENTICADO/);
});
test('consulta semanal no modifica casa ni personas, reportes o asistencias',async()=>{
 const before=await protectedState();await weekly(K,'2026-08-01','2026-11-30');assert.deepEqual(await protectedState(),before);
});
test('trigger real adaptado acepta Megafiesta atrasada de la red anterior',async()=>{
 await move();const evento=await scalar('SELECT fn_megafiesta_obtener_o_crear($1,$2)',[C,'2026-11-06']);
 await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion,evento_megafiesta_id) VALUES($1,$2,$3,$4)',[C,I,'2026-11-06',evento]);
 assert.equal(await scalar('SELECT red_id FROM evento WHERE id=$1',[evento]),K);
});
test('trigger temporal sigue rechazando Megafiesta con fecha o red equivocadas',async()=>{
 await move();const evento=await scalar('SELECT fn_megafiesta_obtener_o_crear($1,$2)',[C,'2026-11-06']);
 await assert.rejects(()=>db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion,evento_megafiesta_id) VALUES($1,$2,$3,$4)',[C,I,'2026-11-05',evento]),/MEGAFIESTA_FECHA_DISTINTA/);
 const wrong=await scalar('INSERT INTO evento(iglesia_id,red_id,tipo_evento_id,fecha_inicio) VALUES($1,$2,$3,$4) RETURNING id',[I,A,'58640324-aa09-4fb2-b581-ddf634c57c12','2026-11-06']);
 await assert.rejects(()=>db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion,evento_megafiesta_id) VALUES($1,$2,$3,$4)',[C,I,'2026-11-06',wrong]),/MEGAFIESTA_RED_DISTINTA/);
});
test('trigger conserva la validación del tipo de evento',async()=>{
 const e=await scalar('INSERT INTO evento(iglesia_id,red_id,tipo_evento_id,fecha_inicio) VALUES($1,$2,$3,$4) RETURNING id',[I,K,id(81),'2026-11-06']);
 await assert.rejects(()=>db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion,evento_megafiesta_id) VALUES($1,$2,$3,$4)',[C,I,'2026-11-06',e]),/EVENTO_NO_ES_MEGAFIESTA/);
});

test('control histórico conserva la casa en origen y excluye sus semanas posteriores',async()=>{
 await move();await actor('lider',K);
 const r=await scalar('SELECT fn_control_reportes_red_historico($1,$2,$3)',[K,'2026-11-01','2026-11-30']);
 assert.equal(r.casas.length,1);
 assert.ok(r.semanas.every(s=>s.semana_inicio<'2026-11-09'));
 assert.ok(r.reportes.every(p=>p.fecha_reunion<'2026-11-09' && p.puede_editar===false));
});

test('control histórico destino no atribuye reportes previos ni borra datos individuales',async()=>{
 await move();const before=await protectedState();await actor('lider',A);
 const r=await scalar('SELECT fn_control_reportes_red_historico($1,$2,$3)',[A,'2026-11-01','2026-11-30']);
 assert.equal(r.casas.length,1);assert.equal(r.reportes.length,1);
 assert.equal(r.reportes[0].fecha_reunion,'2026-11-12');
 assert.ok(r.semanas.every(s=>s.semana_inicio>='2026-11-09'));
 assert.deepEqual(await protectedState(),before);
});

test('control histórico no concede acceso a otra red, usuario ajeno o anónimo',async()=>{
 await actor('lider',K);
 await assert.rejects(()=>scalar('SELECT fn_control_reportes_red_historico($1,$2,$3)',[A,'2026-11-01','2026-11-30']),/HISTORIAL_SIN_PERMISO/);
 await actor('miembro');
 await assert.rejects(()=>scalar('SELECT fn_control_reportes_red_historico($1,$2,$3)',[K,'2026-11-01','2026-11-30']),/HISTORIAL_SIN_PERMISO/);
 await db.query("SELECT set_config('test.actor','',false)");
 await assert.rejects(()=>scalar('SELECT fn_control_reportes_red_historico($1,$2,$3)',[K,'2026-11-01','2026-11-30']),/NO_AUTENTICADO/);
});

test('compatibilidad mantiene reportes anteriores a la primera asignación de casas sin traslado',async()=>{
 await actor('lider',K);
 await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES($1,$2,$3)',[C,I,'2026-02-05']);
 const dashboard=await scalar('SELECT fn_dashboard_lider_red($1,$2)',[K,'2026-02-10']);
 assert.equal(dashboard.kpi.cdp_activas,1);
 assert.equal(dashboard.kpi.miembros_totales,2);
 assert.equal(dashboard.kpi.asistencia_promedio,0);
 assert.equal(await scalar('SELECT private.fn_red_cdp_para_lectura($1,$2)',[C,'2026-02-05']),K);
});

test('compatibilidad no modifica otras casas al trasladar una casa de la misma red',async()=>{
 const other=id(200);
 await db.query('INSERT INTO casa_de_paz(id,iglesia_id,nombre) VALUES($1,$2,$3)',[other,I,'Casa sin traslado']);
 await db.query('INSERT INTO casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio) VALUES($1,$2,$3,$4)',[I,other,K,'2026-08-21']);
 await move();
 assert.equal(await scalar('SELECT private.fn_red_cdp_para_lectura($1,$2)',[other,'2026-02-05']),K);
 assert.equal(await scalar('SELECT private.fn_red_cdp_para_lectura($1,$2)',[C,'2026-11-12']),A);
 assert.equal(await scalar('SELECT private.fn_red_cdp_para_lectura($1,$2)',[C,'2026-11-05']),K);
});

test('vista previa es solo lectura y devuelve origen, destino y conteos del corte',async()=>{
 const before=await protectedState();
 const r=await scalar('SELECT fn_previsualizar_traslado_cdp($1,$2,$3)',[C,A,'2026-11-09']);
 assert.equal(r.red_origen_id,K);assert.equal(r.red_destino_id,A);
 assert.equal(r.integrantes,2);assert.equal(r.reportes_origen,5);assert.equal(r.reportes_destino,1);
 assert.deepEqual(await protectedState(),before);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_traslado'),0);
});

test('vista previa rechaza actores ajenos, otra iglesia, mismo destino y fecha no lunes',async()=>{
 await actor('lider',K);
 await assert.rejects(()=>scalar('SELECT fn_previsualizar_traslado_cdp($1,$2,$3)',[C,A,'2026-11-09']),/SIN_PERMISO/);
 await actor();
 await assert.rejects(()=>scalar('SELECT fn_previsualizar_traslado_cdp($1,$2,$3)',[C,O,'2026-11-09']),/MISMA_IGLESIA/);
 await assert.rejects(()=>scalar('SELECT fn_previsualizar_traslado_cdp($1,$2,$3)',[C,K,'2026-11-09']),/ESTADO_O_FECHA/);
 await assert.rejects(()=>scalar('SELECT fn_previsualizar_traslado_cdp($1,$2,$3)',[C,A,'2026-11-10']),/LUNES/);
});

test('reintento ya aplicado no exige consumir otro OTP',async()=>{
 await db.query('INSERT INTO estructura_organigrama VALUES($1,true)',[I]);
 await scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5,$6)',[C,K,A,'2026-11-09','Prueba OTP','otp-ficticio-valido']);
 const r=await move();assert.equal(r.ya_aplicado,true);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_traslado'),1);
});

test('traslado y vista previa bloquean historia incompleta sin cambiar registros',async()=>{
 await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES($1,$2,$3)',[C,I,'2026-02-05']);
 const before=await protectedState();
 await assert.rejects(()=>scalar('SELECT fn_previsualizar_traslado_cdp($1,$2,$3)',[C,A,'2026-11-09']),/HISTORIA_REQUIERE_REVISION/);
 await assert.rejects(()=>move(),/HISTORIA_REQUIERE_REVISION/);
 assert.deepEqual(await protectedState(),before);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_traslado'),0);
});
