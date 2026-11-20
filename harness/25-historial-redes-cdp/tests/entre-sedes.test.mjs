import assert from 'node:assert/strict';
import { test,before,beforeEach,after } from 'node:test';
import {readFile} from 'node:fs/promises';
import {pathToFileURL,fileURLToPath} from 'node:url';
import path from 'node:path';
const runtime=process.env.PGLITE_RUNTIME??fileURLToPath(new URL('../node_modules/@electric-sql/pglite',import.meta.url));
const {PGlite}=await import(pathToFileURL(path.join(runtime,'dist/index.js')));
const {btree_gist}=await import(pathToFileURL(path.join(runtime,'dist/contrib/btree_gist.js')));
const db=new PGlite({extensions:{btree_gist}});
const id=n=>`00000000-0000-0000-0000-${String(n).padStart(12,'0')}`;
const M=id(1),A=id(2),B=id(3),H=id(4),R=id(10),RA=id(11),RB=id(12),RH=id(13),RM=id(14),C=id(20),P=id(40),S=id(41),U=id(90);
const scalar=async(q,p=[])=>Object.values((await db.query(q,p)).rows[0])[0];
const sql=name=>readFile(new URL('../sql/'+name,import.meta.url),'utf8');
const move=(dest=RA,origen=R,otp=null)=>scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5,$6)',[C,origen,dest,'2026-11-09','Traslado sintético',otp]);
const state=()=>scalar(`SELECT jsonb_build_object(
 'personas',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM persona t),
 'miembros',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_membresia t),
 'cargos',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_cargo t),
 'reportes',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_reporte t),
 'asistencias',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_asistencia t))`);
before(async()=>{
 await db.exec(await readFile(new URL('./fixture.sql',import.meta.url),'utf8'));
 await db.exec(`ALTER TABLE iglesia ADD tipo text DEFAULT 'HIJA',ADD iglesia_padre_id uuid REFERENCES iglesia,
 ADD activo boolean DEFAULT true,ADD fecha_eliminacion timestamptz;
 ALTER TABLE iglesia ALTER nombre TYPE varchar;ALTER TABLE red ALTER nombre TYPE varchar;
 ALTER TABLE casa_de_paz ADD iglesia_membresia_id uuid;
 ALTER TABLE persona ADD iglesia_id uuid,ADD usuario_id uuid,ADD fecha_eliminacion timestamptz,
 ADD primer_nombre text,ADD segundo_nombre text,ADD primer_apellido text,ADD segundo_apellido text,
 ADD correo text,ADD membresia_completada boolean DEFAULT false;
 ALTER TABLE persona ADD fecha_nacimiento date,ADD edad_aproximada integer;
 ALTER TABLE casa_de_paz_cargo ADD iglesia_id uuid;
 ALTER TABLE casa_de_paz_asistencia ADD iglesia_id uuid,ADD es_menor boolean DEFAULT false,
 ADD confirmado_manualmente boolean DEFAULT false,ADD es_visita boolean;
 CREATE TABLE estado(id uuid,sigla text);
 CREATE TABLE persona_estado(persona_id uuid,estado_id uuid,fecha_fin date,fecha_eliminacion timestamptz);
 CREATE TABLE telefono(id uuid,numero text);
 CREATE TABLE telefono_asignacion(persona_id uuid,telefono_id uuid,es_principal boolean,fecha_eliminacion timestamptz);
 ALTER FUNCTION fn_etiqueta_cdp(uuid) SET search_path=public;
 ALTER FUNCTION fn_mis_iglesias() SET search_path=public;
 CREATE TYPE rol_sistema_enum AS ENUM('SUPER_ADMIN','PASTOR','SUPERVISOR_VISION_ACCION','LIDER_RED','LIDER_CDP','SUBLIDER_CDP');
 CREATE TABLE usuario_rol(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),usuario_id uuid,iglesia_id uuid,
 rol rol_sistema_enum,fecha_eliminacion timestamptz,creado_por uuid);
 CREATE FUNCTION private.fn_asegurar_usuario_rol_por_cargo(p_persona_id uuid,p_iglesia_id uuid,p_rol rol_sistema_enum)
 RETURNS void LANGUAGE plpgsql SET search_path='' AS $$
 DECLARE u uuid; BEGIN SELECT usuario_id INTO u FROM public.persona WHERE id=p_persona_id;
 IF u IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.usuario_rol WHERE usuario_id=u AND iglesia_id=p_iglesia_id AND rol=p_rol AND fecha_eliminacion IS NULL) THEN
 INSERT INTO public.usuario_rol(usuario_id,iglesia_id,rol) VALUES(u,p_iglesia_id,p_rol); END IF;END $$;
 CREATE OR REPLACE FUNCTION fn_es_pastor_en(p uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT p=nullif(current_setting('test.pastor',true),'')::uuid $$;
 CREATE OR REPLACE FUNCTION fn_es_operativo_en(p uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT p=nullif(current_setting('test.operativo',true),'')::uuid $$;`);
 await db.exec(await sql('01_base_temporal.propuesta.sql'));
 await db.exec(await readFile(new URL('../sql/otp_actual.fixture.sql',import.meta.url),'utf8'));
 await db.exec(await sql('09_previsualizacion_traslado.propuesta.sql'));
 await db.exec(await sql('10_grupo_administrativo.propuesta.sql'));
 await db.exec(await sql('11_traslado_entre_sedes.propuesta.sql'));
 await db.exec(await sql('08_consumidores_compat.propuesta.sql'));
 await db.exec(`CREATE FUNCTION fn_puede_ver_cdp(p uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce(current_setting('test.ver_casa',true)=p::text,false) $$;`);
 await db.exec(await sql('12_constructor_cargos_sede.propuesta.sql'));
 await db.exec(await sql('13_lecturas_sede_historica.propuesta.sql'));
 await db.exec(await sql('14_roles_derivados_cdp.propuesta.sql'));
 await db.exec(await sql('15_personas_grupo.propuesta.sql'));
 await db.exec(await sql('16_contexto_reporte.propuesta.sql'));
 await db.exec(`CREATE FUNCTION fn_criterio(uuid,varchar) RETURNS text LANGUAGE sql STABLE AS $$SELECT '30'::text$$;`);
 await db.exec(await sql('17_constructor_retencion.propuesta.sql'));
 await db.exec(`CREATE TRIGGER validar_rol BEFORE INSERT OR UPDATE ON usuario_rol
 FOR EACH ROW EXECUTE FUNCTION fn_validar_asignacion_rol();`);
});
after(()=>db.close());
beforeEach(async()=>{
 await db.exec(`TRUNCATE estructura_organigrama,usuario_rol,casa_de_paz_traslado,iglesia,auth.users,persona,cargo CASCADE;
 INSERT INTO auth.users VALUES('${U}');
 INSERT INTO iglesia(id,nombre,tipo,iglesia_padre_id) VALUES('${M}','Madre','HIJA',NULL),
 ('${A}','Satélite A','SATELITE','${M}'),('${B}','Satélite B','SATELITE','${M}'),('${H}','Hija autónoma','HIJA','${M}');
 INSERT INTO red(id,iglesia_id,nombre) VALUES('${R}','${M}','Origen'),('${RA}','${A}','Destino A'),
 ('${RB}','${B}','Destino B'),('${RH}','${H}','Autónoma'),('${RM}','${M}','Otra red misma sede');
 INSERT INTO casa_de_paz(id,iglesia_id,nombre) VALUES('${C}','${M}','Casa de prueba');
 INSERT INTO casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio) VALUES('${M}','${C}','${R}','2026-08-21');
 INSERT INTO persona(id,nombre,iglesia_id,usuario_id) VALUES('${P}','Líder','${M}','${id(91)}'),('${S}','Sublíder','${M}','${id(92)}');
 INSERT INTO cargo VALUES('${id(60)}','LIDER_CDP'),('${id(61)}','SUBLIDER_CDP');
 INSERT INTO casa_de_paz_cargo(persona_id,casa_de_paz_id,cargo_id,iglesia_id) VALUES('${P}','${C}','${id(60)}','${M}'),('${S}','${C}','${id(61)}','${M}');
 INSERT INTO casa_de_paz_membresia(persona_id,casa_de_paz_id,iglesia_id,fecha_inicio) VALUES('${P}','${C}','${M}','2026-08-21'),('${S}','${C}','${M}','2026-08-21');
 INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES('${C}','${M}','2026-11-05'),('${C}','${M}','2026-11-13');
 INSERT INTO casa_de_paz_asistencia(reporte_id,persona_id) SELECT id,'${P}' FROM casa_de_paz_reporte;
 SELECT set_config('test.actor','${U}',false),set_config('test.rol','admin',false),
 set_config('test.pastor','',false),set_config('test.operativo','',false),set_config('test.ver_casa','',false);`);
});
test('vista previa incluye redes de la madre y todos sus satélites autorizados',async()=>{
 const rows=(await db.query('SELECT * FROM fn_destinos_traslado_cdp($1)',[C])).rows;
 assert.deepEqual(new Set(rows.map(r=>r.id)),new Set([RA,RB,RM]));
 const prev=await scalar('SELECT fn_previsualizar_traslado_cdp($1,$2,$3)',[C,RA,'2026-11-09']);
 assert.equal(prev.iglesia_origen_id,M);assert.equal(prev.iglesia_destino_id,A);
 assert.equal(prev.integrantes,2);assert.equal(prev.reportes_origen,1);assert.equal(prev.reportes_destino,1);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_traslado'),0);
});
test('madre a satélite conserva datos y fecha historia, cambia solo sede actual y adscripción',async()=>{
 const before=await state();await move();assert.deepEqual(await state(),before);
 assert.equal(await scalar('SELECT iglesia_id FROM casa_de_paz WHERE id=$1',[C]),A);
 assert.equal(await scalar('SELECT private.fn_red_cdp_en_fecha($1,$2)',[C,'2026-11-05']),R);
 assert.equal(await scalar('SELECT private.fn_red_cdp_en_fecha($1,$2)',[C,'2026-11-13']),RA);
 const audit=(await db.query('SELECT * FROM casa_de_paz_traslado')).rows[0];
 assert.equal(audit.iglesia_origen_id,M);assert.equal(audit.iglesia_destino_id,A);assert.equal(audit.grupo_administrativo_id,M);
 assert.equal(await scalar('SELECT count(*) FROM usuario_rol WHERE iglesia_id=$1',[A]),2);
});
test('reintento conserva misma auditoría y no duplica roles ni períodos',async()=>{
 const one=await move(),two=await move();assert.equal(one.traslado_id,two.traslado_id);assert.equal(two.ya_aplicado,true);
 assert.equal(await scalar('SELECT count(*) FROM usuario_rol'),2);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_red'),2);
});
test('satélites hermanos están permitidos con autoridad central',async()=>{
 await move();await scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5)',[C,RA,RB,'2026-11-16','Segundo traslado']);
 assert.equal(await scalar('SELECT iglesia_id FROM casa_de_paz WHERE id=$1',[C]),B);
 assert.equal(await scalar('SELECT private.fn_red_cdp_en_fecha($1,$2)',[C,'2026-11-13']),RA);
});
test('hija autónoma queda bloqueada aunque sea descendiente de la madre',async()=>{
 const before=await state();await assert.rejects(()=>move(RH),/GRUPO_DISTINTO/);
 assert.deepEqual(await state(),before);assert.equal(await scalar('SELECT iglesia_id FROM casa_de_paz WHERE id=$1',[C]),M);
});
test('misma sede mantiene compatibilidad sin tocar la fila de casa',async()=>{
 const before=await scalar('SELECT to_jsonb(c) FROM casa_de_paz c WHERE id=$1',[C]);await move(RM);
 assert.deepEqual(await scalar('SELECT to_jsonb(c) FROM casa_de_paz c WHERE id=$1',[C]),before);
});
test('pastor de la madre puede trasladar, pastor local no administra sedes hermanas',async()=>{
 await db.query("SELECT set_config('test.rol','miembro',false),set_config('test.pastor',$1,false)",[M]);await move();
 await db.query("SELECT set_config('test.pastor',$1,false)",[A]);
 await assert.rejects(()=>scalar('SELECT fn_trasladar_cdp_red($1,$2,$3,$4,$5)',[C,RA,RB,'2026-11-16','Sin autoridad destino']),/SIN_PERMISO_DESTINO/);
});
test('fallo sincronizando acceso revierte sede, períodos y auditoría',async()=>{
 await db.exec(`CREATE FUNCTION fallo_rol() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN RAISE EXCEPTION 'FALLO_ROL';END $$;
 CREATE TRIGGER fallo_rol BEFORE INSERT ON usuario_rol FOR EACH ROW EXECUTE FUNCTION fallo_rol();`);
 try { await assert.rejects(()=>move(),/FALLO_ROL/);assert.equal(await scalar('SELECT iglesia_id FROM casa_de_paz WHERE id=$1',[C]),M);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_red'),1);assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_traslado'),0);
 } finally {await db.exec('DROP TRIGGER fallo_rol ON usuario_rol;DROP FUNCTION fallo_rol();');}
});
test('OTP de destino requerido se valida antes de escribir',async()=>{
 await db.query('INSERT INTO estructura_organigrama VALUES($1,true)',[A]);
 await assert.rejects(()=>move(),/OTP_ESTRUCTURA_INVALIDO/);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_traslado'),0);
 await move(RA,R,'otp-ficticio-valido');assert.equal((await move()).ya_aplicado,true);
});

test('constructor conserva cargos por ID de casa en destino y limita perfiles a quien tiene permiso',async()=>{
 await move();
 const rows=(await db.query('SELECT * FROM fn_cargos_cdp_sede_grupo($1)',[A])).rows;
 assert.equal(rows.length,2);assert.equal(rows[0].persona.usuario_id!==undefined,true);
 assert.equal(await scalar('SELECT count(*) FROM fn_cargos_cdp_sede_grupo($1)',[M]),0);
 await db.exec("SELECT set_config('test.rol','miembro',false)");
 assert.equal(await scalar('SELECT count(*) FROM fn_cargos_cdp_sede_grupo($1)',[A]),0);
 await db.query("SELECT set_config('test.ver_casa',$1,false)",[C]);
 assert.equal(await scalar('SELECT count(*) FROM fn_cargos_cdp_sede_grupo($1)',[A]),2);
 await db.exec("SELECT set_config('test.actor','',false)");
 await assert.rejects(()=>scalar('SELECT count(*) FROM fn_cargos_cdp_sede_grupo($1)',[A]),/NO_AUTENTICADO/);
});

test('misma casa resuelve sede por fecha y mantiene sellos antiguos sin reescribir registros',async()=>{
 const before=await state();await move();
 assert.equal(await scalar('SELECT private.fn_iglesia_cdp_para_lectura($1,$2,$3)',[C,'2026-11-05',M]),M);
 assert.equal(await scalar('SELECT private.fn_iglesia_cdp_para_lectura($1,$2,$3)',[C,'2026-11-13',M]),A);
 assert.deepEqual(await state(),before);
});

test('indicadores existentes distribuyen población al corte y asistencia e ingresos por celebración',async()=>{
 await db.query('INSERT INTO moneda VALUES($1,$2,$3,1)',[id(70),'BOB','Bs']);
 await db.query('INSERT INTO finanzas_ingreso(casa_de_paz_id,iglesia_id,moneda_id,monto,fecha) VALUES($1,$2,$3,10,$4),($1,$2,$3,20,$5)',[C,M,id(70),'2026-11-05','2026-11-13']);
 await move();
 await db.query("SELECT set_config('test.pastor',$1,false)",[M]);
 const madre=await scalar('SELECT fn_dashboard_supervisor($1,$2)',[M,'2026-11-19']);
 assert.equal(madre.kpi.cdp,0);assert.equal(madre.kpi.miembros_totales,0);
 assert.equal(Number(madre.kpi.ingresos_mes[0].total),10);assert.equal(Number(madre.kpi.asistencia_promedio),1);
 const anterior=await scalar('SELECT fn_dashboard_supervisor($1,$2)',[M,'2026-11-08']);
 assert.equal(anterior.kpi.cdp,1);assert.equal(anterior.kpi.miembros_totales,2);
 await db.query("SELECT set_config('test.pastor',$1,false)",[A]);
 const sat=await scalar('SELECT fn_dashboard_supervisor($1,$2)',[A,'2026-11-19']);
 assert.equal(sat.kpi.cdp,1);assert.equal(sat.kpi.miembros_totales,2);
 assert.equal(Number(sat.kpi.ingresos_mes[0].total),20);assert.equal(Number(sat.kpi.asistencia_promedio),1);
 assert.equal(await scalar('SELECT count(*) FROM finanzas_ingreso WHERE iglesia_id=$1',[M]),2);
});

test('administrador que tiene cargo real en su propia casa conserva acceso derivado al trasladarla',async()=>{
 await db.query('UPDATE persona SET usuario_id=$1 WHERE id=$2',[U,P]);
 await move();assert.equal(await scalar('SELECT count(*) FROM usuario_rol WHERE usuario_id=$1 AND iglesia_id=$2',[U,A]),1);
});

test('excepción de cargo no permite autoasignación sin cargo, cargo distinto ni autoridad insuficiente',async()=>{
 await assert.rejects(()=>db.query('INSERT INTO usuario_rol(usuario_id,iglesia_id,rol) VALUES($1,$2,$3)',[U,A,'LIDER_CDP']),/ROL_AUTOASIGNACION/);
 await db.query('UPDATE persona SET usuario_id=$1 WHERE id=$2',[U,P]);
 await assert.rejects(()=>db.query('INSERT INTO usuario_rol(usuario_id,iglesia_id,rol) VALUES($1,$2,$3)',[U,M,'SUBLIDER_CDP']),/ROL_AUTOASIGNACION/);
 await db.exec("SELECT set_config('test.rol','miembro',false)");
 await assert.rejects(()=>db.query('INSERT INTO usuario_rol(usuario_id,iglesia_id,rol) VALUES($1,$2,$3)',[U,M,'LIDER_CDP']),/ROL_AUTOASIGNACION/);
});

test('búsqueda de reporte encuentra miembros originales al cambiar de sede sin duplicarlos',async()=>{
 await move();
 const rows=(await db.query('SELECT * FROM fn_buscar_personas_reporte($1,$2,NULL,$3)',[A,'Líder',C])).rows;
 assert.equal(rows.length,2);assert.deepEqual(new Set(rows.map(r=>r.id)),new Set([P,S]));
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_membresia'),2);
});

test('búsqueda entre sedes considera todos los hermanos y excluye hijas autónomas',async()=>{
 await db.query('UPDATE persona SET iglesia_id=$1 WHERE id=$2',[B,P]);
 await db.query('UPDATE persona SET iglesia_id=$1 WHERE id=$2',[H,S]);
 const rows=(await db.query('SELECT * FROM fn_buscar_personas_reporte($1,$2)',[A,'Líder'])).rows;
 assert.equal(rows.length,1);assert.equal(rows[0].id,P);
 assert.equal(await scalar('SELECT count(*) FROM fn_buscar_personas_reporte($1,$2)',[A,'Sublíder']),0);
});

test('búsqueda con casa exige acceso autorizado y bloquea anónimos',async()=>{
 await db.exec("SELECT set_config('test.rol','miembro',false)");
 await assert.rejects(()=>db.query('SELECT * FROM fn_buscar_personas_reporte($1,$2,NULL,$3)',[M,'Líder',C]),/CDP_FUERA_DE_ALCANCE/);
 await db.exec("SELECT set_config('test.actor','',false)");
 await assert.rejects(()=>db.query('SELECT * FROM fn_buscar_personas_reporte($1,$2)',[M,'Líder']),/IGLESIA_FUERA_DE_ALCANCE/);
});

test('visita desde un satélite hermano pasa validación y no genera membresía',async()=>{
 await move();await db.query('UPDATE persona SET iglesia_id=$1 WHERE id=$2',[B,P]);
 await db.exec('CREATE TRIGGER validar_asistencia BEFORE INSERT ON casa_de_paz_asistencia FOR EACH ROW EXECUTE FUNCTION fn_validar_asistencia()');
 try {
 const rep=await scalar('SELECT id FROM casa_de_paz_reporte WHERE fecha_reunion=$1',['2026-11-13']);
 await db.query('INSERT INTO casa_de_paz_asistencia(reporte_id,persona_id,iglesia_id,es_menor) VALUES($1,$2,$3,false)',[rep,P,A]);
 assert.equal(await scalar('SELECT count(*) FROM casa_de_paz_membresia'),2);
 await db.query('UPDATE persona SET iglesia_id=$1 WHERE id=$2',[H,P]);
 await assert.rejects(()=>db.query('INSERT INTO casa_de_paz_asistencia(reporte_id,persona_id,iglesia_id,es_menor) VALUES($1,$2,$3,false)',[rep,P,A]),/ASISTENCIA_IGLESIA_DISTINTA/);
 } finally {await db.exec('DROP TRIGGER validar_asistencia ON casa_de_paz_asistencia');}
});

test('nuevas celebraciones resuelven sede por fecha y rechazan una sede incorrecta sin tocar reportes previos',async()=>{
 await move();const before=await state();
 assert.equal(await scalar('SELECT fn_sede_reporte_cdp($1,$2)',[C,'2026-11-05']),M);
 assert.equal(await scalar('SELECT fn_sede_reporte_cdp($1,$2)',[C,'2026-11-13']),A);
 await assert.rejects(()=>db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES($1,$2,$3)',[C,M,'2026-11-19']),/SEDE_NO_CORRESPONDE_A_FECHA/);
 assert.deepEqual(await state(),before);
 await db.query('INSERT INTO casa_de_paz_reporte(casa_de_paz_id,iglesia_id,fecha_reunion) VALUES($1,$2,$3)',[C,A,'2026-11-19']);
});

test('megafiesta atrasada se crea en la sede y red de su fecha',async()=>{
 await move();
 const ev=await scalar('SELECT fn_megafiesta_obtener_o_crear($1,$2)',[C,'2026-11-05']);
 const row=(await db.query('SELECT iglesia_id,red_id FROM evento WHERE id=$1',[ev])).rows[0];
 assert.equal(row.iglesia_id,M);assert.equal(row.red_id,R);
});

test('constructor conserva responsables de casa archivada dentro de retención y excluye vencidas',async()=>{
 await db.query("UPDATE casa_de_paz SET fecha_eliminacion=now()-interval '1 day' WHERE id=$1",[C]);
 assert.equal(await scalar('SELECT count(*) FROM fn_cargos_cdp_sede_grupo($1)',[M]),2);
 await db.query("UPDATE casa_de_paz SET fecha_eliminacion=now()-interval '31 days' WHERE id=$1",[C]);
 assert.equal(await scalar('SELECT count(*) FROM fn_cargos_cdp_sede_grupo($1)',[M]),0);
});
