-- Integration checks run against prepared support identities. Everything rolls back.
BEGIN;
CREATE TEMP TABLE apoyo_test_resultado(prueba text,ok boolean);
GRANT SELECT,INSERT ON apoyo_test_resultado TO authenticated;
DO $test$
DECLARE r record; v_id uuid; v_code text; v_church uuid; v_found boolean:=false;
BEGIN
 FOR r IN SELECT p.* FROM private.cuenta_apoyo a JOIN public.persona p ON p.id=a.persona_id
  WHERE p.usuario_id IS NOT NULL AND p.fecha_eliminacion IS NULL
 LOOP
  PERFORM set_config('request.jwt.claim.sub',r.usuario_id::text,true);
  IF private.fn_cuenta_apoyo_sin_cargo() THEN
   v_church:=r.iglesia_id; v_found:=true; EXIT;
  END IF;
 END LOOP;
 IF NOT v_found THEN RAISE EXCEPTION 'No support-only identity available'; END IF;
 v_code:='QA'||upper(substr(md5(random()::text),1,4));
 PERFORM set_config('test.codigo',v_code,true);
 PERFORM set_config('test.iglesia',v_church::text,true);
 INSERT INTO public.colaborador_codigo(iglesia_id,departamento_codigo,codigo,duracion_minutos,creado_por)
 VALUES(v_church,'AFIRMACION',v_code,30,auth.uid());
END $test$;
SET LOCAL ROLE authenticated;
INSERT INTO apoyo_test_resultado VALUES
 ('sin_acceso_general_iglesia',(SELECT count(*)=0 FROM public.fn_mis_iglesias())),
 ('solo_persona_propia',(SELECT count(*)=1 FROM public.v_persona)),
 ('sin_historial_reportes',(SELECT count(*)=0 FROM public.casa_de_paz_reporte_historial)),
 ('sin_totales_reportes',(SELECT count(*)=0 FROM public.v_reporte_totales)),
 ('sin_formulario_incompleto',public.fn_mi_membresia_incompleta() IS NULL),
 ('sin_modal_actualizacion',public.fn_mi_actualizacion_membresia_pendiente() IS NULL);
DO $test$
BEGIN
 BEGIN
  INSERT INTO public.persona(iglesia_id,primer_nombre,primer_apellido,membresia_completada)
  VALUES(current_setting('test.iglesia')::uuid,'QA','Denied',false);
  INSERT INTO apoyo_test_resultado VALUES('alta_sin_colaboracion_bloqueada',false);
 EXCEPTION WHEN insufficient_privilege THEN
  INSERT INTO apoyo_test_resultado VALUES('alta_sin_colaboracion_bloqueada',true);
 END;
END $test$;
INSERT INTO apoyo_test_resultado VALUES
 ('canje_codigo_real',(public.fn_redimir_codigo_colaborador(current_setting('test.codigo'))).id IS NOT NULL);
INSERT INTO apoyo_test_resultado VALUES
 ('colaboracion_habilita_afirmacion',public.fn_puede_gestionar_afirmacion(current_setting('test.iglesia')::uuid)),
 ('colaboracion_lectura_personas',(SELECT count(*)>1 FROM public.v_persona));
RESET ROLE;
UPDATE public.colaborador_sesion SET estado='PAUSADO'
 WHERE usuario_id=auth.uid() AND colaborador_codigo_id IN
 (SELECT id FROM public.colaborador_codigo WHERE codigo=current_setting('test.codigo'));
SET LOCAL ROLE authenticated;
INSERT INTO apoyo_test_resultado VALUES
 ('pausado_no_habilita',NOT public.fn_puede_gestionar_afirmacion(current_setting('test.iglesia')::uuid));
RESET ROLE;
UPDATE public.colaborador_sesion SET estado='ACTIVO',fecha_fin=now()-interval '1 minute'
 WHERE usuario_id=auth.uid() AND colaborador_codigo_id IN
 (SELECT id FROM public.colaborador_codigo WHERE codigo=current_setting('test.codigo'));
SET LOCAL ROLE authenticated;
INSERT INTO apoyo_test_resultado VALUES
 ('vencido_no_habilita',NOT public.fn_puede_gestionar_afirmacion(current_setting('test.iglesia')::uuid));
RESET ROLE;
DO $test$
DECLARE r record;
BEGIN
 SELECT p.id,p.usuario_id INTO r FROM public.persona p
 JOIN public.usuario_rol u ON u.usuario_id=p.usuario_id AND u.fecha_eliminacion IS NULL
 WHERE p.fecha_eliminacion IS NULL LIMIT 1;
 IF r.id IS NULL THEN RAISE EXCEPTION 'No existing role identity found'; END IF;
 INSERT INTO private.cuenta_apoyo(persona_id) VALUES(r.id) ON CONFLICT DO NOTHING;
 PERFORM set_config('request.jwt.claim.sub',r.usuario_id::text,true);
 INSERT INTO apoyo_test_resultado VALUES('cargo_real_desactiva_restriccion',NOT private.fn_cuenta_apoyo_sin_cargo());
END $test$;
DO $assert$
BEGIN
 IF EXISTS (SELECT 1 FROM apoyo_test_resultado WHERE ok IS DISTINCT FROM true) THEN
  RAISE EXCEPTION 'Support account regression failed';
 END IF;
END $assert$;
SELECT * FROM apoyo_test_resultado ORDER BY prueba;
ROLLBACK;

