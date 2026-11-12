-- PROPUESTA LOCAL. Acceso histórico acotado: no otorga gestión actual de casas anteriores.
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
