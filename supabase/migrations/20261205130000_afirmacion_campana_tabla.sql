-- Campañas de Afirmación (2026-12-05): la sección "Eventos" de Afirmación
-- reutilizaba la tabla `evento` (compartida con el calendario) marcando las
-- filas con `es_afirmacion = true`. Eso mezclaba dos conceptos distintos: un
-- evento de calendario (con Casa de Paz / Red / horario) y una CAMPAÑA, que
-- agrupa los registros de un período para poder filtrarlos y evitar cargar
-- fechas equivocadas.
--
-- Se crea una tabla propia `campana_afirmacion`, se migran SOLO las filas de
-- Afirmación y se deja `evento` intacta para el calendario / Megafiesta.
--
-- Las RPC de Afirmación conservan su nombre y firma (para no romper el
-- frontend); solo cambian por dentro para leer/escribir `campana_afirmacion`.

-- ── 1) Tabla propia ──────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.campana_afirmacion (
  id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  iglesia_id           UUID NOT NULL REFERENCES public.iglesia(id),
  titulo               VARCHAR(200) NOT NULL,
  descripcion          TEXT,
  fecha_inicio         DATE NOT NULL,
  fecha_fin            DATE,
  -- Procesos que cubre: ALTAR, RSIL, BAUTISMO, MEMBRESIA_NUEVOS.
  -- NULL = campaña vieja sin restricción (aparece en todas las puertas).
  actividades          TEXT[],
  fecha_creacion       TIMESTAMPTZ NOT NULL DEFAULT now(),
  fecha_actualizacion  TIMESTAMPTZ,
  creado_por           UUID REFERENCES auth.users(id),
  actualizado_por      UUID REFERENCES auth.users(id),
  fecha_eliminacion    TIMESTAMPTZ,
  eliminado_por        UUID REFERENCES auth.users(id),
  CONSTRAINT chk_campana_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_inicio)
);

CREATE INDEX IF NOT EXISTS idx_campana_afirmacion_iglesia_fecha
  ON public.campana_afirmacion (iglesia_id, fecha_inicio DESC)
  WHERE fecha_eliminacion IS NULL;

ALTER TABLE public.campana_afirmacion ENABLE ROW LEVEL SECURITY;
-- Sin policies: el acceso pasa siempre por las RPC SECURITY DEFINER de
-- Afirmación (igual que avance), no por SELECT directo del cliente.

-- ── 2) Migrar las filas que hoy son de Afirmación ────────────────────────────
-- Se conservan los mismos ids para que los registros que ya apuntan a ellas
-- sigan funcionando sin remapeo.
INSERT INTO public.campana_afirmacion (
  id, iglesia_id, titulo, descripcion, fecha_inicio, fecha_fin, actividades,
  fecha_creacion, fecha_actualizacion, creado_por, actualizado_por,
  fecha_eliminacion, eliminado_por
)
SELECT e.id, e.iglesia_id, e.titulo, e.descripcion, e.fecha_inicio, e.fecha_fin,
       e.afirmacion_actividades,
       e.fecha_creacion, e.fecha_actualizacion, e.creado_por, e.actualizado_por,
       e.fecha_eliminacion, e.eliminado_por
FROM public.evento e
WHERE e.es_afirmacion = true
ON CONFLICT (id) DO NOTHING;

-- ── 3) Los registros de personas pasan a apuntar a la campaña ────────────────
ALTER TABLE public.persona_proceso_afirmacion
  ADD COLUMN IF NOT EXISTS campana_id UUID REFERENCES public.campana_afirmacion(id);

UPDATE public.persona_proceso_afirmacion pp
   SET campana_id = pp.evento_id
 WHERE pp.evento_id IS NOT NULL
   AND pp.campana_id IS NULL
   AND EXISTS (SELECT 1 FROM public.campana_afirmacion c WHERE c.id = pp.evento_id);

CREATE INDEX IF NOT EXISTS idx_ppa_campana
  ON public.persona_proceso_afirmacion (campana_id)
  WHERE campana_id IS NOT NULL;

-- La columna vieja ya no se usa: los datos quedaron en campana_id.
DROP INDEX IF EXISTS public.idx_ppa_evento;
ALTER TABLE public.persona_proceso_afirmacion DROP COLUMN IF EXISTS evento_id;

-- ── 4) Sacar las filas de Afirmación de la tabla compartida ──────────────────
-- `evento` tiene un trigger que prohíbe el borrado físico, así que se hace
-- borrado lógico. Sin esto, las campañas seguían apareciendo en el calendario
-- de iglesia (fn_eventos_iglesia lista los eventos sin Casa de Paz ni Red).
UPDATE public.evento
   SET fecha_eliminacion = now()
 WHERE es_afirmacion = true
   AND fecha_eliminacion IS NULL;

-- Se dejan las columnas `es_afirmacion` / `afirmacion_actividades` como marca
-- histórica para poder revertir; Afirmación ya no las lee ni las escribe.

-- ── 5) RPC: crear campaña ────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_crear_evento(
  p_iglesia_id uuid, p_titulo text, p_fecha_inicio date, p_fecha_fin date,
  p_descripcion text, p_actividades text[]
)
 RETURNS uuid
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v_id uuid;
BEGIN
  IF NOT fn_puede_gestionar_afirmacion(p_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al módulo de Afirmación en esta iglesia' USING ERRCODE = 'P0001';
  END IF;
  IF coalesce(btrim(p_titulo),'') = '' THEN
    RAISE EXCEPTION 'CAMPANA_SIN_TITULO: la campaña necesita un título' USING ERRCODE = 'P0001';
  END IF;
  IF p_fecha_inicio IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_SIN_FECHA: la campaña necesita una fecha de inicio' USING ERRCODE = 'P0001';
  END IF;
  IF p_fecha_fin IS NOT NULL AND p_fecha_fin < p_fecha_inicio THEN
    RAISE EXCEPTION 'CAMPANA_FECHA_INVALIDA: la fecha de fin no puede ser anterior a la de inicio' USING ERRCODE = 'P0001';
  END IF;
  IF p_actividades IS NULL OR array_length(p_actividades, 1) IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_SIN_ACTIVIDADES: marcá al menos una actividad (Altar, RSIL o Bautismo+Membresía)' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO campana_afirmacion (iglesia_id, titulo, descripcion, fecha_inicio, fecha_fin, actividades, creado_por)
  VALUES (p_iglesia_id, btrim(p_titulo), NULLIF(btrim(p_descripcion),''),
          p_fecha_inicio, p_fecha_fin, p_actividades, auth.uid())
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

-- ── 6) RPC: listar campañas (con estadísticas) ───────────────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_listar_eventos(
  p_iglesia_id uuid, p_solo_activos boolean DEFAULT false, p_proceso_codigo text DEFAULT NULL
)
 RETURNS TABLE (
   id uuid, titulo text, tipo_evento_id uuid, tipo_nombre text, color text,
   fecha_inicio date, fecha_fin date, es_recurrente boolean, activo boolean,
   afirmacion_actividades text[],
   total_personas bigint, total_rsil bigint, total_bautismo bigint, total_membresia bigint
 )
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT fn_puede_gestionar_afirmacion(p_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al módulo de Afirmación en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  SELECT c.id, c.titulo::text,
         (SELECT te.id FROM tipo_evento te
           WHERE te.codigo = 'AFIRMACION' AND te.iglesia_id IS NULL AND te.fecha_eliminacion IS NULL
           LIMIT 1) AS tipo_evento_id,
         'Campaña de Afirmación'::text AS tipo_nombre,
         '#0071E3'::text AS color,
         c.fecha_inicio, c.fecha_fin,
         false AS es_recurrente,
         (c.fecha_inicio <= CURRENT_DATE AND (c.fecha_fin IS NULL OR c.fecha_fin >= CURRENT_DATE)) AS activo,
         c.actividades,
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.fecha_eliminacion IS NULL),
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.proceso_codigo = 'RSIL' AND pp.fecha_eliminacion IS NULL),
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.proceso_codigo = 'BAUTISMO' AND pp.fecha_eliminacion IS NULL),
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.proceso_codigo = 'MEMBRESIA_NUEVOS' AND pp.fecha_eliminacion IS NULL)
  FROM campana_afirmacion c
  WHERE c.iglesia_id = p_iglesia_id AND c.fecha_eliminacion IS NULL
    AND (NOT p_solo_activos OR (c.fecha_inicio <= CURRENT_DATE AND (c.fecha_fin IS NULL OR c.fecha_fin >= CURRENT_DATE)))
    AND (p_proceso_codigo IS NULL OR c.actividades IS NULL OR p_proceso_codigo = ANY(c.actividades))
  ORDER BY c.fecha_inicio DESC, c.fecha_creacion DESC;
END;
$function$;

-- ── 7) RPC: detalle de una campaña ───────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_evento_detalle(p_evento_id uuid)
 RETURNS TABLE (
   id uuid, titulo text, tipo_evento_id uuid, tipo_nombre text, color text,
   fecha_inicio date, fecha_fin date, es_recurrente boolean, activo boolean,
   afirmacion_actividades text[],
   total_personas bigint, total_rsil bigint, total_bautismo bigint, total_membresia bigint
 )
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v_iglesia_id uuid;
BEGIN
  SELECT c.iglesia_id INTO v_iglesia_id FROM campana_afirmacion c WHERE c.id = p_evento_id AND c.fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_INEXISTENTE: la campaña no existe' USING ERRCODE = 'P0001';
  END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al módulo de Afirmación en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  SELECT c.id, c.titulo::text,
         (SELECT te.id FROM tipo_evento te
           WHERE te.codigo = 'AFIRMACION' AND te.iglesia_id IS NULL AND te.fecha_eliminacion IS NULL
           LIMIT 1) AS tipo_evento_id,
         'Campaña de Afirmación'::text AS tipo_nombre,
         '#0071E3'::text AS color,
         c.fecha_inicio, c.fecha_fin,
         false AS es_recurrente,
         (c.fecha_inicio <= CURRENT_DATE AND (c.fecha_fin IS NULL OR c.fecha_fin >= CURRENT_DATE)) AS activo,
         c.actividades,
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.fecha_eliminacion IS NULL),
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.proceso_codigo = 'RSIL' AND pp.fecha_eliminacion IS NULL),
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.proceso_codigo = 'BAUTISMO' AND pp.fecha_eliminacion IS NULL),
         (SELECT count(DISTINCT pp.persona_id) FROM persona_proceso_afirmacion pp WHERE pp.campana_id = c.id AND pp.proceso_codigo = 'MEMBRESIA_NUEVOS' AND pp.fecha_eliminacion IS NULL)
  FROM campana_afirmacion c
  WHERE c.id = p_evento_id;
END;
$function$;

-- ── 8) RPC: colaboradores de una campaña ─────────────────────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_evento_colaboradores(p_evento_id uuid)
 RETURNS TABLE (persona_id uuid, nombre_completo text, red_nombre text, cantidad bigint)
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v_iglesia_id uuid;
BEGIN
  SELECT c.iglesia_id INTO v_iglesia_id FROM campana_afirmacion c WHERE c.id = p_evento_id AND c.fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_INEXISTENTE: la campaña no existe' USING ERRCODE = 'P0001';
  END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al módulo de Afirmación en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  WITH cargas AS (
    SELECT pp.creado_por AS usuario_id, count(*) AS cant
    FROM persona_proceso_afirmacion pp
    WHERE pp.campana_id = p_evento_id AND pp.fecha_eliminacion IS NULL AND pp.creado_por IS NOT NULL
    GROUP BY pp.creado_por
  )
  SELECT per.id,
         fn_nombre_completo(per)::text,
         r.nombre::text,
         c.cant
  FROM cargas c
  JOIN persona per ON per.usuario_id = c.usuario_id AND per.fecha_eliminacion IS NULL
  LEFT JOIN casa_de_paz_membresia cm ON cm.persona_id = per.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
  LEFT JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
  LEFT JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = cdp.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
  LEFT JOIN red r ON r.id = cdr.red_id
  ORDER BY c.cant DESC, fn_nombre_completo(per);
END;
$function$;

-- ── 9) RPC: personas de un bloque dentro de la campaña ───────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_evento_personas(
  p_evento_id uuid, p_proceso_codigos text[]
)
 RETURNS TABLE (
   registro_id uuid, persona_id uuid, nombre_completo text,
   fecha_nacimiento date, telefono text,
   fecha date, fecha_creacion timestamptz,
   invitado_por text, red_nombre text, lider_cdp text, iglesia_origen text
 )
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v_iglesia_id uuid;
BEGIN
  SELECT c.iglesia_id INTO v_iglesia_id FROM campana_afirmacion c WHERE c.id = p_evento_id AND c.fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_INEXISTENTE: la campaña no existe' USING ERRCODE = 'P0001';
  END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al módulo de Afirmación en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  SELECT sub.registro_id, sub.persona_id, sub.nombre_completo, sub.fecha_nacimiento,
         sub.telefono, sub.fecha, sub.fecha_creacion, sub.invitado_por, sub.red_nombre,
         sub.lider_cdp, sub.iglesia_origen
  FROM (
    SELECT DISTINCT ON (p.id)
           pp.id AS registro_id, p.id AS persona_id,
           fn_nombre_completo(p)::text AS nombre_completo,
           p.fecha_nacimiento,
           tel.numero::text AS telefono,
           pp.fecha, pp.fecha_creacion,
           COALESCE((SELECT fn_nombre_completo(ip) FROM persona ip WHERE ip.id = ll.invitado_por_id), ll.invitado_por_txt)::text AS invitado_por,
           r.nombre::text AS red_nombre,
           (SELECT fn_nombre_completo(lp)
              FROM casa_de_paz_cargo cc
              JOIN cargo cg ON cg.id = cc.cargo_id AND cg.codigo = 'LIDER_CDP'
              JOIN persona lp ON lp.id = cc.persona_id AND lp.fecha_eliminacion IS NULL
             WHERE cc.casa_de_paz_id = cdp.id AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
             LIMIT 1)::text AS lider_cdp,
           io.nombre::text AS iglesia_origen
    FROM persona_proceso_afirmacion pp
    JOIN persona p ON p.id = pp.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia io ON io.id = pp.iglesia_id
    LEFT JOIN casa_de_paz_membresia cm ON cm.persona_id = p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
    LEFT JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
    LEFT JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = cdp.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
    LEFT JOIN red r ON r.id = cdr.red_id
    LEFT JOIN telefono_asignacion ta ON ta.persona_id = p.id AND ta.es_principal AND ta.activo AND ta.fecha_eliminacion IS NULL
    LEFT JOIN telefono tel ON tel.id = ta.telefono_id
    LEFT JOIN LATERAL (
      SELECT pl.invitado_por_id, pl.invitado_por_txt
      FROM persona_llegada pl
      WHERE pl.persona_id = p.id AND pl.fecha_eliminacion IS NULL
      ORDER BY pl.fecha_ingreso DESC NULLS LAST
      LIMIT 1
    ) ll ON true
    WHERE pp.campana_id = p_evento_id AND pp.proceso_codigo::text = ANY(p_proceso_codigos) AND pp.fecha_eliminacion IS NULL
    ORDER BY p.id, pp.fecha_creacion DESC
  ) sub
  ORDER BY sub.fecha_creacion ASC;
END;
$function$;

-- ── 10) RPC: editar campaña ──────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_editar_evento(
  p_evento_id uuid, p_titulo text, p_fecha_inicio date, p_fecha_fin date,
  p_descripcion text, p_actividades text[]
)
 RETURNS void
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v_iglesia_id uuid;
BEGIN
  SELECT c.iglesia_id INTO v_iglesia_id FROM campana_afirmacion c WHERE c.id = p_evento_id AND c.fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_INEXISTENTE: la campaña no existe' USING ERRCODE = 'P0001';
  END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al módulo de Afirmación en esta iglesia' USING ERRCODE = 'P0001';
  END IF;
  IF coalesce(btrim(p_titulo),'') = '' THEN
    RAISE EXCEPTION 'CAMPANA_SIN_TITULO: la campaña necesita un título' USING ERRCODE = 'P0001';
  END IF;
  IF p_fecha_inicio IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_SIN_FECHA: la campaña necesita una fecha de inicio' USING ERRCODE = 'P0001';
  END IF;
  IF p_fecha_fin IS NOT NULL AND p_fecha_fin < p_fecha_inicio THEN
    RAISE EXCEPTION 'CAMPANA_FECHA_INVALIDA: la fecha de fin no puede ser anterior a la de inicio' USING ERRCODE = 'P0001';
  END IF;
  IF p_actividades IS NULL OR array_length(p_actividades, 1) IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_SIN_ACTIVIDADES: marcá al menos una actividad' USING ERRCODE = 'P0001';
  END IF;

  UPDATE campana_afirmacion
     SET titulo = btrim(p_titulo),
         descripcion = NULLIF(btrim(p_descripcion),''),
         fecha_inicio = p_fecha_inicio,
         fecha_fin = p_fecha_fin,
         actividades = p_actividades,
         fecha_actualizacion = now(),
         actualizado_por = auth.uid()
   WHERE id = p_evento_id;
END;
$function$;

-- ── 11) RPC: historial del proceso (filtro por campaña) ──────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_historial_proceso(
  p_iglesia_id uuid,
  p_proceso_codigo proceso_afirmacion_codigo_enum,
  p_registrado_por uuid DEFAULT NULL,
  p_evento_id uuid DEFAULT NULL
)
 RETURNS TABLE(
   id uuid, persona_id uuid, nombre_completo text, fecha_nacimiento date,
   fecha date, fecha_creacion timestamp with time zone,
   registrado_por uuid, registrado_por_nombre text,
   invitado_por text, red_nombre text
 )
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT fn_puede_gestionar_afirmacion(p_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO' USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  SELECT r.id, r.persona_id, fn_nombre_completo(p)::text, p.fecha_nacimiento,
         r.fecha, r.fecha_creacion,
         r.creado_por, coalesce(fn_nombre_completo(pr), split_part(au.email, '@', 1))::text,
         (SELECT COALESCE(fn_nombre_completo(ip), ll.invitado_por_txt)
            FROM persona_llegada ll
            LEFT JOIN persona ip ON ip.id = ll.invitado_por_id AND ip.fecha_eliminacion IS NULL
           WHERE ll.persona_id = p.id AND ll.fecha_eliminacion IS NULL
           ORDER BY ll.fecha_ingreso DESC NULLS LAST
           LIMIT 1)::text,
         (SELECT red.nombre
            FROM casa_de_paz_membresia cm
            JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
            JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = cdp.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
            JOIN red ON red.id = cdr.red_id
           WHERE cm.persona_id = p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
           LIMIT 1)::text
  FROM persona_proceso_afirmacion r
  JOIN persona p ON p.id = r.persona_id
  LEFT JOIN persona pr ON pr.usuario_id = r.creado_por AND pr.fecha_eliminacion IS NULL
  LEFT JOIN auth.users au ON au.id = r.creado_por
  WHERE r.iglesia_id = p_iglesia_id AND r.proceso_codigo = p_proceso_codigo AND r.fecha_eliminacion IS NULL
    AND (p_registrado_por IS NULL OR r.creado_por = p_registrado_por)
    AND (p_evento_id IS NULL OR r.campana_id = p_evento_id)
  ORDER BY r.fecha_creacion DESC;
END;
$function$;

-- ── 12) RPC: registrar proceso (Altar/Bautismo/RSIL) en una campaña ──────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_registrar_proceso(
  p_persona_id uuid, p_proceso_codigo proceso_afirmacion_codigo_enum, p_fecha date,
  p_evento_id uuid DEFAULT NULL
)
 RETURNS uuid
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_id UUID;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM persona WHERE id = p_persona_id AND fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'PERSONA_INEXISTENTE: la persona no existe' USING ERRCODE = 'P0001';
  END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene permiso para registrar este proceso' USING ERRCODE = 'P0001';
  END IF;
  IF p_fecha IS NULL OR p_fecha > CURRENT_DATE THEN
    RAISE EXCEPTION 'FECHA_INVALIDA: la fecha no puede estar vacia ni ser futura' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona_proceso_afirmacion (persona_id, iglesia_id, proceso_codigo, fecha, campana_id)
  VALUES (p_persona_id, v_iglesia_id, p_proceso_codigo, p_fecha, p_evento_id)
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$function$;

-- ── 13) RPC: registrar membresía de nuevos en una campaña ────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_registrar_membresia_nuevos(
  p_persona_id uuid, p_iglesia_id uuid, p_evento_id uuid DEFAULT NULL
)
 RETURNS uuid
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_id uuid;
BEGIN
  IF NOT fn_puede_gestionar_afirmacion(p_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al modulo de Afirmacion en esta iglesia'
      USING ERRCODE = 'P0001';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM persona WHERE id = p_persona_id AND iglesia_id = p_iglesia_id
                 AND fecha_eliminacion IS NULL) THEN
    RAISE EXCEPTION 'MEMBRESIA_PERSONA_INVALIDA: la persona no existe en esta iglesia'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT id INTO v_id
  FROM persona_proceso_afirmacion
  WHERE persona_id = p_persona_id AND proceso_codigo = 'MEMBRESIA_NUEVOS'
    AND fecha_eliminacion IS NULL
  LIMIT 1;

  IF v_id IS NULL THEN
    INSERT INTO persona_proceso_afirmacion (persona_id, iglesia_id, proceso_codigo, fecha, campana_id)
    VALUES (p_persona_id, p_iglesia_id, 'MEMBRESIA_NUEVOS', CURRENT_DATE, p_evento_id)
    RETURNING id INTO v_id;
  ELSE
    UPDATE persona_proceso_afirmacion
    SET fecha_actualizacion = now(), actualizado_por = auth.uid(),
        campana_id = COALESCE(p_evento_id, campana_id)
    WHERE id = v_id;
  END IF;

  RETURN v_id;
END;
$function$;

-- ── 14) Permisos ─────────────────────────────────────────────────────────────
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_crear_evento(uuid, text, date, date, text, text[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_listar_eventos(uuid, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_evento_detalle(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_evento_colaboradores(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_evento_personas(uuid, text[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_editar_evento(uuid, text, date, date, text, text[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_historial_proceso(uuid, proceso_afirmacion_codigo_enum, uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_registrar_proceso(uuid, proceso_afirmacion_codigo_enum, date, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_afirmacion_registrar_membresia_nuevos(uuid, uuid, uuid) TO authenticated;
