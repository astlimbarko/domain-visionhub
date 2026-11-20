-- Solo base local cruce_sedes_v1: parte de permisos_reales_v3 del ensayo Mariana.
-- Requiere /tmp/triggers-cruce-reales.sql exportado en solo lectura de producción.
\set ON_ERROR_STOP on
DO $$BEGIN IF current_database()<>'cruce_sedes_v1' THEN RAISE EXCEPTION 'SOLO_ENSAYO_LOCAL';END IF;END$$;
BEGIN;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',false);
-- La copia no contiene secretos OTP reales. El caso OTP se prueba por separado.
UPDATE estructura_organigrama SET otp_requerido=false;
CREATE TEMP TABLE casas_previas AS SELECT id,to_jsonb(c) fila FROM casa_de_paz c;
CREATE TEMP TABLE auditoria_previa AS SELECT id,to_jsonb(t) fila FROM casa_de_paz_traslado t;
INSERT INTO iglesia(id,nombre,tipo,iglesia_padre_id,activo)
VALUES('00000000-0000-0000-0000-000000007001','Satélite sintético','SATELITE','e90aa1e7-25b1-48a4-a584-919966728fd9',true);
INSERT INTO red(id,nombre,iglesia_id,activo) VALUES('00000000-0000-0000-0000-000000007002','Destino sintético','00000000-0000-0000-0000-000000007001',true);
INSERT INTO casa_de_paz(id,iglesia_id,activo) VALUES('00000000-0000-0000-0000-000000007003','e90aa1e7-25b1-48a4-a584-919966728fd9',true);
INSERT INTO casa_de_paz_red(id,iglesia_id,casa_de_paz_id,red_id,fecha_inicio)
VALUES(gen_random_uuid(),'e90aa1e7-25b1-48a4-a584-919966728fd9','00000000-0000-0000-0000-000000007003','59835d7f-4785-4ce6-b193-2b807b457320','2026-08-21');
INSERT INTO casa_de_paz_cargo(id,iglesia_id,casa_de_paz_id,persona_id,cargo_id,fecha_inicio)
VALUES(gen_random_uuid(),'e90aa1e7-25b1-48a4-a584-919966728fd9','00000000-0000-0000-0000-000000007003','00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000502','2026-08-21');
INSERT INTO cargo(id,codigo,activo) VALUES('00000000-0000-0000-0000-000000007004','SUBLIDER_CDP',true);
INSERT INTO casa_de_paz_cargo(id,iglesia_id,casa_de_paz_id,persona_id,cargo_id,fecha_inicio)
VALUES(gen_random_uuid(),'e90aa1e7-25b1-48a4-a584-919966728fd9','00000000-0000-0000-0000-000000007003','00000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000007004','2026-08-21');
INSERT INTO casa_de_paz_membresia(id,iglesia_id,casa_de_paz_id,persona_id,es_principal,fecha_inicio)
VALUES(gen_random_uuid(),'e90aa1e7-25b1-48a4-a584-919966728fd9','00000000-0000-0000-0000-000000007003','00000000-0000-0000-0000-000000000002',true,'2026-08-21');
INSERT INTO casa_de_paz_reporte(id,iglesia_id,casa_de_paz_id,fecha_reunion,reunion_no_realizada,fecha_creacion)
VALUES('00000000-0000-0000-0000-000000007101','e90aa1e7-25b1-48a4-a584-919966728fd9','00000000-0000-0000-0000-000000007003','2026-11-05',false,now());
\i /work/sql/10_grupo_administrativo.propuesta.sql
\i /work/sql/11_traslado_entre_sedes.propuesta.sql
\i /work/sql/12_constructor_cargos_sede.propuesta.sql
\i /work/sql/13_lecturas_sede_historica.propuesta.sql
\i /tmp/triggers-cruce-reales.sql
\i /tmp/rol-derivado-real.sql
\i /work/sql/14_roles_derivados_cdp.propuesta.sql
\i /work/sql/15_personas_grupo.propuesta.sql
\i /work/sql/16_contexto_reporte.propuesta.sql
CREATE TEMP TABLE protegidas AS SELECT jsonb_build_object(
 'persona',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM persona t),
 'miembros',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_membresia t),
 'cargos',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_cargo t),
 'reportes',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_reporte t),
 'asistencias',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_asistencia t)) fila;
SET ROLE authenticated;
SELECT fn_previsualizar_traslado_cdp('00000000-0000-0000-0000-000000007003','00000000-0000-0000-0000-000000007002','2026-11-09')->>'integrantes' integrantes;
SELECT fn_trasladar_cdp_red('00000000-0000-0000-0000-000000007003','59835d7f-4785-4ce6-b193-2b807b457320','00000000-0000-0000-0000-000000007002','2026-11-09','Ensayo local con triggers reales')->>'ya_aplicado' primera;
SELECT fn_trasladar_cdp_red('00000000-0000-0000-0000-000000007003','59835d7f-4785-4ce6-b193-2b807b457320','00000000-0000-0000-0000-000000007002','2026-11-09','Reintento local')->>'ya_aplicado' reintento;
RESET ROLE;
DO $$DECLARE actual jsonb;BEGIN
 SELECT jsonb_build_object(
 'persona',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM persona t),
 'miembros',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_membresia t),
 'cargos',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_cargo t),
 'reportes',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_reporte t),
 'asistencias',(SELECT jsonb_agg(to_jsonb(t) ORDER BY id) FROM casa_de_paz_asistencia t)) INTO actual;
 IF actual IS DISTINCT FROM (SELECT fila FROM protegidas) THEN RAISE EXCEPTION 'DATOS_PROTEGIDOS_CAMBIARON';END IF;
 IF EXISTS(SELECT 1 FROM casas_previas p JOIN casa_de_paz c USING(id) WHERE p.fila IS DISTINCT FROM to_jsonb(c)) THEN RAISE EXCEPTION 'OTRA_CASA_CAMBIO';END IF;
 IF EXISTS(SELECT 1 FROM auditoria_previa p JOIN casa_de_paz_traslado t USING(id) WHERE p.fila IS DISTINCT FROM (to_jsonb(t)-'iglesia_origen_id'-'iglesia_destino_id'-'grupo_administrativo_id')) THEN RAISE EXCEPTION 'AUDITORIA_ANTERIOR_CAMBIO';END IF;
 IF NOT EXISTS(SELECT 1 FROM usuario_rol WHERE usuario_id='00000000-0000-0000-0000-000000000001' AND iglesia_id='00000000-0000-0000-0000-000000007001' AND rol='LIDER_CDP' AND fecha_eliminacion IS NULL) THEN RAISE EXCEPTION 'FALTA_ACCESO_DESTINO';END IF;
 IF private.fn_iglesia_cdp_para_lectura('00000000-0000-0000-0000-000000007003','2026-11-05',NULL)<>'e90aa1e7-25b1-48a4-a584-919966728fd9' THEN RAISE EXCEPTION 'HISTORIA_ORIGEN';END IF;
 IF private.fn_iglesia_cdp_para_lectura('00000000-0000-0000-0000-000000007003','2026-11-13',NULL)<>'00000000-0000-0000-0000-000000007001' THEN RAISE EXCEPTION 'HISTORIA_DESTINO';END IF;
END$$;
SET ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',false);
DO $$BEGIN
 IF NOT fn_es_sublider_cdp('00000000-0000-0000-0000-000000007003') OR NOT fn_puede_reportar_cdp('00000000-0000-0000-0000-000000007003') THEN RAISE EXCEPTION 'SUBLIDER_SIN_ACCESO';END IF;
 IF (SELECT count(*) FROM casa_de_paz_reporte WHERE id='00000000-0000-0000-0000-000000007101')<>1 THEN RAISE EXCEPTION 'HISTORIA_NO_VISIBLE';END IF;
 IF fn_sede_reporte_cdp('00000000-0000-0000-0000-000000007003','2026-11-19')<>'00000000-0000-0000-0000-000000007001' THEN RAISE EXCEPTION 'CONTEXTO_SUBLIDER';END IF;
END$$;
INSERT INTO casa_de_paz_reporte(id,iglesia_id,casa_de_paz_id,fecha_reunion,reunion_no_realizada)
VALUES('00000000-0000-0000-0000-000000007102',fn_sede_reporte_cdp('00000000-0000-0000-0000-000000007003','2026-11-19'),'00000000-0000-0000-0000-000000007003','2026-11-19',false);
RESET ROLE;
SELECT 'CRUCE CON PERMISOS Y TRIGGERS REALES: APROBADO (ESQUEMA PARCIAL)' resultado;
COMMIT;
