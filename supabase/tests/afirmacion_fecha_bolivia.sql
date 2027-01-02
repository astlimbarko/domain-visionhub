-- Ejecutar SOLO en el contenedor vacío preparado con fixtures/afirmacion_fecha_baseline.sql.
-- La matriz usa la definición real migrada; solo sustituye el reloj en esa copia aislada.
\set ON_ERROR_STOP on
BEGIN;
DO $verify$
DECLARE b record; a record;
BEGIN
 SELECT * INTO b FROM public.test_baseline;
 SELECT pg_get_functiondef(oid) AS definition,proacl::text AS acl,proowner AS owner,
        proconfig AS config,prosecdef AS security_definer,oid AS function_oid
 INTO a FROM pg_proc WHERE oid=b.function_oid;
 IF a.definition <> replace(b.definition,$old$IF p_fecha IS NULL OR p_fecha > CURRENT_DATE THEN$old$,$new$IF p_fecha IS NULL OR p_fecha > (CASE
    WHEN p_proceso_codigo IN ('ALTAR', 'BAUTISMO', 'RSIL')
      THEN (now() AT TIME ZONE 'America/La_Paz')::date
    ELSE CURRENT_DATE
  END) THEN$new$) THEN
   RAISE EXCEPTION 'Cambio de cuerpo fuera de la validacion';
 END IF;
 IF ROW(a.acl,a.owner,a.config,a.security_definer,a.function_oid)
    IS DISTINCT FROM ROW(b.acl,b.owner,b.config,b.security_definer,b.function_oid) THEN
   RAISE EXCEPTION 'Cambio de firma/permisos/configuracion';
 END IF;
 IF (SELECT count(*) FROM public.persona_proceso_afirmacion) <> 0 THEN
   RAISE EXCEPTION 'La migracion escribio registros';
 END IF;
 -- Prueba real de aceptación con reloj del servidor y fila ficticia, solo en contenedor.
 PERFORM public.fn_afirmacion_registrar_proceso(
   '10000000-0000-0000-0000-000000000001','ALTAR',
   (now() AT TIME ZONE 'America/La_Paz')::date,NULL);
 IF NOT EXISTS (SELECT 1 FROM public.persona_proceso_afirmacion
   WHERE fecha=(now() AT TIME ZONE 'America/La_Paz')::date AND fecha_creacion=now()) THEN
   RAISE EXCEPTION 'Fecha o auditoria inconsistente';
 END IF;
END;
$verify$;
-- Eliminar SOLO las filas ficticias del test local previo, antes de la matriz.
DELETE FROM public.persona_proceso_afirmacion;
DELETE FROM public.test_ssva;
DO $clock$
DECLARE d text;
BEGIN
 d := pg_get_functiondef('public.fn_afirmacion_registrar_proceso(uuid, public.proceso_afirmacion_codigo_enum, date, uuid)'::regprocedure);
 d := replace(d,'now()', $clock_expr$((current_setting('test.now'))::timestamptz)$clock_expr$);
 d := replace(d,'CURRENT_DATE', $day_expr$(((current_setting('test.now'))::timestamptz AT TIME ZONE current_setting('TimeZone'))::date)$day_expr$);
 EXECUTE d;
END;
$clock$;
DO $matrix$
DECLARE
 v_zone text; v_case record; v_proc public.proceso_afirmacion_codigo_enum;
 v_fecha date; v_session date; v_limite date; v_invalid boolean;
 v_id uuid; v_message text; v_passed int := 0;
BEGIN
 FOREACH v_zone IN ARRAY ARRAY['UTC','America/La_Paz','Asia/Tokyo','America/Los_Angeles'] LOOP
  PERFORM set_config('TimeZone',v_zone,true);
  FOR v_case IN SELECT * FROM (VALUES
    ('2026-12-20T23:59:59Z','2026-12-20'::date),
    ('2026-12-21T00:00:00Z','2026-12-20'::date),
    ('2026-12-21T00:30:00Z','2026-12-20'::date),
    ('2026-12-21T03:59:59Z','2026-12-20'::date),
    ('2026-12-21T04:00:00Z','2026-12-21'::date),
    ('2026-12-01T00:30:00Z','2026-11-30'::date),
    ('2027-01-01T00:30:00Z','2026-12-31'::date),
    ('2027-01-01T04:00:00Z','2027-01-01'::date),
    ('2028-03-01T00:30:00Z','2028-02-29'::date)
  ) AS t(instant,bolivia_day) LOOP
   PERFORM set_config('test.now',v_case.instant,true);
   v_session := (v_case.instant::timestamptz AT TIME ZONE v_zone)::date;
   FOREACH v_proc IN ARRAY enum_range(NULL::public.proceso_afirmacion_codigo_enum) LOOP
    v_limite := CASE WHEN v_proc::text IN ('ALTAR','BAUTISMO','RSIL') THEN v_case.bolivia_day ELSE v_session END;
    FOREACH v_fecha IN ARRAY ARRAY[NULL::date,v_case.bolivia_day-1,v_case.bolivia_day,v_case.bolivia_day+1,v_session] LOOP
     v_invalid := v_fecha IS NULL OR v_fecha>v_limite;
     BEGIN
      v_id := public.fn_afirmacion_registrar_proceso('10000000-0000-0000-0000-000000000001',v_proc,v_fecha,NULL);
      IF v_invalid THEN RAISE EXCEPTION 'Acepto fecha invalida: %, %, %, %',v_zone,v_case.instant,v_proc,v_fecha; END IF;
      IF NOT EXISTS (SELECT 1 FROM public.persona_proceso_afirmacion WHERE id=v_id AND fecha=v_fecha AND fecha_creacion=now()) THEN
       RAISE EXCEPTION 'No conserva fecha manual/auditoria';
      END IF;
      IF v_proc='ALTAR' AND NOT EXISTS (SELECT 1 FROM public.test_ssva WHERE fecha=v_fecha) THEN
       RAISE EXCEPTION 'No preservo llamada SSVA con fecha';
      END IF;
      RAISE EXCEPTION USING ERRCODE='Z0001',MESSAGE='ROLLBACK_TEST_CASE';
     EXCEPTION
      WHEN SQLSTATE 'Z0001' THEN NULL;
      WHEN SQLSTATE 'P0001' THEN
       GET STACKED DIAGNOSTICS v_message=MESSAGE_TEXT;
       IF NOT v_invalid OR v_message NOT LIKE 'FECHA_INVALIDA:%' THEN RAISE; END IF;
     END;
     v_passed := v_passed+1;
    END LOOP;
   END LOOP;
  END LOOP;
 END LOOP;
 IF v_passed<>900 THEN RAISE EXCEPTION 'Matriz incompleta: %',v_passed; END IF;
 IF EXISTS (SELECT 1 FROM public.persona_proceso_afirmacion) OR EXISTS(SELECT 1 FROM public.test_ssva) THEN
  RAISE EXCEPTION 'Filas de prueba sin rollback';
 END IF;
 RAISE NOTICE 'PASS: % casos RPC; Fiesta/Membresia mantienen dia de sesion',v_passed;
END;
$matrix$;
-- Los permisos y errores previos a insertar siguen activos.
DO $guards$
DECLARE msg text;
BEGIN
 BEGIN
  PERFORM public.fn_afirmacion_registrar_proceso('00000000-0000-0000-0000-000000000000','ALTAR','2026-01-01',NULL);
  RAISE EXCEPTION 'No rechazo persona inexistente';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN
  GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT;
  IF msg NOT LIKE 'PERSONA_INEXISTENTE:%' THEN RAISE; END IF;
 END;
 PERFORM set_config('test.allow','false',true);
 BEGIN
  PERFORM public.fn_afirmacion_registrar_proceso('10000000-0000-0000-0000-000000000001','ALTAR','2026-01-01',NULL);
  RAISE EXCEPTION 'No verifico permisos';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN
  GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT;
  IF msg NOT LIKE 'AFIRMACION_SIN_PERMISO:%' THEN RAISE; END IF;
 END;
 PERFORM set_config('test.allow','true',true);
 BEGIN
  PERFORM public.fn_afirmacion_registrar_proceso('10000000-0000-0000-0000-000000000001','ALTAR','2026-01-01','30000000-0000-0000-0000-000000000001');
  RAISE EXCEPTION 'No verifico campana';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN
  GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT;
  IF msg NOT LIKE 'CAMPANA_INVALIDA:%' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: persona, permisos y campana; OID/ACL/config conservados';
END;
$guards$;
ROLLBACK;
