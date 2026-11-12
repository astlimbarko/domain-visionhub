-- PROPUESTA LOCAL. Historial de red por semanas completas lunes-domingo.
-- No modifica la adscripción registrada, ni concede gestión de casas anteriores.
CREATE OR REPLACE FUNCTION public.fn_historial_semanal_red(
  p_red_id uuid,p_desde date,p_hasta date
) RETURNS TABLE(
  casa_de_paz_id uuid,semana_inicio date,semana_fin date,
  estado text,asignaciones_red bigint,cantidad_reportes bigint,
  asistencias bigint,reportes jsonb
) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_iglesia uuid;v_inicio date;v_fin date;v_semana_actual date;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT r.iglesia_id INTO v_iglesia FROM public.red r WHERE r.id=p_red_id;
  IF v_iglesia IS NULL OR NOT (public.fn_es_super_admin() OR public.fn_es_pastor_en(v_iglesia)
    OR public.fn_es_operativo_en(v_iglesia) OR public.fn_es_lider_de_red(p_red_id)) THEN
    RAISE EXCEPTION 'HISTORIAL_SIN_PERMISO';
  END IF;
  IF p_desde IS NULL OR p_hasta IS NULL OR NOT isfinite(p_desde) OR NOT isfinite(p_hasta)
    OR p_desde>p_hasta OR p_hasta-p_desde>3660 THEN RAISE EXCEPTION 'HISTORIAL_RANGO_INVALIDO'; END IF;
  v_inicio:=date_trunc('week',p_desde::timestamp)::date;
  v_semana_actual:=date_trunc('week',(now() AT TIME ZONE 'America/La_Paz'))::date;
  v_fin:=least(date_trunc('week',p_hasta::timestamp)::date,v_semana_actual);
  RETURN QUERY
  WITH semanas AS (
    SELECT g::date lunes FROM generate_series(v_inicio::timestamp,v_fin::timestamp,interval '7 days') g
  ), casas_semanas AS (
    SELECT DISTINCT cr.casa_de_paz_id casa,s.lunes FROM public.casa_de_paz_red cr CROSS JOIN semanas s
    WHERE cr.red_id=p_red_id AND cr.fecha_eliminacion IS NULL
      AND cr.fecha_inicio<=s.lunes+6 AND (cr.fecha_fin IS NULL OR s.lunes<cr.fecha_fin)
  ), adscripciones AS (
    SELECT cs.casa,cs.lunes,count(DISTINCT cr.red_id) adscripciones
    FROM casas_semanas cs JOIN public.casa_de_paz_red cr ON cr.casa_de_paz_id=cs.casa
      AND cr.fecha_eliminacion IS NULL AND cr.fecha_inicio<=cs.lunes+6
      AND (cr.fecha_fin IS NULL OR cs.lunes<cr.fecha_fin)
    GROUP BY cs.casa,cs.lunes
  ), detalle AS (
    SELECT cs.casa,cs.lunes,count(rp.id) cantidad,
      coalesce(sum(vt.total_asistentes),0)::bigint asistentes,
      coalesce(bool_or(rp.reunion_no_realizada),false) no_realizada,
      coalesce(bool_or(rp.evento_megafiesta_id IS NOT NULL),false) megafiesta,
      coalesce(jsonb_agg(jsonb_build_object('id',rp.id,'fecha_reunion',rp.fecha_reunion,
        'no_realizada',rp.reunion_no_realizada,'megafiesta',rp.evento_megafiesta_id IS NOT NULL,
        'asistencias',coalesce(vt.total_asistentes,0)) ORDER BY rp.fecha_reunion,rp.id)
        FILTER(WHERE rp.id IS NOT NULL),'[]'::jsonb) datos
    FROM casas_semanas cs LEFT JOIN public.casa_de_paz_reporte rp
      ON rp.casa_de_paz_id=cs.casa AND rp.fecha_reunion BETWEEN cs.lunes AND cs.lunes+6
        AND rp.fecha_eliminacion IS NULL
    LEFT JOIN public.v_reporte_totales vt ON vt.reporte_id=rp.id
    GROUP BY cs.casa,cs.lunes
  )
  SELECT d.casa,d.lunes,d.lunes+6,
    CASE WHEN a.adscripciones<>1 THEN 'CONFLICTO_RED'
      WHEN d.cantidad>1 THEN 'CONFLICTO_REPORTES'
      WHEN d.cantidad=0 AND d.lunes=v_semana_actual THEN 'PENDIENTE'
      WHEN d.cantidad=0 THEN 'SIN_REPORTE'
      WHEN d.no_realizada THEN 'NO_REALIZADA'
      WHEN d.megafiesta THEN 'MEGAFIESTA' ELSE 'REALIZADA' END,
    a.adscripciones,
    CASE WHEN a.adscripciones<>1 THEN NULL::bigint ELSE d.cantidad END,
    CASE WHEN a.adscripciones<>1 OR d.cantidad<>1 THEN NULL::bigint ELSE d.asistentes END,
    CASE WHEN a.adscripciones<>1 THEN '[]'::jsonb ELSE d.datos END
  FROM detalle d JOIN adscripciones a ON a.casa=d.casa AND a.lunes=d.lunes
  ORDER BY d.lunes,d.casa;
END $$;
REVOKE ALL ON FUNCTION public.fn_historial_semanal_red(uuid,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_historial_semanal_red(uuid,date,date) TO authenticated;
