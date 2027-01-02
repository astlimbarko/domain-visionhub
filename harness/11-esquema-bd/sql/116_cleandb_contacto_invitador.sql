begin;
-- Aplicar después del esquema de CleanDB. Consulta de contacto para corroborar una ficha.

CREATE OR REPLACE FUNCTION public.cleandb_contacto_lider_casa(p_scope uuid, p_person uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object(
    'tiene_casa', casa.id IS NOT NULL,
    'casa_de_paz', CASE WHEN s.casa_de_paz_id IS NULL THEN casa.etiqueta END,
    'red', CASE WHEN s.casa_de_paz_id IS NULL THEN red.nombre END,
    'lider', lider.nombre,
    'telefono', contacto.numero,
    'invitador', invitacion.nombre,
    'telefono_invitador', telefono_invitador.numero
  )
  FROM cleandb_private.operational_scopes() s
  JOIN public.persona p ON p.id = p_person AND p.iglesia_id = s.iglesia_id
    AND p.fecha_eliminacion IS NULL
  LEFT JOIN LATERAL (
    SELECT h.id, public.fn_etiqueta_cdp(h.id) AS etiqueta
    FROM public.casa_de_paz_membresia m
    JOIN public.casa_de_paz h ON h.id=m.casa_de_paz_id
      AND h.iglesia_id=s.iglesia_id AND h.activo AND h.fecha_eliminacion IS NULL
    WHERE m.persona_id=p.id AND m.iglesia_id=s.iglesia_id AND m.es_principal
      AND m.fecha_inicio<=current_date AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
      AND (s.casa_de_paz_id IS NULL OR s.casa_de_paz_id=h.id)
    ORDER BY m.fecha_inicio DESC, m.id
    LIMIT 1
  ) casa ON true
  LEFT JOIN LATERAL (
    SELECT r.nombre
    FROM public.casa_de_paz_red cr
    JOIN public.red r ON r.id=cr.red_id AND r.iglesia_id=s.iglesia_id
      AND r.activo AND r.fecha_eliminacion IS NULL
    WHERE cr.casa_de_paz_id=casa.id AND cr.iglesia_id=s.iglesia_id
      AND cr.fecha_inicio<=current_date AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
      AND (s.red_id IS NULL OR s.red_id=r.id)
    ORDER BY cr.fecha_inicio DESC, cr.id
    LIMIT 1
  ) red ON true
  LEFT JOIN LATERAL (
    SELECT l.id, public.fn_nombre_completo(l) AS nombre
    FROM public.casa_de_paz_cargo cc
    JOIN public.cargo c ON c.id=cc.cargo_id AND c.codigo='LIDER_CDP'
      AND c.activo AND c.fecha_eliminacion IS NULL
    JOIN public.persona l ON l.id=cc.persona_id AND l.iglesia_id=s.iglesia_id
      AND l.fecha_eliminacion IS NULL
    WHERE cc.iglesia_id=s.iglesia_id AND cc.casa_de_paz_id=casa.id
      AND cc.fecha_inicio<=current_date AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
    ORDER BY cc.fecha_inicio DESC, cc.fecha_creacion DESC, cc.id
    LIMIT 1
  ) lider ON true
  LEFT JOIN LATERAL (
    SELECT t.numero
    FROM public.telefono_asignacion ta
    JOIN public.telefono t ON t.id=ta.telefono_id AND t.fecha_eliminacion IS NULL
    WHERE ta.persona_id=lider.id AND ta.iglesia_id=s.iglesia_id
      AND ta.activo AND ta.fecha_eliminacion IS NULL AND btrim(t.numero)<>''
    ORDER BY ta.es_principal DESC, ta.fecha_creacion DESC, ta.id
    LIMIT 1
  ) contacto ON true
  LEFT JOIN LATERAL (
    SELECT i.id, coalesce(CASE WHEN i.id IS NOT NULL THEN public.fn_nombre_completo(i) END, nullif(btrim(pl.invitado_por_txt), '')) AS nombre
    FROM public.persona_llegada pl
    LEFT JOIN public.persona i ON i.id=pl.invitado_por_id AND i.iglesia_id=s.iglesia_id
      AND i.fecha_eliminacion IS NULL AND i.id<>p.id
    WHERE pl.persona_id=p.id AND pl.iglesia_id=s.iglesia_id AND pl.fecha_eliminacion IS NULL
    ORDER BY pl.fecha_ingreso DESC, pl.fecha_creacion DESC, pl.id
    LIMIT 1
  ) invitacion ON true
  LEFT JOIN LATERAL (
    SELECT t.numero
    FROM public.telefono_asignacion ta
    JOIN public.telefono t ON t.id=ta.telefono_id AND t.fecha_eliminacion IS NULL
    WHERE ta.persona_id=invitacion.id AND ta.iglesia_id=s.iglesia_id
      AND ta.activo AND ta.fecha_eliminacion IS NULL AND btrim(t.numero)<>''
    ORDER BY ta.es_principal DESC, ta.fecha_creacion DESC, ta.id
    LIMIT 1
  ) telefono_invitador ON true
  WHERE auth.uid() IS NOT NULL AND s.id=p_scope
    AND cleandb_private.people_in_operational_scope(s.iglesia_id,ARRAY[p.id],p_scope)
    AND NOT EXISTS (
      SELECT FROM public.evangelismo e
      JOIN public.tipo_evangelismo te ON te.id=e.tipo_evangelismo_id
      WHERE e.persona_id=p.id AND e.fecha_eliminacion IS NULL AND te.codigo='SEMILLA'
    );
$$;

REVOKE ALL ON FUNCTION public.cleandb_contacto_lider_casa(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_contacto_lider_casa(uuid,uuid) TO authenticated;

DO $$
BEGIN
 IF has_function_privilege('anon','public.cleandb_contacto_lider_casa(uuid,uuid)','EXECUTE') OR NOT has_function_privilege('authenticated','public.cleandb_contacto_lider_casa(uuid,uuid)','EXECUTE') THEN
  RAISE EXCEPTION 'Permisos de contacto incorrectos';
 END IF;
END $$;
COMMIT;
