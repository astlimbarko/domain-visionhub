BEGIN;

CREATE OR REPLACE FUNCTION public.cleandb_detalle_ficha(p_scope uuid, p_person uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT jsonb_build_object(
    'membresia_completada', coalesce(p.membresia_completada, false),
    'bautizado', d.bautizado,
    'lugar_nacimiento', d.nacimiento_ciudad,
    'estado_civil', d.estado_civil,
    'ocupacion', d.ocupacion,
    'celular', (
      SELECT t.numero
      FROM public.telefono_asignacion a
      JOIN public.telefono t ON t.id=a.telefono_id AND t.iglesia_id=s.iglesia_id
        AND t.fecha_eliminacion IS NULL
      WHERE a.persona_id=p.id AND a.iglesia_id=s.iglesia_id
        AND a.activo AND a.fecha_eliminacion IS NULL AND btrim(t.numero)<>''
      ORDER BY a.es_principal DESC, a.fecha_creacion DESC, a.id
      LIMIT 1
    ),
    'roles', coalesce((
      SELECT jsonb_agg(roles.codigo ORDER BY roles.codigo)
      FROM (
        SELECT ur.rol::text AS codigo
        FROM public.usuario_rol ur
        WHERE ur.usuario_id=p.usuario_id AND ur.iglesia_id=s.iglesia_id
          AND ur.fecha_eliminacion IS NULL
        UNION
        SELECT c.codigo::text
        FROM public.red_cargo rc
        JOIN public.cargo c ON c.id=rc.cargo_id AND c.activo AND c.fecha_eliminacion IS NULL
        WHERE rc.persona_id=p.id AND rc.iglesia_id=s.iglesia_id
          AND s.casa_de_paz_id IS NULL AND (s.red_id IS NULL OR s.red_id=rc.red_id)
          AND rc.fecha_inicio<=current_date AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
        UNION
        SELECT c.codigo::text
        FROM public.casa_de_paz_cargo cc
        JOIN public.cargo c ON c.id=cc.cargo_id AND c.activo AND c.fecha_eliminacion IS NULL
        WHERE cc.persona_id=p.id AND cc.iglesia_id=s.iglesia_id
          AND (s.casa_de_paz_id IS NULL OR s.casa_de_paz_id=cc.casa_de_paz_id)
          AND (s.red_id IS NULL OR EXISTS (
            SELECT FROM public.casa_de_paz_red cr
            WHERE cr.iglesia_id=s.iglesia_id AND cr.casa_de_paz_id=cc.casa_de_paz_id
              AND cr.red_id=s.red_id AND cr.fecha_inicio<=current_date
              AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
          ))
          AND cc.fecha_inicio<=current_date AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
      ) roles
    ), '[]'::jsonb)
  )
  FROM cleandb_private.operational_scopes() s
  JOIN public.persona p ON p.id=p_person AND p.iglesia_id=s.iglesia_id
    AND p.fecha_eliminacion IS NULL
  LEFT JOIN public.persona_detalle d ON d.persona_id=p.id AND d.fecha_eliminacion IS NULL
  WHERE auth.uid() IS NOT NULL AND s.id=p_scope
    AND cleandb_private.people_in_operational_scope(s.iglesia_id, ARRAY[p.id], p_scope)
    AND NOT EXISTS (
      SELECT FROM public.evangelismo e
      JOIN public.tipo_evangelismo t ON t.id=e.tipo_evangelismo_id
      WHERE e.persona_id=p.id AND e.fecha_eliminacion IS NULL AND t.codigo='SEMILLA'
    );
$$;

REVOKE ALL ON FUNCTION public.cleandb_detalle_ficha(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_detalle_ficha(uuid,uuid) TO authenticated;

COMMIT;
