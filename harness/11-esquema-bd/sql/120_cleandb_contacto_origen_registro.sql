begin;
-- Muestra registros de Afirmación y Evangelismo sin atribuir una asignación vigente.

CREATE OR REPLACE FUNCTION public.cleandb_contacto_lider_casa(p_scope uuid, p_person uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object(
    'tiene_casa', casa.id IS NOT NULL,
    'casa_de_paz', coalesce(CASE WHEN s.casa_de_paz_id IS NULL THEN casa.etiqueta END, ultimo.etiqueta),
    'red', CASE WHEN s.casa_de_paz_id IS NULL THEN coalesce(red.nombre, ultimo.red) END,
    'origen_vinculo', ultimo.origen,
    'registro_afirmacion', casa.id IS NULL AND EXISTS (
      SELECT FROM public.persona_proceso_afirmacion a
      WHERE a.persona_id=p.id AND a.iglesia_id=s.iglesia_id AND a.fecha_eliminacion IS NULL
    ),
    'registro_evangelismo', registro_evangelismo.id IS NOT NULL,
    'red_evangelismo', registro_evangelismo.red,
    'lider', CASE WHEN NOT propio.es_lider THEN lider.nombre END,
    'telefono', CASE WHEN NOT propio.es_lider THEN contacto.numero END,
    'es_lider_propio', propio.es_lider,
    'telefono_persona', telefono_persona.numero,
    'invitador', invitacion.nombre,
    'telefono_invitador', datos_invitador.numero,
    'red_invitador', datos_invitador.red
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
      AND (s.red_id IS NULL OR EXISTS (
        SELECT FROM public.casa_de_paz_red asignacion
        WHERE asignacion.casa_de_paz_id=h.id AND asignacion.iglesia_id=s.iglesia_id
          AND asignacion.red_id=s.red_id AND asignacion.fecha_inicio<=current_date
          AND asignacion.fecha_fin IS NULL AND asignacion.fecha_eliminacion IS NULL
      ))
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
    SELECT coalesce(nullif(public.fn_etiqueta_cdp(h.id), ''), 'Casa de Paz sin nombre') AS etiqueta,
           red_vinculo.nombre AS red, v.origen
    FROM (
      SELECT m.casa_de_paz_id, m.fecha_inicio AS fecha_registro,
             coalesce(m.fecha_fin, current_date) AS fecha_red, m.id,
             CASE WHEN m.fecha_fin IS NOT NULL THEN 'historial'
                  ELSE 'vinculo_vigente' END AS origen
      FROM public.casa_de_paz_membresia m
      WHERE m.persona_id=p.id AND m.iglesia_id=s.iglesia_id
        AND m.fecha_inicio<=current_date AND m.fecha_eliminacion IS NULL
      UNION ALL
      SELECT u.casa_de_paz_id, pl.fecha_ingreso, pl.fecha_ingreso, pl.id, 'enlace'
      FROM public.persona_llegada pl
      JOIN public.casa_paz_url u ON u.id=pl.casa_paz_url_id AND u.iglesia_id=s.iglesia_id
      WHERE pl.persona_id=p.id AND pl.iglesia_id=s.iglesia_id
        AND pl.fecha_ingreso<=current_date AND pl.fecha_eliminacion IS NULL
    ) v
    JOIN public.casa_de_paz h ON h.id=v.casa_de_paz_id AND h.iglesia_id=s.iglesia_id
      AND h.fecha_eliminacion IS NULL
    LEFT JOIN LATERAL (
      SELECT r.id, r.nombre
      FROM public.casa_de_paz_red cr
      JOIN public.red r ON r.id=cr.red_id AND r.iglesia_id=s.iglesia_id
        AND r.fecha_eliminacion IS NULL
      WHERE cr.casa_de_paz_id=h.id AND cr.iglesia_id=s.iglesia_id
        AND cr.fecha_inicio<=v.fecha_red AND (cr.fecha_fin IS NULL OR cr.fecha_fin>=v.fecha_red)
        AND cr.fecha_eliminacion IS NULL
      ORDER BY cr.fecha_inicio DESC, cr.id
      LIMIT 1
    ) red_vinculo ON true
    WHERE casa.id IS NULL
      AND (s.casa_de_paz_id IS NULL OR s.casa_de_paz_id=h.id)
      AND (s.red_id IS NULL OR s.red_id=red_vinculo.id)
    ORDER BY v.fecha_registro DESC, (v.origen='enlace'), v.id
    LIMIT 1
  ) ultimo ON true
  LEFT JOIN LATERAL (
    SELECT l.id, l.iglesia_id, l.usuario_id, public.fn_nombre_completo(l) AS nombre
    FROM public.casa_de_paz_cargo cc
    JOIN public.cargo c ON c.id=cc.cargo_id AND c.codigo='LIDER_CDP'
      AND c.activo AND c.fecha_eliminacion IS NULL
    JOIN public.persona l ON l.id=cc.persona_id AND l.iglesia_id=cc.iglesia_id
      AND l.fecha_eliminacion IS NULL
    WHERE cc.casa_de_paz_id=casa.id
      AND (cc.iglesia_id=s.iglesia_id OR EXISTS (
        SELECT FROM public.iglesia satelite
        JOIN public.iglesia matriz ON matriz.id=satelite.iglesia_padre_id
          AND matriz.activo AND matriz.fecha_eliminacion IS NULL
        WHERE satelite.id=s.iglesia_id AND satelite.iglesia_padre_id=cc.iglesia_id
          AND satelite.activo AND satelite.fecha_eliminacion IS NULL
      ))
      AND cc.fecha_inicio<=current_date AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
    ORDER BY (cc.iglesia_id=s.iglesia_id) DESC, cc.fecha_inicio DESC, cc.fecha_creacion DESC, cc.id
    LIMIT 1
  ) lider ON true
  CROSS JOIN LATERAL (
    SELECT coalesce(lider.usuario_id=auth.uid(), false) AS es_lider
  ) propio
  LEFT JOIN LATERAL (
    SELECT t.numero
    FROM public.telefono_asignacion ta
    JOIN public.telefono t ON t.id=ta.telefono_id AND t.iglesia_id=s.iglesia_id
      AND t.fecha_eliminacion IS NULL
    WHERE propio.es_lider AND p.usuario_id IS DISTINCT FROM auth.uid()
      AND ta.persona_id=p.id AND ta.iglesia_id=s.iglesia_id
      AND ta.activo AND ta.fecha_eliminacion IS NULL AND btrim(t.numero)<>''
    ORDER BY ta.es_principal DESC, ta.fecha_creacion DESC, ta.id
    LIMIT 1
  ) telefono_persona ON true
  LEFT JOIN LATERAL (
    SELECT t.numero
    FROM public.telefono_asignacion ta
    JOIN public.telefono t ON t.id=ta.telefono_id AND t.iglesia_id=lider.iglesia_id AND t.fecha_eliminacion IS NULL
    WHERE ta.persona_id=lider.id AND ta.iglesia_id=lider.iglesia_id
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
      AND (i.id IS NOT NULL OR nullif(btrim(pl.invitado_por_txt), '') IS NOT NULL)
    ORDER BY pl.fecha_ingreso DESC, pl.fecha_creacion DESC, pl.id
    LIMIT 1
  ) invitacion ON true
  LEFT JOIN LATERAL (
    SELECT
      (
        SELECT t.numero
        FROM public.telefono_asignacion ta
        JOIN public.telefono t ON t.id=ta.telefono_id AND t.fecha_eliminacion IS NULL
        WHERE ta.persona_id=invitacion.id AND ta.iglesia_id=s.iglesia_id
          AND ta.activo AND ta.fecha_eliminacion IS NULL AND btrim(t.numero)<>''
        ORDER BY ta.es_principal DESC, ta.fecha_creacion DESC, ta.id
        LIMIT 1
      ) AS numero,
      (
        SELECT min(r.nombre)
        FROM (
          SELECT cr.red_id
          FROM public.casa_de_paz_membresia m
          JOIN public.casa_de_paz_red cr ON cr.casa_de_paz_id=m.casa_de_paz_id
            AND cr.iglesia_id=s.iglesia_id AND cr.fecha_eliminacion IS NULL
            AND cr.fecha_inicio<=current_date AND cr.fecha_fin IS NULL
          WHERE m.persona_id=invitacion.id AND m.iglesia_id=s.iglesia_id AND m.es_principal
            AND m.fecha_inicio<=current_date AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
          UNION
          SELECT rc.red_id
          FROM public.red_cargo rc
          WHERE rc.persona_id=invitacion.id AND rc.iglesia_id=s.iglesia_id
            AND rc.fecha_inicio<=current_date AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
        ) vinculo
        JOIN public.red r ON r.id=vinculo.red_id AND r.iglesia_id=s.iglesia_id
          AND r.activo AND r.fecha_eliminacion IS NULL
        WHERE s.casa_de_paz_id IS NULL AND (s.red_id IS NULL OR s.red_id=r.id)
        GROUP BY ()
        HAVING count(*)=1
      ) AS red
    WHERE (casa.id IS NULL OR (propio.es_lider
        AND invitacion.id IS DISTINCT FROM lider.id))
      AND invitacion.id IS NOT NULL
      AND cleandb_private.people_in_operational_scope(s.iglesia_id,ARRAY[invitacion.id],p_scope)
  ) datos_invitador ON true
  LEFT JOIN LATERAL (
    SELECT registros.id, CASE WHEN s.casa_de_paz_id IS NULL THEN r.nombre END AS red
    FROM (
      SELECT e.id, e.fecha, e.fecha_creacion, e.red_id, NULL::uuid AS casa_id
      FROM public.evangelismo_red e
      WHERE e.persona_id=p.id AND e.iglesia_id=s.iglesia_id
        AND e.fecha_eliminacion IS NULL AND s.casa_de_paz_id IS NULL
      UNION ALL
      SELECT e.id, e.fecha, e.fecha_creacion, red_fecha.red_id, e.casa_de_paz_id
      FROM public.evangelismo e
      LEFT JOIN LATERAL (
        SELECT cr.red_id
        FROM public.casa_de_paz_red cr
        WHERE cr.casa_de_paz_id=e.casa_de_paz_id AND cr.iglesia_id=s.iglesia_id
          AND cr.fecha_eliminacion IS NULL AND cr.fecha_inicio<=e.fecha
          AND (cr.fecha_fin IS NULL OR cr.fecha_fin>=e.fecha)
        ORDER BY cr.fecha_inicio DESC, cr.id
        LIMIT 1
      ) red_fecha ON true
      WHERE e.persona_id=p.id AND e.iglesia_id=s.iglesia_id AND e.fecha_eliminacion IS NULL
    ) registros
    LEFT JOIN public.red r ON r.id=registros.red_id AND r.iglesia_id=s.iglesia_id
      AND r.fecha_eliminacion IS NULL
    WHERE casa.id IS NULL
      AND (s.casa_de_paz_id IS NULL OR s.casa_de_paz_id=registros.casa_id)
      AND (s.red_id IS NULL OR s.red_id=r.id)
    ORDER BY (r.id IS NOT NULL) DESC, registros.fecha DESC, registros.fecha_creacion DESC, registros.id
    LIMIT 1
  ) registro_evangelismo ON true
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
