-- Resolve transferred groups in their current operational church.
CREATE OR REPLACE FUNCTION public.fn_mis_iglesias_detalle()
 RETURNS TABLE(id uuid, nombre character varying, ciudad character varying, es_operativo boolean, es_pastor boolean, es_lider_afirmacion boolean, es_lider_evangelismo boolean, es_lider_envio boolean, es_lider_jovenes boolean, es_encargado_matrimonios boolean, es_evangelista boolean, iglesia_padre_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 WITH disponibles AS (
  SELECT i.id,i.nombre,i.ciudad,
    public.fn_es_operativo_en(i.id) AS es_operativo,
    public.fn_es_pastor_en(i.id) AS es_pastor,
    public.fn_es_lider_afirmacion_en(i.id) AS es_lider_afirmacion,
    public.fn_es_lider_evangelismo_en(i.id) AS es_lider_evangelismo,
    public.fn_es_lider_envio_en(i.id) AS es_lider_envio,
    public.fn_es_lider_jovenes_en(i.id) AS es_lider_jovenes,
    public.fn_es_encargado_matrimonios_en(i.id) AS es_encargado_matrimonios,
    public.fn_es_evangelista_en(i.id) AS es_evangelista,
    i.iglesia_padre_id
  FROM public.iglesia i
  WHERE i.id IN (SELECT public.fn_mis_iglesias())
    AND i.activo AND i.fecha_eliminacion IS NULL
 ), contextos AS (
  SELECT d.*,
    (d.es_operativo OR d.es_pastor OR d.es_lider_afirmacion
     OR d.es_lider_evangelismo OR d.es_lider_envio OR d.es_lider_jovenes
     OR d.es_encargado_matrimonios OR d.es_evangelista
     OR EXISTS (
       SELECT 1 FROM public.casa_de_paz_cargo cc
       JOIN public.casa_de_paz cdp ON cdp.id=cc.casa_de_paz_id
       JOIN public.cargo ca ON ca.id=cc.cargo_id
       WHERE cdp.iglesia_id=d.id AND cc.persona_id=public.fn_mi_persona_id()
        AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
        AND ca.codigo IN ('LIDER_CDP','SUBLIDER_CDP')
     )
     OR EXISTS (
       SELECT 1 FROM public.red_cargo rc
       JOIN public.red r ON r.id=rc.red_id
       JOIN public.cargo ca ON ca.id=rc.cargo_id
       WHERE r.iglesia_id=d.id AND rc.persona_id=public.fn_mi_persona_id()
        AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
        AND ca.codigo IN ('LIDER_RED','SUBLIDER_RED')
     )) AS tiene_contexto
  FROM disponibles d
 )
 SELECT c.id,c.nombre,c.ciudad,c.es_operativo,c.es_pastor,c.es_lider_afirmacion,
   c.es_lider_evangelismo,c.es_lider_envio,c.es_lider_jovenes,
   c.es_encargado_matrimonios,c.es_evangelista,c.iglesia_padre_id
 FROM contextos c
 -- Identity-only legacy churches are not operational destinations when
 -- this account has a real panel elsewhere. Keep the original fallback
 -- for accounts without any panel and the complete Super Admin inventory.
 WHERE public.fn_es_super_admin() OR c.tiene_contexto
    OR NOT EXISTS (SELECT 1 FROM contextos x WHERE x.tiene_contexto)
 ORDER BY c.nombre;
$function$;

-- Skip restricted financial reads before constructing the dashboard.
CREATE OR REPLACE FUNCTION public.fn_dashboard_lider_cdp(p_casa_de_paz_id uuid, p_fecha date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_resultado  JSONB;
  v_mes_desde  DATE := date_trunc('month', p_fecha)::date;
  v_mes_hasta  DATE := (date_trunc('month', p_fecha) + interval '1 month - 1 day')::date;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id;

  IF v_iglesia_id IS NULL OR v_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'DASHBOARD_FUERA_DE_ALCANCE: sin acceso a la casa de paz %', p_casa_de_paz_id
      USING ERRCODE = 'P0001';
  END IF;

  IF NOT (fn_es_lider_cdp(p_casa_de_paz_id) OR fn_es_sublider_cdp(p_casa_de_paz_id) OR fn_es_rol_superior_de_cdp(p_casa_de_paz_id)) THEN
    RAISE EXCEPTION 'DASHBOARD_FUERA_DE_ALCANCE: sin cargo vigente en la casa de paz %', p_casa_de_paz_id
      USING ERRCODE = 'P0001';
  END IF;

  SELECT jsonb_build_object(
    'casa_de_paz', (
      SELECT jsonb_build_object(
        'id', c.id, 'nombre', fn_etiqueta_cdp(c.id),
        'red', (SELECT r.nombre FROM casa_de_paz_red cdr JOIN red r ON r.id = cdr.red_id
                WHERE cdr.casa_de_paz_id = c.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL),
        'red_color', (SELECT r.color FROM casa_de_paz_red cdr JOIN red r ON r.id = cdr.red_id
                WHERE cdr.casa_de_paz_id = c.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL),
        'miembros_total', (SELECT count(*) FROM casa_de_paz_membresia m
                           WHERE m.casa_de_paz_id = c.id AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL),
        'ultima_reunion', (SELECT max(rep.fecha_reunion) FROM casa_de_paz_reporte rep
                           WHERE rep.casa_de_paz_id = c.id AND rep.fecha_eliminacion IS NULL)
      )
      FROM casa_de_paz c WHERE c.id = p_casa_de_paz_id
    ),
    'kpi', jsonb_build_object(
      'miembros_activos', fn_kpi_miembros_activos(p_casa_de_paz_id, p_fecha),
      'asistencia_ultima', fn_kpi_asistencia_ultima(p_casa_de_paz_id),
      'ingresos_mes', CASE WHEN fn_puede_ver_ingresos_cdp(p_casa_de_paz_id)
        THEN (SELECT jsonb_agg(to_jsonb(x)) FROM fn_ingresos_cdp(p_casa_de_paz_id, v_mes_desde, v_mes_hasta) x)
        ELSE NULL END
    ),
    'asistencia_historico', (
      SELECT jsonb_agg(to_jsonb(t) ORDER BY t.fecha_reunion)
      FROM (
        SELECT vt.fecha_reunion, vt.total_asistentes, vt.total_menores, vt.total_mayores
        FROM v_reporte_totales vt WHERE vt.casa_de_paz_id = p_casa_de_paz_id
        ORDER BY vt.fecha_reunion DESC LIMIT 8
      ) t
    ),
    'miembros', (SELECT jsonb_agg(to_jsonb(m) ORDER BY m.semanas_sin_venir DESC NULLS FIRST) FROM fn_lista_miembros_cdp(p_casa_de_paz_id) m),
    'alertas', jsonb_build_object(
      'inactivos', (SELECT jsonb_agg(to_jsonb(i)) FROM fn_inactividad_cdp(p_casa_de_paz_id) i WHERE i.supera_umbral),
      'reconciliados', (SELECT jsonb_agg(to_jsonb(r)) FROM fn_reconciliados_cdp(p_casa_de_paz_id) r),
      'simpatizantes', (SELECT jsonb_agg(to_jsonb(s)) FROM fn_simpatizantes_cdp(p_casa_de_paz_id) s)
    ),
    'proximos', (SELECT jsonb_agg(to_jsonb(p)) FROM fn_proximos_cdp(p_casa_de_paz_id) p)
  ) INTO v_resultado;

  RETURN v_resultado;
END;
$function$;
