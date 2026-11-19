-- Instalada en Supabase el 19/11/2026; ver avance-mariana-2026-11-19.md.
CREATE OR REPLACE FUNCTION public.fn_resumen_red_historico(
  p_red_id uuid, p_desde date, p_hasta date, p_fecha_poblacion date DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_iglesia uuid; v_corte date; v_resultado jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT iglesia_id INTO v_iglesia FROM public.red WHERE id=p_red_id;
  IF v_iglesia IS NULL OR NOT (public.fn_es_super_admin()
    OR public.fn_es_pastor_en(v_iglesia) OR public.fn_es_operativo_en(v_iglesia)
    OR public.fn_es_lider_de_red(p_red_id)) THEN RAISE EXCEPTION 'HISTORIAL_SIN_PERMISO'; END IF;
  IF p_desde IS NULL OR p_hasta IS NULL OR p_desde>p_hasta THEN RAISE EXCEPTION 'HISTORIAL_RANGO_INVALIDO'; END IF;
  v_corte:=coalesce(p_fecha_poblacion,least(p_hasta,(now() AT TIME ZONE 'America/La_Paz')::date));
  IF v_corte>(now() AT TIME ZONE 'America/La_Paz')::date OR v_corte<p_desde OR v_corte>p_hasta THEN
    RAISE EXCEPTION 'HISTORIAL_CORTE_INVALIDO';
  END IF;
  WITH reportes AS (
    SELECT rp.id,rp.fecha_reunion,rp.reunion_no_realizada,coalesce(vt.total_asistentes,0) asistentes
    FROM public.casa_de_paz_reporte rp
    LEFT JOIN public.v_reporte_totales vt ON vt.reporte_id=rp.id
    WHERE rp.fecha_eliminacion IS NULL AND rp.fecha_reunion BETWEEN p_desde AND p_hasta
      AND private.fn_red_cdp_en_fecha(rp.casa_de_paz_id,rp.fecha_reunion)=p_red_id
  ), poblacion_periodo AS (
    SELECT count(DISTINCT m.persona_id) cantidad FROM public.casa_de_paz_membresia m
    JOIN public.casa_de_paz_red cr ON cr.casa_de_paz_id=m.casa_de_paz_id
    WHERE cr.red_id=p_red_id AND cr.fecha_eliminacion IS NULL
      AND m.es_principal AND m.fecha_eliminacion IS NULL
      AND daterange(cr.fecha_inicio,cr.fecha_fin,'[)')
        && daterange(p_desde,least(p_hasta,(now() AT TIME ZONE 'America/La_Paz')::date),'[]')
      AND daterange(m.fecha_inicio,m.fecha_fin,'[)')
        && (daterange(cr.fecha_inicio,cr.fecha_fin,'[)')
          * daterange(p_desde,least(p_hasta,(now() AT TIME ZONE 'America/La_Paz')::date),'[]'))
  )
  SELECT jsonb_build_object('red_id',p_red_id,'desde',p_desde,'hasta',p_hasta,
    'reportes_total',count(*),'reuniones_realizadas',count(*) FILTER(WHERE NOT reunion_no_realizada),
    'reuniones_no_realizadas',count(*) FILTER(WHERE reunion_no_realizada),
    'asistencias_total',coalesce(sum(asistentes) FILTER(WHERE NOT reunion_no_realizada),0),
    'asistencia_promedio',round(avg(asistentes) FILTER(WHERE NOT reunion_no_realizada),2),
    'fecha_poblacion',v_corte,'poblacion_corte',private.fn_poblacion_red_en_fecha(p_red_id,v_corte),
    'poblacion_unica_periodo',(SELECT cantidad FROM poblacion_periodo)) INTO v_resultado FROM reportes;
  RETURN v_resultado;
END $$;
REVOKE ALL ON FUNCTION public.fn_resumen_red_historico(uuid,date,date,date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_resumen_red_historico(uuid,date,date,date) TO authenticated;

-- No asignar al presente los antecedentes sin período. Exponerlos al administrador.
CREATE OR REPLACE FUNCTION public.fn_auditar_redes_historicas(
  p_iglesia_id uuid,p_desde date,p_hasta date
) RETURNS TABLE(reporte_id uuid,casa_de_paz_id uuid,fecha_reunion date,asignaciones bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT (public.fn_es_super_admin()
    OR public.fn_es_pastor_en(p_iglesia_id) OR public.fn_es_operativo_en(p_iglesia_id)) THEN
    RAISE EXCEPTION 'AUDITORIA_SIN_PERMISO';
  END IF;
  IF p_desde IS NULL OR p_hasta IS NULL OR p_desde>p_hasta THEN RAISE EXCEPTION 'HISTORIAL_RANGO_INVALIDO'; END IF;
  RETURN QUERY SELECT rp.id,rp.casa_de_paz_id,rp.fecha_reunion,count(cr.id)
  FROM public.casa_de_paz_reporte rp LEFT JOIN public.casa_de_paz_red cr
    ON cr.casa_de_paz_id=rp.casa_de_paz_id AND cr.fecha_eliminacion IS NULL
      AND cr.fecha_inicio<=rp.fecha_reunion AND (cr.fecha_fin IS NULL OR rp.fecha_reunion<cr.fecha_fin)
  WHERE rp.iglesia_id=p_iglesia_id AND rp.fecha_eliminacion IS NULL
    AND rp.fecha_reunion BETWEEN p_desde AND p_hasta
  GROUP BY rp.id,rp.casa_de_paz_id,rp.fecha_reunion HAVING count(cr.id)<>1;
END $$;
REVOKE ALL ON FUNCTION public.fn_auditar_redes_historicas(uuid,date,date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_auditar_redes_historicas(uuid,date,date) TO authenticated;

-- Instalada en Supabase el 19/11/2026; ver avance-mariana-2026-11-19.md.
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

-- Consulta acotada para Control de Reportes; nunca concede gestión de una casa.
CREATE OR REPLACE FUNCTION public.fn_control_reportes_red_historico(
  p_red_id uuid, p_desde date, p_hasta date
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_resultado jsonb;
BEGIN
  -- La RPC semanal autentica, autoriza la red y valida el rango antes de devolver filas.
  WITH semanas AS MATERIALIZED (
    SELECT * FROM public.fn_historial_semanal_red(p_red_id,p_desde,p_hasta)
  ), casas AS (
    SELECT DISTINCT s.casa_de_paz_id FROM semanas s
  ), reportes_permitidos AS (
    SELECT DISTINCT (j->>'id')::uuid id
    FROM semanas s CROSS JOIN LATERAL jsonb_array_elements(s.reportes) j
  )
  SELECT jsonb_build_object(
    'casas',coalesce((SELECT jsonb_agg(jsonb_build_object(
      'id',c.id,'etiqueta',public.fn_etiqueta_cdp(c.id),'activo',c.activo,
      'dia_reunion',c.dia_reunion,'lider_id',l.persona_id,'lider_nombre',l.nombre
    ) ORDER BY public.fn_etiqueta_cdp(c.id))
    FROM casas x JOIN public.casa_de_paz c ON c.id=x.casa_de_paz_id
    LEFT JOIN LATERAL (
      SELECT cc.persona_id,public.fn_nombre_completo(p) nombre
      FROM public.casa_de_paz_cargo cc JOIN public.cargo ca ON ca.id=cc.cargo_id
      JOIN public.persona p ON p.id=cc.persona_id
      WHERE cc.casa_de_paz_id=c.id AND ca.codigo='LIDER_CDP'
        AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
      ORDER BY cc.fecha_inicio DESC,cc.id LIMIT 1
    ) l ON true),'[]'::jsonb),
    'semanas',coalesce((SELECT jsonb_agg(to_jsonb(s) ORDER BY s.casa_de_paz_id,s.semana_inicio) FROM semanas s),'[]'::jsonb),
    'reportes',coalesce((SELECT jsonb_agg(jsonb_build_object(
      'reporte_id',rp.id,'casa_de_paz_id',rp.casa_de_paz_id,
      'fecha_reunion',rp.fecha_reunion,'fecha_creacion',rp.fecha_creacion,
      'total_asistentes',coalesce(vt.total_asistentes,0),'estado_carga',vt.estado_carga,
      'puede_editar',public.fn_puede_editar_reporte_cdp(rp.id)
    ) ORDER BY rp.fecha_reunion,rp.id)
    FROM reportes_permitidos x JOIN public.casa_de_paz_reporte rp ON rp.id=x.id
    LEFT JOIN public.v_reporte_totales vt ON vt.reporte_id=rp.id),'[]'::jsonb)
  ) INTO v_resultado;
  RETURN v_resultado;
END $$;
REVOKE ALL ON FUNCTION public.fn_control_reportes_red_historico(uuid,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_control_reportes_red_historico(uuid,date,date) TO authenticated;


