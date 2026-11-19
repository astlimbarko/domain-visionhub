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
