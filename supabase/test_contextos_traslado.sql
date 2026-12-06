-- Regression: run BEGIN, baseline section, migration SQL, assertions, ROLLBACK.
-- No passwords, account updates or permanent fixture changes.
BEGIN;
CREATE TEMP TABLE contexto_regresion (
 usuario_id uuid PRIMARY KEY, alcance uuid[], iglesias uuid[], contextos uuid[], super_admin boolean
);
DO $test$
DECLARE u record; v_all uuid[]; v_church uuid[]; v_context uuid[];
BEGIN
 FOR u IN
  WITH roles AS (
   SELECT usuario_id,rol,row_number() OVER(PARTITION BY rol ORDER BY fecha_creacion) n
   FROM public.usuario_rol WHERE fecha_eliminacion IS NULL
  )
  SELECT usuario_id FROM roles WHERE n=1
  UNION SELECT p.usuario_id FROM private.cuenta_apoyo a JOIN public.persona p ON p.id=a.persona_id WHERE p.usuario_id IS NOT NULL
  UNION SELECT p.usuario_id FROM public.casa_de_paz_traslado t
   JOIN public.casa_de_paz_cargo cc ON cc.casa_de_paz_id=t.casa_de_paz_id
   JOIN public.persona p ON p.id=cc.persona_id
   WHERE cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL AND p.usuario_id IS NOT NULL
 LOOP
  PERFORM set_config('request.jwt.claim.sub',u.usuario_id::text,true);
  SELECT coalesce(array_agg(x ORDER BY x),'{}') INTO v_all FROM public.fn_mis_iglesias() x;
  SELECT coalesce(array_agg(id ORDER BY id),'{}') INTO v_church FROM public.fn_mis_iglesias_detalle();
  SELECT coalesce(array_agg(c.id ORDER BY c.id),'{}') INTO v_context
  FROM public.fn_mis_iglesias_detalle() c
  CROSS JOIN LATERAL (SELECT public.fn_mis_roles_dashboard(c.id) j) r
  WHERE c.es_operativo OR c.es_pastor OR c.es_lider_afirmacion OR c.es_lider_evangelismo
   OR c.es_lider_envio OR c.es_lider_jovenes OR c.es_encargado_matrimonios OR c.es_evangelista
   OR coalesce(jsonb_array_length(nullif(r.j->'cdp_lider','null'::jsonb)),0)>0
   OR coalesce(jsonb_array_length(nullif(r.j->'cdp_sublider','null'::jsonb)),0)>0
   OR coalesce(jsonb_array_length(nullif(r.j->'redes_lider','null'::jsonb)),0)>0;
  INSERT INTO contexto_regresion VALUES(u.usuario_id,v_all,v_church,v_context,public.fn_es_super_admin());
 END LOOP;
END $test$;
-- Insert the migration SQL here when testing before deployment.
DO $test$
DECLARE r record; v_actual uuid[]; v_scope uuid[]; v_expected uuid[];
BEGIN
 FOR r IN SELECT * FROM contexto_regresion LOOP
  PERFORM set_config('request.jwt.claim.sub',r.usuario_id::text,true);
  SELECT coalesce(array_agg(x ORDER BY x),'{}') INTO v_scope FROM public.fn_mis_iglesias() x;
  IF v_scope IS DISTINCT FROM r.alcance THEN RAISE EXCEPTION 'Authorization scope changed'; END IF;
  SELECT coalesce(array_agg(id ORDER BY id),'{}') INTO v_actual FROM public.fn_mis_iglesias_detalle();
  v_expected:=CASE WHEN r.super_admin OR cardinality(r.contextos)=0 THEN r.iglesias ELSE r.contextos END;
  IF v_actual IS DISTINCT FROM v_expected THEN RAISE EXCEPTION 'Operational contexts changed unexpectedly'; END IF;
 END LOOP;
END $test$;
SELECT count(*) cuentas_revisadas,true alcance_conservado,true contextos_correctos FROM contexto_regresion;
ROLLBACK;
