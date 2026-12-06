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
      'ingresos_mes', (SELECT jsonb_agg(to_jsonb(x)) FROM fn_ingresos_cdp(p_casa_de_paz_id, v_mes_desde, v_mes_hasta) x)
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

CREATE OR REPLACE FUNCTION public.fn_mis_iglesias_detalle()
 RETURNS TABLE(id uuid, nombre character varying, ciudad character varying, es_operativo boolean, es_pastor boolean, es_lider_afirmacion boolean, es_lider_evangelismo boolean, es_lider_envio boolean, es_lider_jovenes boolean, es_encargado_matrimonios boolean, es_evangelista boolean, iglesia_padre_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select i.id, i.nombre, i.ciudad, fn_es_operativo_en(i.id), fn_es_pastor_en(i.id),
         fn_es_lider_afirmacion_en(i.id), fn_es_lider_evangelismo_en(i.id),
         fn_es_lider_envio_en(i.id),
         fn_es_lider_jovenes_en(i.id), fn_es_encargado_matrimonios_en(i.id),
         fn_es_evangelista_en(i.id), i.iglesia_padre_id
  from iglesia i
  where i.id in (select fn_mis_iglesias())
    and i.activo
    and i.fecha_eliminacion is null
  order by i.nombre;
$function$;
