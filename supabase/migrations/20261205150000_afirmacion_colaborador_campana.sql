-- Afirmación -- Colaboradores temporales asignados a una campaña (2026-12-05)
--
-- Pedido del owner: al generar el código de colaborador, el líder de
-- Afirmación elige la campaña. Todo el que canjee ese código queda trabajando
-- en esa campaña (campaña fija): sus registros se taguean con esa campaña y
-- no puede cambiarla desde el selector. El código sigue siendo temporal y con
-- duración definida; la campaña es solo el contexto de trabajo.
--
-- Sin cambios de RLS: colaborador_codigo / colaborador_sesion siguen sin
-- policies y todo pasa por RPC SECURITY DEFINER, igual que KAN-405.

-- ── 1) Columnas de campaña ───────────────────────────────────────────────────
ALTER TABLE public.colaborador_codigo
  ADD COLUMN IF NOT EXISTS campana_id UUID REFERENCES public.campana_afirmacion(id);

ALTER TABLE public.colaborador_sesion
  ADD COLUMN IF NOT EXISTS campana_id UUID REFERENCES public.campana_afirmacion(id);

CREATE INDEX IF NOT EXISTS idx_colaborador_sesion_campana
  ON public.colaborador_sesion (campana_id)
  WHERE campana_id IS NOT NULL;

-- ── 2) Generar código: ahora recibe la campaña (opcional) ────────────────────
-- Se reemplaza la firma vieja (3 args) por la nueva (4 args con default) para
-- no dejar dos overloads ambiguos.
DROP FUNCTION IF EXISTS public.fn_generar_codigo_colaborador(uuid, varchar, int);

CREATE OR REPLACE FUNCTION public.fn_generar_codigo_colaborador(
  p_iglesia_id uuid,
  p_departamento_codigo varchar,
  p_duracion_minutos int,
  p_campana_id uuid DEFAULT NULL
)
RETURNS colaborador_codigo
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_alfabeto TEXT := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_codigo   VARCHAR;
  v_intento  INT := 0;
  v_fila     colaborador_codigo;
BEGIN
  IF NOT fn_puede_gestionar_colaboradores_en(p_iglesia_id, p_departamento_codigo) THEN
    RAISE EXCEPTION 'COLABORADOR_SIN_PERMISO: no tiene permiso para generar codigos en esta iglesia'
      USING ERRCODE = 'P0001';
  END IF;

  IF p_duracion_minutos IS NULL OR p_duracion_minutos <= 0 THEN
    RAISE EXCEPTION 'COLABORADOR_DURACION_INVALIDA: la duracion debe ser mayor a 0'
      USING ERRCODE = 'P0001';
  END IF;

  IF p_campana_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM campana_afirmacion c
    WHERE c.id = p_campana_id
      AND c.iglesia_id = p_iglesia_id
      AND c.fecha_eliminacion IS NULL
  ) THEN
    RAISE EXCEPTION 'CAMPANA_INVALIDA: la campaña no existe en esta iglesia'
      USING ERRCODE = 'P0001';
  END IF;

  LOOP
    v_codigo := '';
    FOR i IN 1..6 LOOP
      v_codigo := v_codigo || substr(v_alfabeto, 1 + floor(random() * length(v_alfabeto))::int, 1);
    END LOOP;
    BEGIN
      INSERT INTO colaborador_codigo (iglesia_id, departamento_codigo, codigo, duracion_minutos, campana_id, creado_por)
      VALUES (p_iglesia_id, p_departamento_codigo, v_codigo, p_duracion_minutos, p_campana_id, auth.uid())
      RETURNING * INTO v_fila;
      RETURN v_fila;
    EXCEPTION WHEN unique_violation THEN
      v_intento := v_intento + 1;
      IF v_intento > 10 THEN
        RAISE EXCEPTION 'COLABORADOR_NO_SE_PUDO_GENERAR: reintentar';
      END IF;
    END;
  END LOOP;
END;
$$;

GRANT EXECUTE ON FUNCTION public.fn_generar_codigo_colaborador(uuid, varchar, int, uuid) TO authenticated;

-- ── 3) Canjear código: la sesión hereda la campaña del código ────────────────
CREATE OR REPLACE FUNCTION public.fn_redimir_codigo_colaborador(p_codigo VARCHAR)
RETURNS colaborador_sesion
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_cod    colaborador_codigo;
  v_sesion colaborador_sesion;
BEGIN
  SELECT * INTO v_cod FROM colaborador_codigo
  WHERE codigo = upper(trim(p_codigo)) AND activo = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'COLABORADOR_CODIGO_INVALIDO: el codigo no existe o fue revocado'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT * INTO v_sesion FROM colaborador_sesion
  WHERE usuario_id = auth.uid()
    AND iglesia_id = v_cod.iglesia_id
    AND departamento_codigo = v_cod.departamento_codigo
    AND estado IN ('ACTIVO', 'PAUSADO');

  IF FOUND THEN
    UPDATE colaborador_sesion
    SET estado = 'ACTIVO',
        fecha_fin = now() + (v_cod.duracion_minutos || ' minutes')::interval,
        campana_id = v_cod.campana_id
    WHERE id = v_sesion.id
    RETURNING * INTO v_sesion;
    RETURN v_sesion;
  END IF;

  INSERT INTO colaborador_sesion (
    colaborador_codigo_id, usuario_id, persona_id, iglesia_id, departamento_codigo,
    fecha_fin, campana_id
  )
  VALUES (
    v_cod.id, auth.uid(), fn_mi_persona_id(), v_cod.iglesia_id, v_cod.departamento_codigo,
    now() + (v_cod.duracion_minutos || ' minutes')::interval, v_cod.campana_id
  )
  RETURNING * INTO v_sesion;

  RETURN v_sesion;
END;
$$;

GRANT EXECUTE ON FUNCTION public.fn_redimir_codigo_colaborador(varchar) TO authenticated;

-- ── 4) Mi colaboración activa: devuelve la campaña fija ──────────────────────
DROP FUNCTION IF EXISTS public.fn_mi_colaboracion_activa();

CREATE OR REPLACE FUNCTION public.fn_mi_colaboracion_activa()
RETURNS TABLE (
  id UUID, iglesia_id UUID, iglesia_nombre VARCHAR, departamento_codigo VARCHAR,
  fecha_inicio TIMESTAMPTZ, fecha_fin TIMESTAMPTZ, estado colaborador_estado_enum,
  campana_id UUID, campana_titulo VARCHAR
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT cs.id, cs.iglesia_id, i.nombre, cs.departamento_codigo, cs.fecha_inicio, cs.fecha_fin, cs.estado,
         cs.campana_id, c.titulo
  FROM colaborador_sesion cs
  JOIN iglesia i ON i.id = cs.iglesia_id
  LEFT JOIN campana_afirmacion c ON c.id = cs.campana_id AND c.fecha_eliminacion IS NULL
  WHERE cs.usuario_id = auth.uid()
    AND cs.estado IN ('ACTIVO', 'PAUSADO')
    AND cs.fecha_fin > now()
  ORDER BY cs.fecha_inicio DESC
  LIMIT 1;
$$;

GRANT EXECUTE ON FUNCTION public.fn_mi_colaboracion_activa() TO authenticated;

-- ── 5) Listado del líder: muestra la campaña de cada colaborador ─────────────
DROP FUNCTION IF EXISTS public.fn_listar_colaboradores(uuid, varchar);

CREATE OR REPLACE FUNCTION public.fn_listar_colaboradores(p_iglesia_id UUID, p_departamento_codigo VARCHAR)
RETURNS TABLE (
  id UUID, persona_nombre TEXT, usuario_id UUID, fecha_inicio TIMESTAMPTZ, fecha_fin TIMESTAMPTZ,
  estado colaborador_estado_enum, estado_calculado TEXT, codigo VARCHAR, personas_cargadas BIGINT,
  campana_id UUID, campana_titulo VARCHAR
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF NOT fn_puede_gestionar_colaboradores_en(p_iglesia_id, p_departamento_codigo) THEN
    RAISE EXCEPTION 'COLABORADOR_SIN_PERMISO: no tiene acceso a gestionar colaboradores en esta iglesia'
      USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  SELECT
    cs.id,
    COALESCE(fn_nombre_completo(p), '(sin persona)'),
    cs.usuario_id,
    cs.fecha_inicio,
    cs.fecha_fin,
    cs.estado,
    CASE
      WHEN cs.estado = 'FINALIZADO' THEN 'FINALIZADO'
      WHEN cs.estado = 'PAUSADO' THEN 'PAUSADO'
      WHEN cs.fecha_fin <= now() THEN 'VENCIDO'
      ELSE 'ACTIVO'
    END,
    cc.codigo,
    (SELECT count(*) FROM persona per
     WHERE per.creado_por = cs.usuario_id AND per.iglesia_id = cs.iglesia_id
       AND per.fecha_creacion >= cs.fecha_inicio
       AND per.fecha_creacion <= COALESCE(cs.fecha_finalizado, cs.fecha_fin)),
    cs.campana_id,
    c.titulo
  FROM colaborador_sesion cs
  JOIN colaborador_codigo cc ON cc.id = cs.colaborador_codigo_id
  LEFT JOIN persona p ON p.id = cs.persona_id
  LEFT JOIN campana_afirmacion c ON c.id = cs.campana_id AND c.fecha_eliminacion IS NULL
  WHERE cs.iglesia_id = p_iglesia_id AND cs.departamento_codigo = p_departamento_codigo
  ORDER BY cs.fecha_inicio DESC;
END;
$$;

GRANT EXECUTE ON FUNCTION public.fn_listar_colaboradores(uuid, varchar) TO authenticated;

-- ── 6) Helper: campaña fija del colaborador activo para esta iglesia ─────────
-- Devuelve NULL si el usuario no es colaborador activo o si su código no tenía
-- campaña (comportamiento de siempre: elige la campaña desde el selector).
CREATE OR REPLACE FUNCTION public.fn_colaborador_campana_fija(p_iglesia_id uuid)
RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT cs.campana_id
  FROM colaborador_sesion cs
  JOIN campana_afirmacion c ON c.id = cs.campana_id AND c.fecha_eliminacion IS NULL
  WHERE cs.usuario_id = auth.uid()
    AND cs.departamento_codigo = 'AFIRMACION'
    AND cs.estado = 'ACTIVO'
    AND cs.fecha_fin > now()
    AND cs.campana_id IS NOT NULL
    AND (cs.iglesia_id = p_iglesia_id OR fn_son_madre_satelite_vigente(cs.iglesia_id, p_iglesia_id))
  ORDER BY cs.fecha_inicio DESC
  LIMIT 1;
$$;

GRANT EXECUTE ON FUNCTION public.fn_colaborador_campana_fija(uuid) TO authenticated;

-- ── 7) Registrar proceso: si hay campaña fija, manda esa ─────────────────────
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
  v_campana_id UUID;
  v_campana_fija UUID;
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

  -- Campaña fija del colaborador temporal: no se puede elegir otra.
  v_campana_fija := fn_colaborador_campana_fija(v_iglesia_id);
  v_campana_id := COALESCE(v_campana_fija, p_evento_id);

  IF v_campana_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM campana_afirmacion c
    WHERE c.id = v_campana_id
      AND c.fecha_eliminacion IS NULL
      AND (c.iglesia_id = v_iglesia_id OR fn_son_madre_satelite_vigente(c.iglesia_id, v_iglesia_id))
  ) THEN
    RAISE EXCEPTION 'CAMPANA_INVALIDA: la campaña no existe en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona_proceso_afirmacion (persona_id, iglesia_id, proceso_codigo, fecha, campana_id)
  VALUES (p_persona_id, v_iglesia_id, p_proceso_codigo, p_fecha, v_campana_id)
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$function$;

GRANT EXECUTE ON FUNCTION public.fn_afirmacion_registrar_proceso(uuid, proceso_afirmacion_codigo_enum, date, uuid) TO authenticated;

-- ── 8) Registrar membresía de nuevos: misma campaña fija ─────────────────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_registrar_membresia_nuevos(
  p_persona_id uuid, p_iglesia_id uuid, p_evento_id uuid DEFAULT NULL
)
 RETURNS uuid
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_id uuid;
  v_campana_id uuid;
  v_campana_fija uuid;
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

  v_campana_fija := fn_colaborador_campana_fija(p_iglesia_id);
  v_campana_id := COALESCE(v_campana_fija, p_evento_id);

  IF v_campana_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM campana_afirmacion c
    WHERE c.id = v_campana_id
      AND c.fecha_eliminacion IS NULL
      AND (c.iglesia_id = p_iglesia_id OR fn_son_madre_satelite_vigente(c.iglesia_id, p_iglesia_id))
  ) THEN
    RAISE EXCEPTION 'CAMPANA_INVALIDA: la campaña no existe en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  SELECT id INTO v_id
  FROM persona_proceso_afirmacion
  WHERE persona_id = p_persona_id AND proceso_codigo = 'MEMBRESIA_NUEVOS'
    AND fecha_eliminacion IS NULL
  LIMIT 1;

  IF v_id IS NULL THEN
    INSERT INTO persona_proceso_afirmacion (persona_id, iglesia_id, proceso_codigo, fecha, campana_id)
    VALUES (p_persona_id, p_iglesia_id, 'MEMBRESIA_NUEVOS', CURRENT_DATE, v_campana_id)
    RETURNING id INTO v_id;
  ELSE
    UPDATE persona_proceso_afirmacion
    SET fecha_actualizacion = now(), actualizado_por = auth.uid(),
        campana_id = COALESCE(v_campana_id, campana_id)
    WHERE id = v_id;
  END IF;

  RETURN v_id;
END;
$function$;

GRANT EXECUTE ON FUNCTION public.fn_afirmacion_registrar_membresia_nuevos(uuid, uuid, uuid) TO authenticated;

-- ── 9) Historial: el colaborador con campaña fija ve solo esa campaña ────────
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
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $function$
DECLARE
  v_campana_fija uuid;
  v_evento_id uuid;
BEGIN
  IF NOT fn_puede_gestionar_afirmacion(p_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO' USING ERRCODE = 'P0001';
  END IF;

  v_campana_fija := fn_colaborador_campana_fija(p_iglesia_id);
  v_evento_id := COALESCE(v_campana_fija, p_evento_id);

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
    AND (v_evento_id IS NULL OR r.campana_id = v_evento_id)
  ORDER BY r.fecha_creacion DESC;
END;
$function$;

GRANT EXECUTE ON FUNCTION public.fn_afirmacion_historial_proceso(uuid, proceso_afirmacion_codigo_enum, uuid, uuid) TO authenticated;

-- ── 10) Equipo asignado a la campaña (para el detalle de la campaña) ─────────
CREATE OR REPLACE FUNCTION public.fn_afirmacion_campana_equipo(p_evento_id uuid)
RETURNS TABLE (
  sesion_id uuid, persona_id uuid, nombre_completo text, estado text,
  fecha_inicio timestamptz, fecha_fin timestamptz, cantidad bigint
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $function$
DECLARE v_iglesia_id uuid;
BEGIN
  SELECT c.iglesia_id INTO v_iglesia_id
  FROM campana_afirmacion c
  WHERE c.id = p_evento_id AND c.fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'CAMPANA_INEXISTENTE: la campaña no existe' USING ERRCODE = 'P0001';
  END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al módulo de Afirmación en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  WITH ultima AS (
    -- Una fila por persona: si canjeó más de un código para la misma campaña,
    -- queda la sesión más reciente.
    SELECT DISTINCT ON (COALESCE(cs.persona_id, cs.usuario_id)) cs.*
    FROM colaborador_sesion cs
    WHERE cs.campana_id = p_evento_id
    ORDER BY COALESCE(cs.persona_id, cs.usuario_id), cs.fecha_inicio DESC
  )
  SELECT u.id, p.id, COALESCE(fn_nombre_completo(p), '(sin persona)')::text,
         CASE
           WHEN u.estado = 'FINALIZADO' THEN 'FINALIZADO'
           WHEN u.estado = 'PAUSADO' THEN 'PAUSADO'
           WHEN u.fecha_fin <= now() THEN 'VENCIDO'
           ELSE 'ACTIVO'
         END::text,
         u.fecha_inicio, u.fecha_fin,
         (SELECT count(*) FROM persona_proceso_afirmacion pp
           WHERE pp.campana_id = p_evento_id AND pp.creado_por = u.usuario_id
             AND pp.fecha_eliminacion IS NULL)
  FROM ultima u
  LEFT JOIN persona p ON p.id = u.persona_id
  ORDER BY (CASE WHEN u.estado = 'ACTIVO' AND u.fecha_fin > now() THEN 0 ELSE 1 END),
           COALESCE(fn_nombre_completo(p), '(sin persona)');
END;
$function$;

GRANT EXECUTE ON FUNCTION public.fn_afirmacion_campana_equipo(uuid) TO authenticated;
