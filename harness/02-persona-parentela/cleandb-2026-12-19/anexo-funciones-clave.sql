-- VisionHub / CleanDB — anexo de funciones clave (definición vigente en producción)
-- Supabase mkgdeunylrmuogrfmdnq, 2026-12-19. Librería pg_get_functiondef.

-- ===== private.fn_cuenta_apoyo_sin_cargo() =====
CREATE OR REPLACE FUNCTION private.fn_cuenta_apoyo_sin_cargo()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 SELECT (select auth.uid()) IS NOT NULL
 AND EXISTS (
   SELECT 1 FROM private.cuenta_apoyo a
   JOIN public.persona p ON p.id=a.persona_id
   WHERE p.usuario_id=(select auth.uid()) AND p.fecha_eliminacion IS NULL
 )
 AND NOT EXISTS (SELECT 1 FROM public.usuario_rol u
   WHERE u.usuario_id=(select auth.uid()) AND u.fecha_eliminacion IS NULL)
 AND NOT EXISTS (
   SELECT 1 FROM public.persona p
   WHERE p.usuario_id=(select auth.uid()) AND p.fecha_eliminacion IS NULL
   AND (
     EXISTS (SELECT 1 FROM public.iglesia i WHERE i.fecha_eliminacion IS NULL
       AND (i.pastor_id=p.id OR i.supervisor_id=p.id))
     OR EXISTS (SELECT 1 FROM public.persona_cargo x WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL)
     OR EXISTS (SELECT 1 FROM public.departamento_cargo x JOIN public.cargo c ON c.id=x.cargo_id
       WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL AND c.codigo='LIDER_DEPARTAMENTO')
     OR EXISTS (SELECT 1 FROM public.red_cargo x JOIN public.cargo c ON c.id=x.cargo_id
       WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL AND c.codigo IN ('LIDER_RED','SUBLIDER_RED'))
     OR EXISTS (SELECT 1 FROM public.casa_de_paz_cargo x JOIN public.cargo c ON c.id=x.cargo_id
       WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL AND c.codigo IN ('LIDER_CDP','SUBLIDER_CDP'))
   )
 );
$function$


-- ===== private.fn_puede_administrar_sede_grupo(p_sede uuid) =====
CREATE OR REPLACE FUNCTION private.fn_puede_administrar_sede_grupo(p_sede uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT coalesce(auth.uid() IS NOT NULL AND raiz IS NOT NULL AND (
    public.fn_es_super_admin() OR public.fn_es_pastor_en(p_sede) OR public.fn_es_operativo_en(p_sede)
    OR public.fn_es_pastor_en(raiz) OR public.fn_es_operativo_en(raiz)),false)
  FROM (SELECT private.fn_grupo_administrativo_vigente(p_sede) raiz) g;
$function$


-- ===== public.fn_aceptar_invitacion_lider(p_primer_nombre text, p_segundo_nombre text, p_primer_apellido text, p_segundo_apellido text, p_sexo text) =====
CREATE OR REPLACE FUNCTION public.fn_aceptar_invitacion_lider(p_primer_nombre text, p_segundo_nombre text, p_primer_apellido text, p_segundo_apellido text, p_sexo text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_inv invitacion_lider;
  v_persona_id UUID;
  v_cargo_codigo TEXT;
BEGIN
  IF EXISTS (SELECT 1 FROM persona WHERE usuario_id = auth.uid() AND fecha_eliminacion IS NULL) THEN
    RETURN;
  END IF;

  SELECT * INTO v_inv FROM invitacion_lider
  WHERE usuario_id = auth.uid() AND estado = 'PENDIENTE' AND fecha_eliminacion IS NULL
    AND rol IS NOT NULL
  ORDER BY fecha_creacion DESC LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MEMBRESIA_SIN_INVITACION_PENDIENTE: no hay una invitacion pendiente para aceptar' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona (iglesia_id, usuario_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido, sexo, membresia_completada)
  VALUES (v_inv.iglesia_id, auth.uid(), p_primer_nombre, p_segundo_nombre, p_primer_apellido, p_segundo_apellido, p_sexo::sexo_enum, false)
  RETURNING id INTO v_persona_id;

  IF v_inv.rol = 'LIDER_RED' THEN
    SELECT codigo INTO v_cargo_codigo FROM cargo WHERE id = v_inv.cargo_id;

    IF v_cargo_codigo = 'SUBLIDER_RED' THEN
      INSERT INTO red_cargo (iglesia_id, red_id, persona_id, cargo_id, fecha_inicio)
      VALUES (v_inv.iglesia_id, v_inv.red_id, v_persona_id, v_inv.cargo_id, CURRENT_DATE);
    ELSE
      UPDATE red_cargo SET fecha_fin = CURRENT_DATE
      WHERE red_id = v_inv.red_id AND cargo_id = v_inv.cargo_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
      INSERT INTO red_cargo (iglesia_id, red_id, persona_id, cargo_id, fecha_inicio)
      VALUES (v_inv.iglesia_id, v_inv.red_id, v_persona_id, v_inv.cargo_id, CURRENT_DATE);
    END IF;

  ELSIF v_inv.rol = 'LIDER_CDP' THEN
    UPDATE casa_de_paz_cargo SET fecha_fin = CURRENT_DATE
    WHERE casa_de_paz_id = v_inv.casa_de_paz_id AND cargo_id = v_inv.cargo_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
    INSERT INTO casa_de_paz_cargo (iglesia_id, casa_de_paz_id, persona_id, cargo_id, fecha_inicio)
    VALUES (v_inv.iglesia_id, v_inv.casa_de_paz_id, v_persona_id, v_inv.cargo_id, CURRENT_DATE);
    PERFORM private.fn_asegurar_membresia_cdp_por_cargo(v_persona_id, v_inv.iglesia_id, v_inv.casa_de_paz_id);

  ELSIF v_inv.rol = 'SUBLIDER_CDP' THEN
    INSERT INTO casa_de_paz_cargo (iglesia_id, casa_de_paz_id, persona_id, cargo_id, fecha_inicio)
    VALUES (v_inv.iglesia_id, v_inv.casa_de_paz_id, v_persona_id, v_inv.cargo_id, CURRENT_DATE);
    PERFORM private.fn_asegurar_membresia_cdp_por_cargo(v_persona_id, v_inv.iglesia_id, v_inv.casa_de_paz_id);
  END IF;

  UPDATE invitacion_lider SET estado = 'COMPLETADA', fecha_completada = now() WHERE id = v_inv.id;

  PERFORM fn_resolver_invitaciones_pendientes_extra(v_persona_id);
END;
$function$


-- ===== public.fn_afirmacion_registrar_proceso(p_persona_id uuid, p_proceso_codigo proceso_afirmacion_codigo_enum, p_fecha date, p_evento_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_afirmacion_registrar_proceso(p_persona_id uuid, p_proceso_codigo proceso_afirmacion_codigo_enum, p_fecha date, p_evento_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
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

  -- Regla SSVA: altar de Afirmación define estado de iglesia.
  IF p_proceso_codigo = 'ALTAR' THEN
    PERFORM fn_aplicar_estado_altar(p_persona_id, v_iglesia_id, 'AFIRMACION', p_fecha);
  END IF;

  RETURN v_id;
END;
$function$


-- ===== public.fn_aplicar_estado_altar(p_persona_id uuid, p_iglesia_id uuid, p_contexto text, p_fecha date) =====
CREATE OR REPLACE FUNCTION public.fn_aplicar_estado_altar(p_persona_id uuid, p_iglesia_id uuid, p_contexto text, p_fecha date DEFAULT CURRENT_DATE)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actual_sigla text;
  v_tuvo_nc boolean;
  v_destino text;
BEGIN
  IF p_persona_id IS NULL OR p_iglesia_id IS NULL THEN
    RETURN;
  END IF;

  SELECT e.sigla INTO v_actual_sigla
  FROM persona_estado pe
  JOIN estado e ON e.id = pe.estado_id
  WHERE pe.persona_id = p_persona_id
    AND pe.fecha_fin IS NULL
    AND pe.fecha_eliminacion IS NULL
  ORDER BY pe.fecha_inicio DESC
  LIMIT 1;

  -- ¿Tuvo alguna vez NC/NC_CDP? (historial, cuenta una sola vez como antecedente)
  SELECT EXISTS (
    SELECT 1
    FROM persona_estado pe
    JOIN estado e ON e.id = pe.estado_id
    WHERE pe.persona_id = p_persona_id
      AND pe.fecha_eliminacion IS NULL
      AND e.sigla IN ('NC', 'NC_CDP')
  ) INTO v_tuvo_nc;

  IF upper(coalesce(p_contexto, '')) = 'AFIRMACION' THEN
    -- Altar Afirmación (iglesia): manda sobre CdP.
    IF v_actual_sigla IN ('NC', 'NC_CDP', 'RE_CDP') OR (v_tuvo_nc AND v_actual_sigla IS DISTINCT FROM 'RE') THEN
      -- Ya fue NC/NC_CDP antes (o está en RE_CDP) => RE.
      -- Pero si nunca tuvo NC/NC_CDP y solo es SIM/sin estado, cae a NC.
      IF v_tuvo_nc OR v_actual_sigla = 'RE_CDP' THEN
        v_destino := 'RE';
      ELSE
        v_destino := 'NC';
      END IF;
    ELSIF v_actual_sigla IS NULL OR v_actual_sigla = 'SIM' THEN
      v_destino := 'NC';
    ELSE
      -- CRE/RE/DA/DI: no forzar cambio por altar.
      RETURN;
    END IF;

    -- Caso especial: ya era RE, no degradar.
    IF v_actual_sigla = 'RE' THEN
      RETURN;
    END IF;

  ELSIF upper(coalesce(p_contexto, '')) = 'CDP' THEN
    -- Altar Casa de Paz (reporte): solo contexto CdP.
    IF v_actual_sigla IS NULL OR v_actual_sigla = 'SIM' THEN
      v_destino := 'NC_CDP';
    ELSIF v_actual_sigla IN ('NC', 'NC_CDP') THEN
      v_destino := 'RE_CDP';
    ELSIF v_actual_sigla = 'RE_CDP' THEN
      -- Ya reconciliado en CdP; la asistencia posterior lo llevará a CRE.
      RETURN;
    ELSE
      -- RE/CRE/DA/DI (nivel iglesia) no se pisan por altar CdP.
      RETURN;
    END IF;
  ELSE
    RETURN;
  END IF;

  PERFORM fn_transicionar_estado(p_persona_id, v_destino, p_fecha, 'Altar ' || upper(p_contexto), false);
END;
$function$


-- ===== public.fn_auditoria() =====
CREATE OR REPLACE FUNCTION public.fn_auditoria()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.fecha_creacion := now();
    NEW.creado_por := auth.uid();
    NEW.fecha_actualizacion := NULL;
    NEW.actualizado_por := NULL;
    RETURN NEW;
  END IF;

  IF TG_OP = 'UPDATE' THEN
    NEW.fecha_creacion := OLD.fecha_creacion;
    NEW.creado_por := OLD.creado_por;
    NEW.fecha_actualizacion := now();
    NEW.actualizado_por := auth.uid();

    IF NEW.fecha_eliminacion IS NOT NULL AND OLD.fecha_eliminacion IS NULL THEN
      NEW.fecha_eliminacion := now();
      NEW.eliminado_por := auth.uid();
    ELSIF NEW.fecha_eliminacion IS NULL AND OLD.fecha_eliminacion IS NOT NULL THEN
      NEW.eliminado_por := NULL;
    ELSE
      NEW.fecha_eliminacion := OLD.fecha_eliminacion;
      NEW.eliminado_por := OLD.eliminado_por;
    END IF;

    RETURN NEW;
  END IF;

  RETURN NEW;
END;
$function$


-- ===== public.fn_bloquear_delete() =====
CREATE OR REPLACE FUNCTION public.fn_bloquear_delete()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  RAISE EXCEPTION 'Borrado fisico prohibido en %. Use borrado logico: UPDATE % SET fecha_eliminacion = now()',
    TG_TABLE_NAME, TG_TABLE_NAME
    USING ERRCODE = 'P0001';
END;
$function$


-- ===== public.fn_buscar_personas(p_iglesia_id uuid, p_texto text, p_incluir_ocultas boolean, p_limite integer, p_excluir_semillas boolean, p_pagina integer, p_por_pagina integer, p_permitir_global boolean) =====
CREATE OR REPLACE FUNCTION public.fn_buscar_personas(p_iglesia_id uuid, p_texto text DEFAULT NULL::text, p_incluir_ocultas boolean DEFAULT false, p_limite integer DEFAULT 200, p_excluir_semillas boolean DEFAULT false, p_pagina integer DEFAULT 1, p_por_pagina integer DEFAULT NULL::integer, p_permitir_global boolean DEFAULT true)
 RETURNS TABLE(id uuid, nombre_completo text, sexo sexo_enum, fecha_nacimiento date, edad integer, ci character varying, correo character varying, oculto boolean, estado_sigla character varying, estado_nombre character varying, casa_de_paz_id uuid, casa_de_paz_etiqueta text, red_nombre character varying, telefono_principal character varying, via_registro text, membresia_completada boolean, iglesia_id uuid, iglesia_nombre character varying, total bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_por_pagina INT := COALESCE(p_por_pagina, p_limite);
  v_offset INT := GREATEST(p_pagina - 1, 0) * v_por_pagina;
  v_global BOOLEAN;
BEGIN
  IF p_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'IGLESIA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  v_global := fn_es_super_admin() AND p_permitir_global;

  RETURN QUERY
  SELECT p.id, fn_nombre_completo(p), p.sexo, p.fecha_nacimiento,
         CASE WHEN p.fecha_nacimiento IS NULL THEN NULL
              ELSE EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END,
         p.ci, p.correo, p.oculto,
         e.sigla, e.nombre,
         cdp.id, CASE WHEN cdp.id IS NOT NULL THEN fn_etiqueta_cdp(cdp.id) ELSE NULL END,
         r.nombre,
         tel.numero,
         CASE
           WHEN llegada.motivo_codigo = 'INVITACION_PERSONAL' AND llegada.casa_paz_url_id IS NOT NULL THEN 'URL'
           WHEN llegada.motivo_codigo = 'INVITACION_PERSONAL' AND llegada.casa_paz_url_id IS NULL THEN 'FORMULARIO'
           ELSE NULL
         END,
         p.membresia_completada,
         p.iglesia_id, ig.nombre,
         count(*) OVER()
  FROM persona p
  LEFT JOIN iglesia ig ON ig.id = p.iglesia_id
  LEFT JOIN persona_estado pe ON pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL
  LEFT JOIN estado e ON e.id = pe.estado_id
  LEFT JOIN casa_de_paz_membresia cm ON cm.persona_id = p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
  LEFT JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
  LEFT JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = cdp.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
  LEFT JOIN red r ON r.id = cdr.red_id
  LEFT JOIN telefono_asignacion ta ON ta.persona_id = p.id AND ta.es_principal AND ta.activo AND ta.fecha_eliminacion IS NULL
  LEFT JOIN telefono tel ON tel.id = ta.telefono_id
  LEFT JOIN LATERAL (
    SELECT pl.casa_paz_url_id, ml.codigo AS motivo_codigo
    FROM persona_llegada pl
    JOIN motivo_llegada ml ON ml.id = pl.motivo_llegada_id
    WHERE pl.persona_id = p.id AND pl.fecha_eliminacion IS NULL
    ORDER BY pl.fecha_creacion DESC
    LIMIT 1
  ) llegada ON true
  WHERE (v_global OR p.iglesia_id = p_iglesia_id)
    AND p.fecha_eliminacion IS NULL
    AND (p_incluir_ocultas OR NOT p.oculto)
    AND (
      NOT p_excluir_semillas OR NOT EXISTS (
        SELECT 1 FROM evangelismo ev
        JOIN tipo_evangelismo te ON te.id = ev.tipo_evangelismo_id
        WHERE ev.persona_id = p.id AND te.codigo = 'SEMILLA' AND ev.fecha_eliminacion IS NULL
      )
    )
    AND (
      p_texto IS NULL OR btrim(p_texto) = '' OR
      fn_nombre_completo(p) ILIKE '%' || p_texto || '%' OR
      p.ci ILIKE '%' || p_texto || '%' OR
      p.correo ILIKE '%' || p_texto || '%'
    )
  ORDER BY p.primer_apellido, p.primer_nombre
  LIMIT v_por_pagina OFFSET v_offset;
END;
$function$


-- ===== public.fn_buscar_personas_similares(p_iglesia_id uuid, p_primer_nombre text, p_primer_apellido text, p_segundo_nombre text, p_segundo_apellido text, p_umbral real, p_limite integer) =====
CREATE OR REPLACE FUNCTION public.fn_buscar_personas_similares(p_iglesia_id uuid, p_primer_nombre text, p_primer_apellido text, p_segundo_nombre text DEFAULT NULL::text, p_segundo_apellido text DEFAULT NULL::text, p_umbral real DEFAULT 0.4, p_limite integer DEFAULT 5)
 RETURNS TABLE(id uuid, nombre_completo text, score real, casa_de_paz_id uuid, casa_de_paz_nombre text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_normalizado TEXT := fn_normalizar_texto_similitud(
    concat_ws(' ', p_primer_nombre, p_segundo_nombre, p_primer_apellido, p_segundo_apellido)
  );
BEGIN
  IF p_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'IGLESIA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  IF v_normalizado = '' THEN
    RETURN;
  END IF;

  -- Umbral de similitud a nivel de sesion (solo para esta transaccion,
  -- `is_local = true`) -- necesario para que el operador `%` (que usa el
  -- indice GIN) filtre con el mismo umbral que despues se devuelve como
  -- `score`, en vez de depender del default global de pg_trgm (0.3).
  PERFORM set_config('pg_trgm.similarity_threshold', p_umbral::text, true);

  RETURN QUERY
  SELECT
    p.id,
    fn_nombre_completo(p),
    similarity(fn_normalizar_texto_similitud(fn_nombre_completo(p)), v_normalizado) AS score,
    cdp.id,
    CASE WHEN cdp.id IS NOT NULL THEN fn_etiqueta_cdp(cdp.id) ELSE NULL END
  FROM persona p
  LEFT JOIN casa_de_paz_membresia cm
    ON cm.persona_id = p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
  LEFT JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
  WHERE p.iglesia_id = p_iglesia_id
    AND p.fecha_eliminacion IS NULL
    AND fn_normalizar_texto_similitud(fn_nombre_completo(p)) % v_normalizado
  ORDER BY score DESC
  LIMIT p_limite;
END;
$function$


-- ===== public.fn_buscar_personas_similares(p_iglesia_id uuid, p_primer_nombre text, p_primer_apellido text, p_segundo_nombre text, p_segundo_apellido text, p_umbral real, p_limite integer, p_ci text, p_telefono text, p_sexo sexo_enum) =====
CREATE OR REPLACE FUNCTION public.fn_buscar_personas_similares(p_iglesia_id uuid, p_primer_nombre text, p_primer_apellido text, p_segundo_nombre text DEFAULT NULL::text, p_segundo_apellido text DEFAULT NULL::text, p_umbral real DEFAULT 0.4, p_limite integer DEFAULT 5, p_ci text DEFAULT NULL::text, p_telefono text DEFAULT NULL::text, p_sexo sexo_enum DEFAULT NULL::sexo_enum)
 RETURNS TABLE(id uuid, nombre_completo text, score real, casa_de_paz_id uuid, casa_de_paz_nombre text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_normalizado TEXT := fn_normalizar_texto_similitud(
    concat_ws(' ', p_primer_nombre, p_segundo_nombre, p_primer_apellido, p_segundo_apellido)
  );
  v_ci TEXT := NULLIF(btrim(coalesce(p_ci, '')), '');
  v_telefono TEXT := NULLIF(btrim(coalesce(p_telefono, '')), '');
BEGIN
  IF p_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'IGLESIA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  -- Antes se cortaba si no había nombre. Ahora también sirve buscar solo por
  -- CI o teléfono (ej. se completó el documento antes que el nombre).
  IF v_normalizado = '' AND v_ci IS NULL AND v_telefono IS NULL THEN
    RETURN;
  END IF;

  IF v_normalizado <> '' THEN
    PERFORM set_config('pg_trgm.similarity_threshold', p_umbral::text, true);
  END IF;

  RETURN QUERY
  SELECT sub.id, sub.nombre_completo, sub.score, sub.casa_de_paz_id, sub.casa_de_paz_nombre
  FROM (
    SELECT
      p.id,
      fn_nombre_completo(p) AS nombre_completo,
      GREATEST(
        CASE WHEN v_ci IS NOT NULL AND p.ci = v_ci THEN 1.0 ELSE 0 END,
        CASE WHEN v_telefono IS NOT NULL AND EXISTS (
          SELECT 1 FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
          WHERE ta.persona_id = p.id AND ta.fecha_eliminacion IS NULL AND t.fecha_eliminacion IS NULL
            AND t.numero = v_telefono
        ) THEN 0.9 ELSE 0 END,
        CASE WHEN v_normalizado <> '' THEN similarity(fn_normalizar_texto_similitud(fn_nombre_completo(p)), v_normalizado) ELSE 0 END
      )
      + CASE WHEN p_sexo IS NOT NULL AND p.sexo = p_sexo THEN 0.05 ELSE 0 END AS score,
      cdp.id AS casa_de_paz_id,
      CASE WHEN cdp.id IS NOT NULL THEN fn_etiqueta_cdp(cdp.id) ELSE NULL END AS casa_de_paz_nombre
    FROM persona p
    LEFT JOIN casa_de_paz_membresia cm
      ON cm.persona_id = p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
    LEFT JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
    WHERE p.iglesia_id = p_iglesia_id
      AND p.fecha_eliminacion IS NULL
      AND (
        (v_ci IS NOT NULL AND p.ci = v_ci)
        OR (v_telefono IS NOT NULL AND EXISTS (
          SELECT 1 FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
          WHERE ta.persona_id = p.id AND ta.fecha_eliminacion IS NULL AND t.fecha_eliminacion IS NULL
            AND t.numero = v_telefono
        ))
        OR (v_normalizado <> '' AND fn_normalizar_texto_similitud(fn_nombre_completo(p)) % v_normalizado)
      )
  ) sub
  ORDER BY sub.score DESC
  LIMIT p_limite;
END;
$function$


-- ===== public.fn_completar_membresia(p_datos jsonb) =====
CREATE OR REPLACE FUNCTION public.fn_completar_membresia(p_datos jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_inv invitacion_lider;
  v_persona_id UUID;
BEGIN
  SELECT * INTO v_inv FROM invitacion_lider
  WHERE usuario_id = auth.uid() AND estado = 'PENDIENTE' AND fecha_eliminacion IS NULL
  ORDER BY fecha_creacion DESC LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'MEMBRESIA_SIN_INVITACION_PENDIENTE: no hay una invitacion pendiente para completar' USING ERRCODE = 'P0001';
  END IF;

  IF EXISTS (SELECT 1 FROM persona WHERE usuario_id = auth.uid() AND fecha_eliminacion IS NULL) THEN
    RAISE EXCEPTION 'MEMBRESIA_YA_COMPLETADA: ya existe una persona para este usuario' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona (iglesia_id, usuario_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
                        sexo, fecha_nacimiento, ci, correo, membresia_completada)
  VALUES (v_inv.iglesia_id, auth.uid(), p_datos->>'primer_nombre', p_datos->>'segundo_nombre',
          p_datos->>'primer_apellido', p_datos->>'segundo_apellido',
          (p_datos->>'sexo')::sexo_enum, (p_datos->>'fecha_nacimiento')::date,
          p_datos->>'ci', p_datos->>'correo', true)
  RETURNING id INTO v_persona_id;

  INSERT INTO persona_detalle (persona_id, estado_civil, grado_instruccion, ocupacion, nacimiento_ciudad)
  VALUES (v_persona_id, (p_datos->>'estado_civil')::estado_civil_enum,
          (p_datos->>'grado_instruccion')::grado_instruccion_enum,
          p_datos->>'ocupacion', p_datos->>'nacimiento_ciudad');

  IF p_datos ? 'telefono' THEN
    PERFORM fn_guardar_telefono_membresia(v_persona_id, v_inv.iglesia_id, p_datos->>'telefono');
  END IF;

  IF v_inv.rol = 'LIDER_RED' THEN
    UPDATE red_cargo SET fecha_fin = CURRENT_DATE
    WHERE red_id = v_inv.red_id AND cargo_id = v_inv.cargo_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
    INSERT INTO red_cargo (iglesia_id, red_id, persona_id, cargo_id, fecha_inicio)
    VALUES (v_inv.iglesia_id, v_inv.red_id, v_persona_id, v_inv.cargo_id, CURRENT_DATE);

  ELSIF v_inv.rol = 'LIDER_CDP' THEN
    UPDATE casa_de_paz_cargo SET fecha_fin = CURRENT_DATE
    WHERE casa_de_paz_id = v_inv.casa_de_paz_id AND cargo_id = v_inv.cargo_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
    INSERT INTO casa_de_paz_cargo (iglesia_id, casa_de_paz_id, persona_id, cargo_id, fecha_inicio)
    VALUES (v_inv.iglesia_id, v_inv.casa_de_paz_id, v_persona_id, v_inv.cargo_id, CURRENT_DATE);

  ELSIF v_inv.rol = 'SUBLIDER_CDP' THEN
    INSERT INTO casa_de_paz_cargo (iglesia_id, casa_de_paz_id, persona_id, cargo_id, fecha_inicio)
    VALUES (v_inv.iglesia_id, v_inv.casa_de_paz_id, v_persona_id, v_inv.cargo_id, CURRENT_DATE);
  END IF;

  UPDATE invitacion_lider SET estado = 'COMPLETADA', fecha_completada = now() WHERE id = v_inv.id;

  PERFORM fn_resolver_invitaciones_pendientes_extra(v_persona_id);

  RETURN jsonb_build_object(
    'nombre_completo', (SELECT fn_nombre_completo(p) FROM persona p WHERE p.id = v_persona_id),
    'destino', COALESCE((SELECT nombre FROM red WHERE id = v_inv.red_id), fn_etiqueta_cdp(v_inv.casa_de_paz_id))
  );
END;
$function$


-- ===== public.fn_completar_membresia_general(p_datos jsonb) =====
CREATE OR REPLACE FUNCTION public.fn_completar_membresia_general(p_datos jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_persona_id UUID;
  v_borrador JSONB;
  v_datos_completos JSONB;
BEGIN
  v_iglesia_id := fn_mi_iglesia_membresia_general();
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'MEMBRESIA_GENERAL_SIN_ROL: no se encontro un rol vigente que requiera completar la membresia'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT id, membresia_borrador INTO v_persona_id, v_borrador FROM persona
  WHERE usuario_id = auth.uid() AND iglesia_id = v_iglesia_id
    AND fecha_eliminacion IS NULL
    AND (membresia_completada = false OR btrim(primer_nombre) = '' OR btrim(primer_apellido) = '');

  v_datos_completos := COALESCE(v_borrador, '{}'::jsonb) || p_datos;

  IF v_persona_id IS NOT NULL THEN
    UPDATE persona SET
      primer_nombre = p_datos->>'primer_nombre',
      segundo_nombre = p_datos->>'segundo_nombre',
      primer_apellido = p_datos->>'primer_apellido',
      segundo_apellido = p_datos->>'segundo_apellido',
      sexo = (p_datos->>'sexo')::sexo_enum,
      fecha_nacimiento = NULLIF(p_datos->>'fecha_nacimiento', '')::date,
      ci = p_datos->>'ci',
      correo = p_datos->>'correo',
      membresia_completada = true,
      membresia_borrador = NULL,
      membresia_paso_actual = NULL
    WHERE id = v_persona_id;
  ELSE
    IF EXISTS (
      SELECT 1 FROM persona
      WHERE usuario_id = auth.uid() AND membresia_completada = true AND fecha_eliminacion IS NULL
        AND btrim(primer_nombre) <> '' AND btrim(primer_apellido) <> ''
    ) THEN
      RAISE EXCEPTION 'MEMBRESIA_YA_COMPLETADA: ya existe una persona para este usuario' USING ERRCODE = 'P0001';
    END IF;

    INSERT INTO persona (iglesia_id, usuario_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
                          sexo, fecha_nacimiento, ci, correo, membresia_completada)
    VALUES (v_iglesia_id, auth.uid(), p_datos->>'primer_nombre', p_datos->>'segundo_nombre',
            p_datos->>'primer_apellido', p_datos->>'segundo_apellido',
            (p_datos->>'sexo')::sexo_enum, NULLIF(p_datos->>'fecha_nacimiento', '')::date,
            p_datos->>'ci', p_datos->>'correo', true)
    RETURNING id INTO v_persona_id;
  END IF;

  INSERT INTO persona_detalle (persona_id, estado_civil, grado_instruccion, ocupacion, nacimiento_ciudad)
  VALUES (v_persona_id, (p_datos->>'estado_civil')::estado_civil_enum,
          (p_datos->>'grado_instruccion')::grado_instruccion_enum,
          p_datos->>'ocupacion', p_datos->>'nacimiento_ciudad')
  ON CONFLICT (persona_id) DO UPDATE SET
    estado_civil = EXCLUDED.estado_civil,
    grado_instruccion = EXCLUDED.grado_instruccion,
    ocupacion = EXCLUDED.ocupacion,
    nacimiento_ciudad = EXCLUDED.nacimiento_ciudad;

  IF v_datos_completos ? 'telefono' THEN
    PERFORM fn_guardar_telefono_membresia(v_persona_id, v_iglesia_id, v_datos_completos->>'telefono');
  END IF;

  PERFORM fn_guardar_membresia_extendida(v_persona_id, v_iglesia_id, v_datos_completos);

  PERFORM fn_resolver_invitaciones_pendientes_extra(v_persona_id);

  RETURN jsonb_build_object(
    'nombre_completo', (SELECT fn_nombre_completo(p) FROM persona p WHERE p.id = v_persona_id),
    'destino', NULL
  );
END;
$function$


-- ===== public.fn_config_bool(p_iglesia_id uuid, p_codigo character varying) =====
CREATE OR REPLACE FUNCTION public.fn_config_bool(p_iglesia_id uuid, p_codigo character varying)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(fn_config_raw(p_iglesia_id, p_codigo)::boolean, false);
$function$


-- ===== public.fn_corregir_estado_ssva_manual(p_persona_id uuid, p_estado_sigla text, p_motivo text) =====
CREATE OR REPLACE FUNCTION public.fn_corregir_estado_ssva_manual(p_persona_id uuid, p_estado_sigla text, p_motivo text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_estado_id UUID;
BEGIN
  SELECT p.iglesia_id INTO v_iglesia_id FROM persona p WHERE p.id = p_persona_id AND p.fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL OR v_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'PERSONA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  SELECT id INTO v_estado_id FROM estado WHERE sigla = p_estado_sigla AND fecha_eliminacion IS NULL;
  IF v_estado_id IS NULL THEN
    RAISE EXCEPTION 'ESTADO_SSVA_INVALIDO' USING ERRCODE = 'P0001';
  END IF;

  UPDATE persona_estado
  SET fecha_fin = current_date
  WHERE persona_id = p_persona_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;

  INSERT INTO persona_estado (iglesia_id, persona_id, estado_id, fecha_inicio, es_automatico, motivo)
  VALUES (v_iglesia_id, p_persona_id, v_estado_id, current_date, false, coalesce(p_motivo, 'Corrección manual desde Reporte de Casa de Paz'));
END;
$function$


-- ===== public.fn_correo_tiene_persona(p_correo text) =====
CREATE OR REPLACE FUNCTION public.fn_correo_tiene_persona(p_correo text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM auth.users u
    JOIN persona p ON p.usuario_id = u.id AND p.fecha_eliminacion IS NULL
    WHERE lower(u.email) = lower(p_correo)
  );
$function$


-- ===== public.fn_crear_persona_cdp(p_datos jsonb, p_casa_de_paz_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_crear_persona_cdp(p_datos jsonb, p_casa_de_paz_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_persona_id UUID;
  v_iglesia_id UUID;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id AND fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'CDP_NO_ENCONTRADA: la Casa de Paz no existe' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona (iglesia_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido, sexo, fecha_nacimiento, ci, correo, membresia_completada)
  VALUES (
    v_iglesia_id,
    p_datos->>'primer_nombre',
    NULLIF(p_datos->>'segundo_nombre', ''),
    p_datos->>'primer_apellido',
    NULLIF(p_datos->>'segundo_apellido', ''),
    (p_datos->>'sexo')::sexo_enum,
    NULLIF(p_datos->>'fecha_nacimiento', '')::DATE,
    NULLIF(p_datos->>'ci', ''),
    NULLIF(p_datos->>'correo', ''),
    false
  )
  RETURNING id INTO v_persona_id;

  INSERT INTO casa_de_paz_membresia (iglesia_id, casa_de_paz_id, persona_id, es_principal, fecha_inicio)
  VALUES (v_iglesia_id, p_casa_de_paz_id, v_persona_id, true, current_date);

  RETURN v_persona_id;
END;
$function$


-- ===== public.fn_crear_persona_si_falta(p_usuario_id uuid, p_iglesia_id uuid, p_primer_nombre character varying, p_primer_apellido character varying, p_sexo sexo_enum) =====
CREATE OR REPLACE FUNCTION public.fn_crear_persona_si_falta(p_usuario_id uuid, p_iglesia_id uuid, p_primer_nombre character varying, p_primer_apellido character varying, p_sexo sexo_enum)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF p_primer_nombre IS NULL OR trim(p_primer_nombre) = ''
     OR p_primer_apellido IS NULL OR trim(p_primer_apellido) = ''
     OR p_sexo IS NULL THEN
    RETURN;
  END IF;

  IF EXISTS (
    SELECT 1 FROM persona
    WHERE usuario_id = p_usuario_id AND iglesia_id = p_iglesia_id AND fecha_eliminacion IS NULL
  ) THEN
    RETURN;
  END IF;

  INSERT INTO persona (iglesia_id, usuario_id, primer_nombre, primer_apellido, sexo, correo, creado_por, membresia_completada)
  VALUES (
    p_iglesia_id, p_usuario_id, trim(p_primer_nombre), trim(p_primer_apellido), p_sexo,
    (SELECT email FROM auth.users WHERE id = p_usuario_id),
    auth.uid(), false
  );
END;
$function$


-- ===== public.fn_crear_usuario_rol(p_usuario_id uuid, p_rol rol_sistema_enum, p_iglesia_id uuid, p_pin text, p_persona_primer_nombre character varying, p_persona_primer_apellido character varying, p_persona_sexo sexo_enum) =====
CREATE OR REPLACE FUNCTION public.fn_crear_usuario_rol(p_usuario_id uuid, p_rol rol_sistema_enum, p_iglesia_id uuid, p_pin text DEFAULT NULL::text, p_persona_primer_nombre character varying DEFAULT NULL::character varying, p_persona_primer_apellido character varying DEFAULT NULL::character varying, p_persona_sexo sexo_enum DEFAULT NULL::sexo_enum)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT (fn_es_super_admin() OR (p_iglesia_id IS NOT NULL AND (fn_es_operativo_en(p_iglesia_id) OR fn_es_pastor_en(p_iglesia_id)))) THEN
    RAISE EXCEPTION 'USUARIO_ROL_SIN_PERMISO: no tenes permiso para invitar usuarios aqui' USING ERRCODE = 'P0001';
  END IF;
  PERFORM fn_exigir_pin(p_pin);

  INSERT INTO usuario_rol (usuario_id, rol, iglesia_id) VALUES (p_usuario_id, p_rol, p_iglesia_id);

  IF p_iglesia_id IS NOT NULL THEN
    PERFORM fn_crear_persona_si_falta(p_usuario_id, p_iglesia_id, p_persona_primer_nombre, p_persona_primer_apellido, p_persona_sexo);
  END IF;
END;
$function$


-- ===== public.fn_criterio(p_iglesia_id uuid, p_codigo character varying) =====
CREATE OR REPLACE FUNCTION public.fn_criterio(p_iglesia_id uuid, p_codigo character varying)
 RETURNS numeric
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT fn_config_num(p_iglesia_id, p_codigo);
$function$


-- ===== public.fn_dar_acceso_persona(p_persona_id uuid, p_usuario_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_dar_acceso_persona(p_persona_id uuid, p_usuario_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id uuid;
  v_ya_vinc    uuid;
  r            record;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM persona WHERE id = p_persona_id AND fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'PERSONA_INVALIDA: la persona no existe' USING ERRCODE = 'P0001';
  END IF;

  -- Permiso: quien da acceso debe poder gestionar esa iglesia.
  IF NOT (fn_es_super_admin() OR fn_es_operativo_en(v_iglesia_id) OR fn_es_pastor_en(v_iglesia_id)) THEN
    RAISE EXCEPTION 'ACCESO_SIN_PERMISO: se requiere ser Pastor, Supervisor o Super Admin de la iglesia' USING ERRCODE = 'P0001';
  END IF;

  -- La persona no debe tener ya una cuenta vinculada.
  IF EXISTS (SELECT 1 FROM persona WHERE id = p_persona_id AND usuario_id IS NOT NULL) THEN
    RAISE EXCEPTION 'PERSONA_YA_TIENE_CUENTA: esta persona ya tiene una cuenta de acceso' USING ERRCODE = 'P0001';
  END IF;

  -- La cuenta no debe estar ya vinculada a OTRA persona (evita duplicado inverso).
  SELECT id INTO v_ya_vinc FROM persona WHERE usuario_id = p_usuario_id AND fecha_eliminacion IS NULL LIMIT 1;
  IF v_ya_vinc IS NOT NULL AND v_ya_vinc <> p_persona_id THEN
    RAISE EXCEPTION 'CUENTA_YA_VINCULADA: esa cuenta ya pertenece a otra persona' USING ERRCODE = 'P0001';
  END IF;

  -- Vincular la cuenta a ESTA persona (sin crear otra).
  UPDATE persona SET usuario_id = p_usuario_id WHERE id = p_persona_id;

  -- Asegurar usuario_rol para los cargos vigentes que son roles del sistema.
  FOR r IN
    SELECT cc.iglesia_id, c.codigo
    FROM casa_de_paz_cargo cc JOIN cargo c ON c.id = cc.cargo_id
    WHERE cc.persona_id = p_persona_id AND c.codigo IN ('LIDER_CDP','SUBLIDER_CDP')
      AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
    UNION
    SELECT rc.iglesia_id, c.codigo
    FROM red_cargo rc JOIN cargo c ON c.id = rc.cargo_id
    WHERE rc.persona_id = p_persona_id AND c.codigo IN ('LIDER_RED','SUBLIDER_RED')
      AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
  LOOP
    PERFORM private.fn_asegurar_usuario_rol_por_cargo(p_persona_id, r.iglesia_id, r.codigo::rol_sistema_enum);
  END LOOP;

  RETURN jsonb_build_object('persona_id', p_persona_id, 'usuario_id', p_usuario_id, 'vinculada', true);
END;
$function$


-- ===== public.fn_editar_membresia_extendida(p_persona_id uuid, p_iglesia_id uuid, p_datos jsonb) =====
CREATE OR REPLACE FUNCTION public.fn_editar_membresia_extendida(p_persona_id uuid, p_iglesia_id uuid, p_datos jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_item jsonb;
  v_tipo_relacion_id uuid;
BEGIN
  IF p_datos IS NULL THEN
    RETURN;
  END IF;

  IF p_datos ? 'bautizado' THEN
    UPDATE persona_detalle SET
      bautizado = nullif(p_datos->>'bautizado', '')::boolean,
      bautizado_en_nuestra_iglesia = nullif(p_datos->>'bautizado_en_nuestra_iglesia', '')::boolean,
      bautismo_anio = nullif(p_datos->>'bautismo_anio', '')::smallint,
      bautismo_mes = nullif(p_datos->>'bautismo_mes', '')::smallint,
      bautismo_dia = nullif(p_datos->>'bautismo_dia', '')::smallint,
      bautismo_precision_fecha = nullif(p_datos->>'bautismo_precision_fecha', '')::precision_fecha_enum
    WHERE persona_id = p_persona_id;
  END IF;

  IF p_datos ? 'discipulados' AND jsonb_typeof(p_datos->'discipulados') = 'array' THEN
    UPDATE persona_discipulado SET fecha_eliminacion = now(), eliminado_por = auth.uid()
    WHERE persona_id = p_persona_id AND fecha_eliminacion IS NULL;
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_datos->'discipulados') LOOP
      IF v_item ->> 'tipo_discipulado_id' IS NOT NULL THEN
        INSERT INTO persona_discipulado (iglesia_id, persona_id, tipo_discipulado_id, anio, mes, dia, precision_fecha)
        VALUES (p_iglesia_id, p_persona_id, (v_item->>'tipo_discipulado_id')::uuid,
          nullif(v_item->>'anio', '')::smallint, nullif(v_item->>'mes', '')::smallint,
          nullif(v_item->>'dia', '')::smallint, nullif(v_item->>'precision_fecha', '')::precision_fecha_enum);
      END IF;
    END LOOP;
  END IF;

  UPDATE persona_seminario SET fecha_eliminacion = now(), eliminado_por = auth.uid()
  WHERE persona_id = p_persona_id AND fecha_eliminacion IS NULL;
  IF coalesce((p_datos->>'seminario')::boolean, false) THEN
    INSERT INTO persona_seminario (iglesia_id, persona_id, anio, mes, dia, precision_fecha)
    VALUES (p_iglesia_id, p_persona_id, nullif(p_datos->>'seminario_anio', '')::smallint,
      nullif(p_datos->>'seminario_mes', '')::smallint, nullif(p_datos->>'seminario_dia', '')::smallint,
      nullif(p_datos->>'seminario_precision_fecha', '')::precision_fecha_enum);
  END IF;

  UPDATE persona_universidad_rey_jesus SET fecha_eliminacion = now(), eliminado_por = auth.uid()
  WHERE persona_id = p_persona_id AND fecha_eliminacion IS NULL;
  IF coalesce((p_datos->>'universidad')::boolean, false) THEN
    INSERT INTO persona_universidad_rey_jesus (iglesia_id, persona_id, anio, mes, dia, precision_fecha)
    VALUES (p_iglesia_id, p_persona_id, nullif(p_datos->>'universidad_anio', '')::smallint,
      nullif(p_datos->>'universidad_mes', '')::smallint, nullif(p_datos->>'universidad_dia', '')::smallint,
      nullif(p_datos->>'universidad_precision_fecha', '')::precision_fecha_enum);
  END IF;

  UPDATE persona_mentor SET fecha_eliminacion = now(), eliminado_por = auth.uid()
  WHERE persona_id = p_persona_id AND fecha_eliminacion IS NULL;
  IF coalesce((p_datos->>'mentor')::boolean, false)
     AND p_datos->>'mentor_nombre_txt' IS NOT NULL
     AND btrim(p_datos->>'mentor_nombre_txt') <> '' THEN
    INSERT INTO persona_mentor (iglesia_id, persona_id, mentor_nombre_txt, mentor_es_miembro)
    VALUES (p_iglesia_id, p_persona_id, btrim(p_datos->>'mentor_nombre_txt'),
      coalesce((p_datos->>'mentor_es_miembro')::boolean, false));
  END IF;

  IF p_datos ? 'ministerios' AND jsonb_typeof(p_datos->'ministerios') = 'array' THEN
    UPDATE ministerio_persona SET fecha_eliminacion = now(), eliminado_por = auth.uid()
    WHERE persona_id = p_persona_id AND fecha_eliminacion IS NULL;
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_datos->'ministerios') LOOP
      IF jsonb_typeof(v_item) = 'string' AND (v_item #>> '{}') IS NOT NULL THEN
        INSERT INTO ministerio_persona (iglesia_id, ministerio_id, persona_id, fecha_inicio)
        VALUES (p_iglesia_id, (v_item #>> '{}')::uuid, p_persona_id, current_date);
      END IF;
    END LOOP;
    UPDATE persona SET ministerio_declarado = true WHERE id = p_persona_id;
  END IF;

  IF p_datos ? 'familiares' AND jsonb_typeof(p_datos->'familiares') = 'array' THEN
    UPDATE referencia_familiar SET fecha_eliminacion = now(), eliminado_por = auth.uid()
    WHERE persona_id = p_persona_id AND fecha_eliminacion IS NULL;
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_datos->'familiares') LOOP
      IF v_item ->> 'nombre_familiar' IS NOT NULL AND btrim(v_item->>'nombre_familiar') <> '' THEN
        SELECT id INTO v_tipo_relacion_id FROM tipo_relacion
        WHERE codigo = upper(v_item->>'tipo_relacion_codigo') AND fecha_eliminacion IS NULL;
        IF v_tipo_relacion_id IS NOT NULL THEN
          INSERT INTO referencia_familiar (iglesia_id, persona_id, nombre_familiar, tipo_relacion_id, es_miembro_iglesia)
          VALUES (p_iglesia_id, p_persona_id, btrim(v_item->>'nombre_familiar'), v_tipo_relacion_id,
            coalesce((v_item->>'es_miembro')::boolean, false));
        END IF;
      END IF;
    END LOOP;
  END IF;

  -- Cargo/rango: ya es upsert real (ON CONFLICT DO UPDATE) -- mismo bloque
  -- que fn_guardar_membresia_extendida, es seguro reusarlo tal cual en edicion.
  IF p_datos ?| array['efesio_tipo', 'cargo_ministro', 'cargo_anciano', 'cargo_diacono',
                       'cargo_mentor', 'cargo_sub_mentor', 'cargo_lider_cdp', 'cargo_sublider_cdp',
                       'cargo_lider_ministerio', 'rango_miembro'] THEN
    INSERT INTO persona_censo_membresia
      (iglesia_id, persona_id, efesio_tipo, cargo_ministro, cargo_anciano, cargo_diacono,
       cargo_mentor, cargo_sub_mentor, cargo_lider_cdp, cargo_sublider_cdp, cargo_lider_ministerio, rango_miembro)
    VALUES (
      p_iglesia_id, p_persona_id, nullif(p_datos->>'efesio_tipo', ''),
      coalesce((p_datos->>'cargo_ministro')::boolean, false),
      coalesce((p_datos->>'cargo_anciano')::boolean, false),
      coalesce((p_datos->>'cargo_diacono')::boolean, false),
      coalesce((p_datos->>'cargo_mentor')::boolean, false),
      coalesce((p_datos->>'cargo_sub_mentor')::boolean, false),
      coalesce((p_datos->>'cargo_lider_cdp')::boolean, false),
      coalesce((p_datos->>'cargo_sublider_cdp')::boolean, false),
      coalesce((p_datos->>'cargo_lider_ministerio')::boolean, false),
      nullif(p_datos->>'rango_miembro', '')
    )
    ON CONFLICT (persona_id) DO UPDATE SET
      efesio_tipo = excluded.efesio_tipo,
      cargo_ministro = excluded.cargo_ministro,
      cargo_anciano = excluded.cargo_anciano,
      cargo_diacono = excluded.cargo_diacono,
      cargo_mentor = excluded.cargo_mentor,
      cargo_sub_mentor = excluded.cargo_sub_mentor,
      cargo_lider_cdp = excluded.cargo_lider_cdp,
      cargo_sublider_cdp = excluded.cargo_sublider_cdp,
      cargo_lider_ministerio = excluded.cargo_lider_ministerio,
      rango_miembro = excluded.rango_miembro;
  END IF;
END;
$function$


-- ===== public.fn_editar_telefono_membresia(p_persona_id uuid, p_iglesia_id uuid, p_numero text) =====
CREATE OR REPLACE FUNCTION public.fn_editar_telefono_membresia(p_persona_id uuid, p_iglesia_id uuid, p_numero text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_tipo_telefono_id UUID;
  v_telefono_id UUID;
BEGIN
  UPDATE telefono_asignacion
  SET fecha_eliminacion = now(), eliminado_por = auth.uid()
  WHERE persona_id = p_persona_id AND es_principal = true AND fecha_eliminacion IS NULL;

  IF p_numero IS NULL OR btrim(p_numero) = '' THEN
    RETURN;
  END IF;

  SELECT id INTO v_tipo_telefono_id FROM tipo_telefono WHERE codigo = 'WHATSAPP' AND fecha_eliminacion IS NULL;

  INSERT INTO telefono (iglesia_id, tipo_telefono_id, numero)
  VALUES (p_iglesia_id, v_tipo_telefono_id, btrim(p_numero))
  RETURNING id INTO v_telefono_id;

  INSERT INTO telefono_asignacion (iglesia_id, telefono_id, persona_id, es_principal)
  VALUES (p_iglesia_id, v_telefono_id, p_persona_id, true);
END;
$function$


-- ===== public.fn_es_colaborador_activo_en(p_iglesia_id uuid, p_departamento_codigo character varying) =====
CREATE OR REPLACE FUNCTION public.fn_es_colaborador_activo_en(p_iglesia_id uuid, p_departamento_codigo character varying)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM colaborador_sesion cs
    WHERE cs.usuario_id = auth.uid()
      AND cs.departamento_codigo = p_departamento_codigo
      AND cs.estado = 'ACTIVO'
      AND cs.fecha_fin > now()
      AND (cs.iglesia_id = p_iglesia_id OR fn_son_madre_satelite_vigente(cs.iglesia_id, p_iglesia_id))
  );
$function$


-- ===== public.fn_es_lider_cdp(p_casa_de_paz_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_lider_cdp(p_casa_de_paz_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM casa_de_paz_cargo cc JOIN cargo c ON c.id = cc.cargo_id
    WHERE cc.casa_de_paz_id = p_casa_de_paz_id AND cc.persona_id = fn_mi_persona_id()
      AND c.codigo = 'LIDER_CDP' AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_lider_de_ministerio(p_ministerio_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_lider_de_ministerio(p_ministerio_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM ministerio_persona mp
    WHERE mp.ministerio_id = p_ministerio_id AND mp.persona_id = fn_mi_persona_id()
      AND mp.es_lider AND mp.fecha_fin IS NULL AND mp.fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_lider_de_red(p_red_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_lider_de_red(p_red_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.red_cargo rc JOIN public.cargo c ON c.id = rc.cargo_id
    WHERE rc.red_id = p_red_id AND rc.persona_id = public.fn_mi_persona_id()
      AND c.codigo IN ('LIDER_RED', 'SUBLIDER_RED') AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_lider_de_red_en_iglesia(p_iglesia_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_lider_de_red_en_iglesia(p_iglesia_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM red_cargo rc JOIN cargo c ON c.id = rc.cargo_id JOIN red r ON r.id = rc.red_id
    WHERE r.iglesia_id = p_iglesia_id AND rc.persona_id = fn_mi_persona_id()
      AND c.codigo IN ('LIDER_RED', 'SUBLIDER_RED') AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_operativo_en(p_iglesia_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_operativo_en(p_iglesia_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM usuario_rol
    WHERE usuario_id = auth.uid() AND iglesia_id = p_iglesia_id
      AND rol = 'SUPERVISOR_VISION_ACCION' AND fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_operativo_en_o_par_satelite(p_iglesia_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_operativo_en_o_par_satelite(p_iglesia_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT fn_es_pastor_en(p_iglesia_id) OR fn_es_operativo_en(p_iglesia_id)
    OR EXISTS (
      SELECT 1 FROM iglesia sat
      WHERE sat.id = p_iglesia_id AND sat.tipo = 'SATELITE' AND sat.fecha_eliminacion IS NULL
        AND sat.iglesia_padre_id IS NOT NULL
        AND (fn_es_pastor_en(sat.iglesia_padre_id) OR fn_es_operativo_en(sat.iglesia_padre_id))
    );
$function$


-- ===== public.fn_es_pastor_en(p_iglesia_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_pastor_en(p_iglesia_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM usuario_rol
    WHERE usuario_id = auth.uid() AND iglesia_id = p_iglesia_id AND rol = 'PASTOR' AND fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_rol_superior_de_cdp(p_casa_de_paz_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_rol_superior_de_cdp(p_casa_de_paz_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    fn_es_operativo_en((SELECT iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id))
    OR fn_es_pastor_en((SELECT iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id))
    OR EXISTS (
      SELECT 1 FROM casa_de_paz_red cdr
      JOIN red_cargo rc ON rc.red_id = cdr.red_id
      JOIN cargo c ON c.id = rc.cargo_id
      WHERE cdr.casa_de_paz_id = p_casa_de_paz_id
        AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
        AND rc.persona_id = fn_mi_persona_id()
        AND c.codigo IN ('LIDER_RED', 'SUBLIDER_RED')
        AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
    );
$function$


-- ===== public.fn_es_sublider_cdp(p_casa_de_paz_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_es_sublider_cdp(p_casa_de_paz_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM casa_de_paz_cargo cc JOIN cargo c ON c.id = cc.cargo_id
    WHERE cc.casa_de_paz_id = p_casa_de_paz_id AND cc.persona_id = fn_mi_persona_id()
      AND c.codigo = 'SUBLIDER_CDP' AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_super_admin() =====
CREATE OR REPLACE FUNCTION public.fn_es_super_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM usuario_rol
    WHERE usuario_id = auth.uid() AND rol = 'SUPER_ADMIN' AND fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_es_super_admin_principal() =====
CREATE OR REPLACE FUNCTION public.fn_es_super_admin_principal()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM usuario_rol
    WHERE usuario_id = auth.uid() AND rol = 'SUPER_ADMIN' AND es_principal AND fecha_eliminacion IS NULL
  );
$function$


-- ===== public.fn_evaluar_estado_por_asistencia() =====
CREATE OR REPLACE FUNCTION public.fn_evaluar_estado_por_asistencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_reporte      casa_de_paz_reporte;
  v_persona      persona;
  v_estado_sigla VARCHAR;
  v_asistencia_previa DATE;
  v_dias_ausente INT;
  v_es_menor     BOOLEAN;
  v_edad_min     NUMERIC;
  v_visitas      INT;
BEGIN
  SELECT * INTO v_reporte FROM casa_de_paz_reporte WHERE id = NEW.reporte_id;
  SELECT * INTO v_persona FROM persona WHERE id = NEW.persona_id;

  SELECT e.sigla INTO v_estado_sigla
  FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
  WHERE pe.persona_id = NEW.persona_id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL;

  -- 1. RECONCILIADO: se evalua primero, tiene prioridad sobre NC/RE -> CRE
  SELECT MAX(r2.fecha_reunion) INTO v_asistencia_previa
  FROM casa_de_paz_asistencia a2 JOIN casa_de_paz_reporte r2 ON r2.id = a2.reporte_id
  WHERE a2.persona_id = NEW.persona_id AND a2.id <> NEW.id AND a2.fecha_eliminacion IS NULL
    AND r2.fecha_reunion < v_reporte.fecha_reunion;

  IF v_asistencia_previa IS NOT NULL THEN
    v_dias_ausente := v_reporte.fecha_reunion - v_asistencia_previa;

    IF v_dias_ausente >= fn_criterio(v_persona.iglesia_id, 'DIAS_PARA_RE') THEN
      PERFORM fn_transicionar_estado(NEW.persona_id, 'RE', v_reporte.fecha_reunion,
        format('Retorno tras %s dias sin asistir', v_dias_ausente), true);
      PERFORM fn_evaluar_membresia_cdp(NEW.persona_id, v_reporte.casa_de_paz_id, v_reporte.fecha_reunion);
      RETURN NEW;
    END IF;
  END IF;

  -- 2. NC/RE -> CRE con 2 visitas consecutivas (RE->CRE confirmado, PENDIENTES.md #2)
  IF v_estado_sigla IN ('NC', 'RE') THEN
    v_edad_min := fn_criterio(v_persona.iglesia_id, 'EDAD_MINIMA_CREYENTE');

    IF v_persona.fecha_nacimiento IS NOT NULL THEN
      v_es_menor := EXTRACT(YEAR FROM age(v_reporte.fecha_reunion, v_persona.fecha_nacimiento)) < v_edad_min;
    ELSE
      v_es_menor := COALESCE(NEW.es_menor, true);
    END IF;

    IF NOT v_es_menor THEN
      v_visitas := fn_visitas_consecutivas(NEW.persona_id, v_reporte.casa_de_paz_id);
      IF v_visitas >= fn_criterio(v_persona.iglesia_id, 'VISITAS_PARA_CRE') THEN
        PERFORM fn_transicionar_estado(NEW.persona_id, 'CRE', v_reporte.fecha_reunion,
          format('%s visitas consecutivas', v_visitas), true);
      END IF;
    END IF;
  END IF;

  -- 3. Membresia y migracion
  PERFORM fn_evaluar_membresia_cdp(NEW.persona_id, v_reporte.casa_de_paz_id, v_reporte.fecha_reunion);

  RETURN NEW;
END;
$function$


-- ===== public.fn_evangelismo_crear_persona() =====
CREATE OR REPLACE FUNCTION public.fn_evangelismo_crear_persona()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_iglesia_persona UUID;
BEGIN
  SELECT iglesia_id INTO v_iglesia_persona FROM persona WHERE id = NEW.persona_id;
  IF v_iglesia_persona IS DISTINCT FROM NEW.iglesia_id THEN
    RAISE EXCEPTION 'EVANGELISMO_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia %',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM persona_estado WHERE persona_id = NEW.persona_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL
  ) THEN
    PERFORM fn_transicionar_estado(NEW.persona_id, 'SIM', NEW.fecha, 'Registrado por evangelismo', true);
  END IF;

  RETURN NEW;
END;
$function$


-- ===== public.fn_exigir_pin(p_pin text) =====
CREATE OR REPLACE FUNCTION public.fn_exigir_pin(p_pin text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF fn_es_super_admin() THEN
    IF NOT fn_verificar_otp(p_pin) THEN
      RAISE EXCEPTION 'PIN_INCORRECTO: el codigo de confirmacion es incorrecto, expiro, o no fue solicitado'
        USING ERRCODE = 'P0001';
    END IF;
  END IF;
END;
$function$


-- ===== public.fn_exigir_pin_iglesia(p_iglesia_id uuid, p_pin text) =====
CREATE OR REPLACE FUNCTION public.fn_exigir_pin_iglesia(p_iglesia_id uuid, p_pin text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM private.fn_estructura_exigir_otp(p_iglesia_id, p_pin);
END;
$function$


-- ===== public.fn_guardar_membresia_extendida(p_persona_id uuid, p_iglesia_id uuid, p_datos jsonb) =====
CREATE OR REPLACE FUNCTION public.fn_guardar_membresia_extendida(p_persona_id uuid, p_iglesia_id uuid, p_datos jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_item jsonb;
  v_tipo_relacion_id uuid;
begin
  if p_datos is null then
    return;
  end if;

  if p_datos ? 'bautizado' then
    update public.persona_detalle set
      bautizado = nullif(p_datos->>'bautizado', '')::boolean,
      bautizado_en_nuestra_iglesia = nullif(p_datos->>'bautizado_en_nuestra_iglesia', '')::boolean,
      bautismo_anio = nullif(p_datos->>'bautismo_anio', '')::smallint,
      bautismo_mes = nullif(p_datos->>'bautismo_mes', '')::smallint,
      bautismo_dia = nullif(p_datos->>'bautismo_dia', '')::smallint,
      bautismo_precision_fecha = nullif(p_datos->>'bautismo_precision_fecha', '')::public.precision_fecha_enum
    where persona_id = p_persona_id;
  end if;

  if p_datos ? 'discipulados' and jsonb_typeof(p_datos->'discipulados') = 'array' then
    for v_item in select value from jsonb_array_elements(p_datos->'discipulados')
    loop
      if v_item ->> 'tipo_discipulado_id' is not null then
        insert into public.persona_discipulado
          (iglesia_id, persona_id, tipo_discipulado_id, anio, mes, dia, precision_fecha)
        values (
          p_iglesia_id, p_persona_id, (v_item->>'tipo_discipulado_id')::uuid,
          nullif(v_item->>'anio', '')::smallint,
          nullif(v_item->>'mes', '')::smallint,
          nullif(v_item->>'dia', '')::smallint,
          nullif(v_item->>'precision_fecha', '')::public.precision_fecha_enum
        );
      end if;
    end loop;
  end if;

  if coalesce((p_datos->>'seminario')::boolean, false) then
    insert into public.persona_seminario (iglesia_id, persona_id, anio, mes, dia, precision_fecha)
    values (
      p_iglesia_id, p_persona_id,
      nullif(p_datos->>'seminario_anio', '')::smallint,
      nullif(p_datos->>'seminario_mes', '')::smallint,
      nullif(p_datos->>'seminario_dia', '')::smallint,
      nullif(p_datos->>'seminario_precision_fecha', '')::public.precision_fecha_enum
    )
    on conflict (persona_id) where fecha_eliminacion is null do nothing;
  end if;

  if coalesce((p_datos->>'universidad')::boolean, false) then
    insert into public.persona_universidad_rey_jesus (iglesia_id, persona_id, anio, mes, dia, precision_fecha)
    values (
      p_iglesia_id, p_persona_id,
      nullif(p_datos->>'universidad_anio', '')::smallint,
      nullif(p_datos->>'universidad_mes', '')::smallint,
      nullif(p_datos->>'universidad_dia', '')::smallint,
      nullif(p_datos->>'universidad_precision_fecha', '')::public.precision_fecha_enum
    )
    on conflict (persona_id) where fecha_eliminacion is null do nothing;
  end if;

  if coalesce((p_datos->>'mentor')::boolean, false)
     and p_datos->>'mentor_nombre_txt' is not null
     and btrim(p_datos->>'mentor_nombre_txt') <> '' then
    insert into public.persona_mentor (iglesia_id, persona_id, mentor_nombre_txt, mentor_es_miembro)
    values (
      p_iglesia_id, p_persona_id, btrim(p_datos->>'mentor_nombre_txt'),
      coalesce((p_datos->>'mentor_es_miembro')::boolean, false)
    )
    on conflict (persona_id) where fecha_eliminacion is null do nothing;
  end if;

  if p_datos ? 'ministerios' and jsonb_typeof(p_datos->'ministerios') = 'array' then
    for v_item in select value from jsonb_array_elements(p_datos->'ministerios')
    loop
      if jsonb_typeof(v_item) = 'string' and (v_item #>> '{}') is not null then
        insert into public.ministerio_persona (iglesia_id, ministerio_id, persona_id, fecha_inicio)
        values (p_iglesia_id, (v_item #>> '{}')::uuid, p_persona_id, current_date);
      end if;
    end loop;
    update public.persona set ministerio_declarado = true where id = p_persona_id;
  end if;

  if p_datos ? 'familiares' and jsonb_typeof(p_datos->'familiares') = 'array' then
    for v_item in select value from jsonb_array_elements(p_datos->'familiares')
    loop
      if v_item ->> 'nombre_familiar' is not null and btrim(v_item->>'nombre_familiar') <> '' then
        select id into v_tipo_relacion_id from public.tipo_relacion
        where codigo = upper(v_item->>'tipo_relacion_codigo') and fecha_eliminacion is null;

        if v_tipo_relacion_id is not null then
          insert into public.referencia_familiar
            (iglesia_id, persona_id, nombre_familiar, tipo_relacion_id, es_miembro_iglesia)
          values (
            p_iglesia_id, p_persona_id, btrim(v_item->>'nombre_familiar'), v_tipo_relacion_id,
            coalesce((v_item->>'es_miembro')::boolean, false)
          );
        end if;
      end if;
    end loop;
  end if;

  if p_datos ?| array['efesio_tipo', 'cargo_ministro', 'cargo_anciano', 'cargo_diacono',
                       'cargo_mentor', 'cargo_sub_mentor', 'cargo_lider_cdp', 'cargo_sublider_cdp',
                       'cargo_lider_ministerio', 'rango_miembro'] then
    insert into public.persona_censo_membresia
      (iglesia_id, persona_id, efesio_tipo, cargo_ministro, cargo_anciano, cargo_diacono,
       cargo_mentor, cargo_sub_mentor, cargo_lider_cdp, cargo_sublider_cdp, cargo_lider_ministerio, rango_miembro)
    values (
      p_iglesia_id, p_persona_id, nullif(p_datos->>'efesio_tipo', ''),
      coalesce((p_datos->>'cargo_ministro')::boolean, false),
      coalesce((p_datos->>'cargo_anciano')::boolean, false),
      coalesce((p_datos->>'cargo_diacono')::boolean, false),
      coalesce((p_datos->>'cargo_mentor')::boolean, false),
      coalesce((p_datos->>'cargo_sub_mentor')::boolean, false),
      coalesce((p_datos->>'cargo_lider_cdp')::boolean, false),
      coalesce((p_datos->>'cargo_sublider_cdp')::boolean, false),
      coalesce((p_datos->>'cargo_lider_ministerio')::boolean, false),
      nullif(p_datos->>'rango_miembro', '')
    )
    on conflict (persona_id) do update set
      efesio_tipo = excluded.efesio_tipo,
      cargo_ministro = excluded.cargo_ministro,
      cargo_anciano = excluded.cargo_anciano,
      cargo_diacono = excluded.cargo_diacono,
      cargo_mentor = excluded.cargo_mentor,
      cargo_sub_mentor = excluded.cargo_sub_mentor,
      cargo_lider_cdp = excluded.cargo_lider_cdp,
      cargo_sublider_cdp = excluded.cargo_sublider_cdp,
      cargo_lider_ministerio = excluded.cargo_lider_ministerio,
      rango_miembro = excluded.rango_miembro;
  end if;
end;
$function$


-- ===== public.fn_guardar_membresia_nuevos(p_iglesia_id uuid, p_payload jsonb) =====
CREATE OR REPLACE FUNCTION public.fn_guardar_membresia_nuevos(p_iglesia_id uuid, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_persona_id      uuid := NULLIF(p_payload->>'persona_id', '')::uuid;
  v_es_actualizar   boolean := v_persona_id IS NOT NULL;
  v_invitador_id    uuid := NULLIF(p_payload->>'invitador_persona_id', '')::uuid;
  v_invitador_txt   text := NULLIF(trim(p_payload->>'invitador_txt'), '');
  v_casa_de_paz_id  uuid := NULLIF(p_payload->>'casa_de_paz_id', '')::uuid;
  v_motivo_payload  uuid := NULLIF(p_payload->>'motivo_llegada_id', '')::uuid;
  v_es_visita       boolean := COALESCE((p_payload->>'es_visita')::boolean, false);
  v_motivo_id       uuid;
  v_direccion       text := NULLIF(trim(p_payload->>'direccion'), '');
  v_direccion_id    uuid;
  v_cdp_iglesia_id  uuid;
  v_tiene_estado    boolean;
  v_item            jsonb;
  v_tipo_relacion_id uuid;
BEGIN
  IF NOT fn_puede_gestionar_afirmacion(p_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al modulo de Afirmacion en esta iglesia' USING ERRCODE='P0001';
  END IF;
  IF COALESCE(p_payload->>'primer_nombre','')='' OR COALESCE(p_payload->>'primer_apellido','')='' OR COALESCE(p_payload->>'sexo','')='' THEN
    RAISE EXCEPTION 'MEMBRESIA_DATOS_INCOMPLETOS: faltan nombre, apellido o sexo' USING ERRCODE='P0001';
  END IF;

  IF v_es_actualizar THEN
    IF NOT EXISTS (SELECT 1 FROM persona WHERE id=v_persona_id AND iglesia_id=p_iglesia_id AND fecha_eliminacion IS NULL) THEN
      RAISE EXCEPTION 'MEMBRESIA_PERSONA_INVALIDA: la persona no existe en esta iglesia' USING ERRCODE='P0001';
    END IF;
    UPDATE persona SET
      primer_nombre=p_payload->>'primer_nombre', segundo_nombre=NULLIF(p_payload->>'segundo_nombre',''),
      primer_apellido=p_payload->>'primer_apellido', segundo_apellido=NULLIF(p_payload->>'segundo_apellido',''),
      sexo=(p_payload->>'sexo')::sexo_enum,
      fecha_nacimiento=COALESCE(NULLIF(p_payload->>'fecha_nacimiento','')::date, fecha_nacimiento),
      ci=COALESCE(NULLIF(p_payload->>'ci',''), ci),
      ci_no_recuerda=COALESCE((p_payload->>'ci_no_recuerda')::boolean, ci_no_recuerda),
      correo=COALESCE(NULLIF(p_payload->>'correo',''), correo)
    WHERE id=v_persona_id;
    INSERT INTO persona_detalle (persona_id, estado_civil, grado_instruccion, ocupacion, discipulado_nivel)
    VALUES (v_persona_id, NULLIF(p_payload->>'estado_civil','')::estado_civil_enum,
            NULLIF(p_payload->>'grado_instruccion','')::grado_instruccion_enum,
            NULLIF(p_payload->>'ocupacion',''), NULLIF(p_payload->>'discipulado_nivel','')::discipulado_nivel_enum)
    ON CONFLICT (persona_id) DO UPDATE SET
      estado_civil=COALESCE(EXCLUDED.estado_civil, persona_detalle.estado_civil),
      grado_instruccion=COALESCE(EXCLUDED.grado_instruccion, persona_detalle.grado_instruccion),
      ocupacion=COALESCE(EXCLUDED.ocupacion, persona_detalle.ocupacion),
      discipulado_nivel=COALESCE(EXCLUDED.discipulado_nivel, persona_detalle.discipulado_nivel);
  ELSE
    INSERT INTO persona (iglesia_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
                         sexo, fecha_nacimiento, ci, ci_no_recuerda, correo, membresia_completada)
    VALUES (p_iglesia_id, p_payload->>'primer_nombre', NULLIF(p_payload->>'segundo_nombre',''),
            p_payload->>'primer_apellido', NULLIF(p_payload->>'segundo_apellido',''),
            (p_payload->>'sexo')::sexo_enum, NULLIF(p_payload->>'fecha_nacimiento','')::date,
            NULLIF(p_payload->>'ci',''), COALESCE((p_payload->>'ci_no_recuerda')::boolean, false), NULLIF(p_payload->>'correo',''), false)
    RETURNING id INTO v_persona_id;
    INSERT INTO persona_detalle (persona_id, estado_civil, grado_instruccion, ocupacion, bautizado, bautizado_en_nuestra_iglesia, discipulado_nivel)
    VALUES (v_persona_id, NULLIF(p_payload->>'estado_civil','')::estado_civil_enum,
            NULLIF(p_payload->>'grado_instruccion','')::grado_instruccion_enum, NULLIF(p_payload->>'ocupacion',''),
            NULL, NULL, NULLIF(p_payload->>'discipulado_nivel','')::discipulado_nivel_enum);
  END IF;

  PERFORM fn_guardar_telefono_membresia(v_persona_id, p_iglesia_id, NULLIF(p_payload->>'telefono',''));

  IF v_direccion IS NOT NULL AND NOT EXISTS (SELECT 1 FROM direccion_asignacion WHERE persona_id=v_persona_id AND es_principal AND fecha_eliminacion IS NULL) THEN
    INSERT INTO direccion (iglesia_id, calle) VALUES (p_iglesia_id, v_direccion) RETURNING id INTO v_direccion_id;
    INSERT INTO direccion_asignacion (iglesia_id, direccion_id, persona_id, es_principal) VALUES (p_iglesia_id, v_direccion_id, v_persona_id, true);
  END IF;

  IF v_casa_de_paz_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM casa_de_paz cdp JOIN iglesia ig ON ig.id=cdp.iglesia_id
      WHERE cdp.id=v_casa_de_paz_id AND cdp.fecha_eliminacion IS NULL AND (cdp.iglesia_id=p_iglesia_id OR ig.iglesia_padre_id=p_iglesia_id)) THEN
      RAISE EXCEPTION 'MEMBRESIA_CDP_INVALIDA: la Casa de Paz no pertenece a esta iglesia ni a sus satélites' USING ERRCODE='P0001';
    END IF;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM persona_llegada WHERE persona_id=v_persona_id AND fecha_eliminacion IS NULL) THEN
    IF v_motivo_payload IS NOT NULL THEN
      v_motivo_id := v_motivo_payload;
    ELSE
      SELECT id INTO v_motivo_id FROM motivo_llegada
      WHERE codigo = CASE WHEN v_invitador_id IS NOT NULL OR v_invitador_txt IS NOT NULL THEN 'INVITACION_PERSONAL' ELSE 'OTRO' END;
    END IF;
    INSERT INTO persona_llegada (iglesia_id, persona_id, motivo_llegada_id, fecha_ingreso, invitado_por_id, invitado_por_txt)
    VALUES (p_iglesia_id, v_persona_id, v_motivo_id, CURRENT_DATE, v_invitador_id, v_invitador_txt);
  END IF;

  IF v_casa_de_paz_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM casa_de_paz_membresia WHERE persona_id=v_persona_id AND es_principal AND fecha_fin IS NULL AND fecha_eliminacion IS NULL) THEN
    SELECT iglesia_id INTO v_cdp_iglesia_id FROM casa_de_paz WHERE id=v_casa_de_paz_id;
    INSERT INTO casa_de_paz_membresia (iglesia_id, casa_de_paz_id, persona_id, es_principal, fecha_inicio)
    VALUES (COALESCE(v_cdp_iglesia_id, p_iglesia_id), v_casa_de_paz_id, v_persona_id, true, CURRENT_DATE);
  END IF;

  -- Familia + Cónyuge (UX 2026-10-02): mismo criterio que fn_actualizar_membresia
  -- (KAN-252), pero sin duplicar en modo actualizar.
  IF p_payload ? 'familiares' AND jsonb_typeof(p_payload->'familiares') = 'array' THEN
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_payload->'familiares')
    LOOP
      IF v_item->>'nombre_familiar' IS NOT NULL AND btrim(v_item->>'nombre_familiar') <> '' THEN
        SELECT id INTO v_tipo_relacion_id FROM public.tipo_relacion
        WHERE codigo = upper(v_item->>'tipo_relacion_codigo') AND fecha_eliminacion IS NULL;
        IF v_tipo_relacion_id IS NOT NULL
           AND NOT EXISTS (
             SELECT 1 FROM public.referencia_familiar rf
             WHERE rf.persona_id = v_persona_id
               AND rf.tipo_relacion_id = v_tipo_relacion_id
               AND lower(btrim(rf.nombre_familiar)) = lower(btrim(v_item->>'nombre_familiar'))
               AND rf.fecha_eliminacion IS NULL
           ) THEN
          INSERT INTO public.referencia_familiar (iglesia_id, persona_id, nombre_familiar, tipo_relacion_id, es_miembro_iglesia)
          VALUES (p_iglesia_id, v_persona_id, btrim(v_item->>'nombre_familiar'), v_tipo_relacion_id,
                  COALESCE((v_item->>'es_miembro')::boolean, false));
        END IF;
      END IF;
    END LOOP;
  END IF;

  SELECT EXISTS (SELECT 1 FROM persona_estado WHERE persona_id=v_persona_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL) INTO v_tiene_estado;
  IF NOT v_tiene_estado THEN
    PERFORM fn_transicionar_estado(v_persona_id, CASE WHEN v_es_visita THEN 'SIM' ELSE 'NC' END, CURRENT_DATE, 'Membresía desde 0', false);
  END IF;

  RETURN jsonb_build_object('persona_id', v_persona_id,
    'nombre_completo', (SELECT fn_nombre_completo(p) FROM persona p WHERE p.id=v_persona_id),
    'casa_de_paz_id', v_casa_de_paz_id, 'sin_casa_de_paz', v_casa_de_paz_id IS NULL, 'actualizada', v_es_actualizar);
END;
$function$


-- ===== public.fn_guardar_paso_membresia_general(p_paso integer, p_datos jsonb) =====
CREATE OR REPLACE FUNCTION public.fn_guardar_paso_membresia_general(p_paso integer, p_datos jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_persona_id UUID;
BEGIN
  v_iglesia_id := fn_mi_iglesia_membresia_general();
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'MEMBRESIA_GENERAL_SIN_ROL: no se encontro un rol vigente que requiera completar la membresia'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT id INTO v_persona_id FROM persona
  WHERE usuario_id = auth.uid() AND iglesia_id = v_iglesia_id
    AND fecha_eliminacion IS NULL
    AND (membresia_completada = false OR btrim(primer_nombre) = '' OR btrim(primer_apellido) = '');

  IF p_paso = 1 THEN
    IF v_persona_id IS NULL THEN
      IF EXISTS (
        SELECT 1 FROM persona
        WHERE usuario_id = auth.uid() AND membresia_completada = true AND fecha_eliminacion IS NULL
          AND btrim(primer_nombre) <> '' AND btrim(primer_apellido) <> ''
      ) THEN
        RAISE EXCEPTION 'MEMBRESIA_YA_COMPLETADA: ya existe una persona para este usuario' USING ERRCODE = 'P0001';
      END IF;

      INSERT INTO persona (iglesia_id, usuario_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
                            sexo, membresia_completada, membresia_paso_actual)
      VALUES (v_iglesia_id, auth.uid(), p_datos->>'primer_nombre', p_datos->>'segundo_nombre',
              p_datos->>'primer_apellido', p_datos->>'segundo_apellido',
              (p_datos->>'sexo')::sexo_enum, false, 2);
    ELSE
      UPDATE persona SET
        primer_nombre = p_datos->>'primer_nombre',
        segundo_nombre = p_datos->>'segundo_nombre',
        primer_apellido = p_datos->>'primer_apellido',
        segundo_apellido = p_datos->>'segundo_apellido',
        sexo = (p_datos->>'sexo')::sexo_enum,
        membresia_completada = false,
        membresia_paso_actual = GREATEST(COALESCE(membresia_paso_actual, 1), 2)
      WHERE id = v_persona_id;
    END IF;
  ELSE
    IF v_persona_id IS NULL THEN
      RAISE EXCEPTION 'MEMBRESIA_BORRADOR_NO_ENCONTRADO: complete primero la pagina de datos personales'
        USING ERRCODE = 'P0001';
    END IF;

    UPDATE persona SET
      membresia_borrador = COALESCE(membresia_borrador, '{}'::jsonb) || p_datos,
      membresia_paso_actual = GREATEST(COALESCE(membresia_paso_actual, 1), p_paso + 1)
    WHERE id = v_persona_id;
  END IF;
END;
$function$


-- ===== public.fn_listar_estados() =====
CREATE OR REPLACE FUNCTION public.fn_listar_estados()
 RETURNS TABLE(id uuid, sigla character varying, nombre character varying)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT e.id, e.sigla, e.nombre
  FROM estado e
  WHERE e.activo AND e.fecha_eliminacion IS NULL
  ORDER BY e.orden;
$function$


-- ===== public.fn_mi_persona_id() =====
CREATE OR REPLACE FUNCTION public.fn_mi_persona_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT id FROM persona WHERE usuario_id = auth.uid() AND fecha_eliminacion IS NULL LIMIT 1;
$function$


-- ===== public.fn_mis_iglesias() =====
CREATE OR REPLACE FUNCTION public.fn_mis_iglesias()
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT i.id FROM iglesia i WHERE fn_es_super_admin()
  UNION
  SELECT i.id FROM iglesia i WHERE i.pastor_id = fn_mi_persona_id() AND i.fecha_eliminacion IS NULL
  UNION
  SELECT i.id FROM iglesia i WHERE i.supervisor_id = fn_mi_persona_id() AND i.fecha_eliminacion IS NULL
  UNION
  SELECT p.iglesia_id FROM persona p WHERE p.usuario_id = auth.uid() AND p.fecha_eliminacion IS NULL AND NOT private.fn_cuenta_apoyo_sin_cargo()
  UNION
  SELECT ur.iglesia_id FROM usuario_rol ur
  WHERE ur.usuario_id = auth.uid() AND ur.iglesia_id IS NOT NULL AND ur.fecha_eliminacion IS NULL;
$function$


-- ===== public.fn_mover_persona_red(p_persona_id uuid, p_casa_de_paz_destino_id uuid, p_motivo text, p_confirmar_cierre_cargos boolean, p_pin text) =====
CREATE OR REPLACE FUNCTION public.fn_mover_persona_red(p_persona_id uuid, p_casa_de_paz_destino_id uuid, p_motivo text, p_confirmar_cierre_cargos boolean DEFAULT false, p_pin text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_iglesia_id uuid;
  v_cdp_origen_id uuid;
  v_red_origen_id uuid;
  v_iglesia_destino uuid;
  v_red_destino_id uuid;
  v_cdp_destino_activa boolean;
  v_lider_vigente uuid;
  v_solicitud_id uuid;
  v_movimiento_id uuid;
  v_cargos_cerrados jsonb := '[]'::jsonb;
  v_tiene_cargos boolean;
begin
  if p_motivo is null or btrim(p_motivo) = '' then
    raise exception 'MOVIMIENTO_MOTIVO_OBLIGATORIO: hay que escribir el motivo del traslado' using errcode = 'P0001';
  end if;

  select p.iglesia_id into v_iglesia_id from persona p where p.id = p_persona_id and p.fecha_eliminacion is null;
  if v_iglesia_id is null then
    raise exception 'MOVIMIENTO_PERSONA_INEXISTENTE: la persona no existe' using errcode = 'P0001';
  end if;

  select cm.casa_de_paz_id into v_cdp_origen_id
  from casa_de_paz_membresia cm
  where cm.persona_id = p_persona_id and cm.es_principal
    and cm.fecha_fin is null and cm.fecha_eliminacion is null;
  if v_cdp_origen_id is null then
    raise exception 'MOVIMIENTO_SIN_CDP_ORIGEN: la persona no tiene una Casa de Paz principal vigente; no hay Red de origen para trasladar'
      using errcode = 'P0001';
  end if;

  select cr.red_id into v_red_origen_id
  from casa_de_paz_red cr
  where cr.casa_de_paz_id = v_cdp_origen_id and cr.fecha_fin is null and cr.fecha_eliminacion is null;
  if v_red_origen_id is null then
    raise exception 'MOVIMIENTO_RED_ORIGEN_NO_ENCONTRADA: la Casa de Paz actual de la persona no tiene Red vigente' using errcode = 'P0001';
  end if;

  select cdp.iglesia_id, cr.red_id, cdp.activo
  into v_iglesia_destino, v_red_destino_id, v_cdp_destino_activa
  from casa_de_paz cdp
  join casa_de_paz_red cr on cr.casa_de_paz_id = cdp.id and cr.fecha_fin is null and cr.fecha_eliminacion is null
  where cdp.id = p_casa_de_paz_destino_id and cdp.fecha_eliminacion is null;

  if v_red_destino_id is null then
    raise exception 'MOVIMIENTO_CDP_DESTINO_INVALIDA: la Casa de Paz de destino no existe o no tiene Red vigente' using errcode = 'P0001';
  end if;
  if not v_cdp_destino_activa then
    raise exception 'MOVIMIENTO_CDP_DESTINO_INACTIVA: la Casa de Paz de destino esta inactiva' using errcode = 'P0001';
  end if;
  if v_iglesia_destino is distinct from v_iglesia_id then
    raise exception 'MOVIMIENTO_ENTRE_IGLESIAS_NO_PERMITIDO: no hay traslado de persona entre Iglesias distintas sin un proceso especifico'
      using errcode = 'P0001';
  end if;
  if v_red_destino_id = v_red_origen_id then
    raise exception 'MOVIMIENTO_MISMA_RED: la persona ya pertenece a esa Red' using errcode = 'P0001';
  end if;

  if not (fn_es_operativo_en(v_iglesia_id) or fn_es_pastor_en(v_iglesia_id) or fn_es_lider_de_red(v_red_origen_id)) then
    raise exception 'MOVIMIENTO_SIN_PERMISO: se requiere ser Lider de la Red de origen, o Pastor/Supervisor' using errcode = 'P0001';
  end if;

  select coalesce(jsonb_agg(x), '[]'::jsonb) into v_cargos_cerrados from (
    select jsonb_build_object('ambito', 'RED', 'entidad', r.nombre, 'cargo_codigo', c.codigo, 'cargo_nombre', c.nombre) as x
    from red_cargo rc join cargo c on c.id = rc.cargo_id join red r on r.id = rc.red_id
    where rc.persona_id = p_persona_id and rc.red_id = v_red_origen_id
      and rc.fecha_fin is null and rc.fecha_eliminacion is null
    union all
    select jsonb_build_object('ambito', 'CDP', 'entidad', fn_etiqueta_cdp(cd.id), 'cargo_codigo', c.codigo, 'cargo_nombre', c.nombre)
    from casa_de_paz_cargo cc join cargo c on c.id = cc.cargo_id join casa_de_paz cd on cd.id = cc.casa_de_paz_id
    where cc.persona_id = p_persona_id and cc.casa_de_paz_id = v_cdp_origen_id
      and cc.fecha_fin is null and cc.fecha_eliminacion is null
  ) sub;

  v_tiene_cargos := jsonb_array_length(v_cargos_cerrados) > 0;
  if v_tiene_cargos and not p_confirmar_cierre_cargos then
    raise exception 'MOVIMIENTO_CARGOS_VIGENTES: la persona tiene % cargo(s) vigente(s) en la Red/Casa de Paz de origen que se cerraran con el traslado; confirme para continuar',
      jsonb_array_length(v_cargos_cerrados) using errcode = 'P0001';
  end if;

  if fn_es_supervisor_en(v_iglesia_id) and not fn_es_lider_de_red(v_red_origen_id) then
    select rc.persona_id into v_lider_vigente
    from red_cargo rc join cargo c on c.id = rc.cargo_id
    where rc.red_id = v_red_origen_id and c.codigo = 'LIDER_RED' and rc.fecha_fin is null and rc.fecha_eliminacion is null
    limit 1;
    if v_lider_vigente is not null then
      insert into solicitud_estructura (iglesia_id, red_id, tipo, payload, solicitante_persona_id)
      values (v_iglesia_id, v_red_origen_id, 'MOVER_PERSONA_RED',
        jsonb_build_object('persona_id', p_persona_id, 'casa_de_paz_destino_id', p_casa_de_paz_destino_id,
          'motivo', p_motivo, 'confirmar_cierre_cargos', p_confirmar_cierre_cargos),
        fn_mi_persona_id())
      returning id into v_solicitud_id;
      perform fn_crear_notificacion(v_lider_vigente, 'SOLICITUD_ESTRUCTURA', 'Solicitud de traslado a otra Red',
        'El Supervisor pidió trasladar a una persona de tu Red hacia otra Red. Requiere tu autorización.',
        'solicitud_estructura', v_solicitud_id);
      return null;
    end if;
  end if;

  perform fn_exigir_pin(p_pin);

  update casa_de_paz_membresia
  set fecha_fin = current_date
  where persona_id = p_persona_id and casa_de_paz_id = v_cdp_origen_id
    and es_principal and fecha_fin is null and fecha_eliminacion is null;

  insert into casa_de_paz_membresia (iglesia_id, casa_de_paz_id, persona_id, es_principal, fecha_inicio)
  values (v_iglesia_id, p_casa_de_paz_destino_id, p_persona_id, true, current_date);

  if v_tiene_cargos then
    update red_cargo set fecha_fin = current_date
    where persona_id = p_persona_id and red_id = v_red_origen_id and fecha_fin is null and fecha_eliminacion is null;

    update casa_de_paz_cargo set fecha_fin = current_date
    where persona_id = p_persona_id and casa_de_paz_id = v_cdp_origen_id and fecha_fin is null and fecha_eliminacion is null;
  end if;

  insert into movimiento_red_persona (
    iglesia_id, persona_id, red_origen_id, casa_de_paz_origen_id,
    red_destino_id, casa_de_paz_destino_id, motivo, cargos_finalizados
  ) values (
    v_iglesia_id, p_persona_id, v_red_origen_id, v_cdp_origen_id,
    v_red_destino_id, p_casa_de_paz_destino_id, p_motivo, v_cargos_cerrados
  ) returning id into v_movimiento_id;

  return v_movimiento_id;
end;
$function$


-- ===== public.fn_obtener_persona_para_membresia(p_persona_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_obtener_persona_para_membresia(p_persona_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_iglesia_id uuid; v_result jsonb;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM persona WHERE id = p_persona_id AND fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN RAISE EXCEPTION 'MEMBRESIA_PERSONA_INVALIDA: la persona no existe' USING ERRCODE='P0001'; END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al modulo de Afirmacion en esta iglesia' USING ERRCODE='P0001';
  END IF;

  SELECT jsonb_build_object(
    'persona_id', p.id,
    'primer_nombre', p.primer_nombre, 'segundo_nombre', COALESCE(p.segundo_nombre,''),
    'primer_apellido', p.primer_apellido, 'segundo_apellido', COALESCE(p.segundo_apellido,''),
    'sexo', COALESCE(p.sexo::text,''), 'fecha_nacimiento', COALESCE(p.fecha_nacimiento::text,''),
    'ci', COALESCE(p.ci,''), 'ci_no_recuerda', COALESCE(p.ci_no_recuerda,false), 'correo', COALESCE(p.correo,''),
    'estado_civil', COALESCE(pd.estado_civil::text,''), 'ocupacion', COALESCE(pd.ocupacion,''),
    'grado_instruccion', COALESCE(pd.grado_instruccion::text,''), 'discipulado_nivel', COALESCE(pd.discipulado_nivel::text,''),
    'telefono', COALESCE((SELECT t.numero FROM telefono_asignacion ta JOIN telefono t ON t.id=ta.telefono_id
      WHERE ta.persona_id=p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL AND t.fecha_eliminacion IS NULL LIMIT 1),''),
    'direccion', COALESCE((SELECT d.calle FROM direccion_asignacion da JOIN direccion d ON d.id=da.direccion_id
      WHERE da.persona_id=p.id AND da.es_principal AND da.fecha_eliminacion IS NULL AND d.fecha_eliminacion IS NULL LIMIT 1),''),
    'motivo_llegada_id', COALESCE((SELECT pl.motivo_llegada_id::text FROM persona_llegada pl
      WHERE pl.persona_id=p.id AND pl.fecha_eliminacion IS NULL ORDER BY pl.fecha_creacion DESC LIMIT 1),''),
    'invitador_persona_id', COALESCE((SELECT pl.invitado_por_id::text FROM persona_llegada pl
      WHERE pl.persona_id=p.id AND pl.fecha_eliminacion IS NULL ORDER BY pl.fecha_creacion DESC LIMIT 1),''),
    'invitador_nombre', COALESCE((SELECT CASE WHEN pl.invitado_por_id IS NOT NULL
        THEN (SELECT fn_nombre_completo(pi) FROM persona pi WHERE pi.id=pl.invitado_por_id)
        ELSE COALESCE(pl.invitado_por_txt,'') END
      FROM persona_llegada pl WHERE pl.persona_id=p.id AND pl.fecha_eliminacion IS NULL ORDER BY pl.fecha_creacion DESC LIMIT 1),''),
    'invitador_es_libre', COALESCE((SELECT (pl.invitado_por_id IS NULL AND pl.invitado_por_txt IS NOT NULL)
      FROM persona_llegada pl WHERE pl.persona_id=p.id AND pl.fecha_eliminacion IS NULL ORDER BY pl.fecha_creacion DESC LIMIT 1), false),
    'casa_de_paz_id', COALESCE((SELECT cm.casa_de_paz_id::text FROM casa_de_paz_membresia cm
      WHERE cm.persona_id=p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL LIMIT 1),''),
    'casa_de_paz_nombre', COALESCE((SELECT fn_etiqueta_cdp(cm.casa_de_paz_id) FROM casa_de_paz_membresia cm
      WHERE cm.persona_id=p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL LIMIT 1),'')
  ) INTO v_result
  FROM persona p LEFT JOIN persona_detalle pd ON pd.persona_id=p.id WHERE p.id=p_persona_id;
  RETURN v_result;
END;
$function$


-- ===== public.fn_persona_ficha(p_persona_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_persona_ficha(p_persona_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_resultado JSONB;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM persona WHERE id = p_persona_id AND fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'PERSONA_NO_ENCONTRADA' USING ERRCODE = 'P0001';
  END IF;
  IF v_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'IGLESIA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  SELECT jsonb_build_object(
    'persona', (
      SELECT jsonb_build_object(
        'id', p.id, 'iglesia_id', p.iglesia_id,
        'primer_nombre', p.primer_nombre, 'segundo_nombre', p.segundo_nombre,
        'primer_apellido', p.primer_apellido, 'segundo_apellido', p.segundo_apellido,
        'apellido_casada', p.apellido_casada, 'mostrar_apellido_casada', p.mostrar_apellido_casada,
        'nombre_completo', fn_nombre_completo(p),
        'sexo', p.sexo, 'fecha_nacimiento', p.fecha_nacimiento,
        'edad', CASE WHEN p.fecha_nacimiento IS NULL THEN NULL ELSE EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END,
        'ci', p.ci, 'correo', p.correo, 'oculto', p.oculto,
        'sugerencia_apellido_casada', fn_sugerir_apellido_casada(p.id)
      )
      FROM persona p WHERE p.id = p_persona_id
    ),
    'detalle', (
      SELECT jsonb_build_object(
        'nacimiento_ciudad', pd.nacimiento_ciudad, 'estado_civil', pd.estado_civil,
        'grado_instruccion', pd.grado_instruccion, 'ocupacion', pd.ocupacion,
        'fecha_bautizo', pd.fecha_bautizo, 'fecha_retiro', pd.fecha_retiro,
        'discipulado_nivel', pd.discipulado_nivel
      )
      FROM persona_detalle pd WHERE pd.persona_id = p_persona_id AND pd.fecha_eliminacion IS NULL
    ),
    'direcciones', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'asignacion_id', da.id, 'direccion_id', d.id,
        'ciudad', d.ciudad, 'zona', d.zona, 'anillo', d.anillo, 'calle', d.calle,
        'numero', d.numero, 'referencia', d.referencia, 'url_gps', d.url_gps,
        'observaciones', d.observaciones, 'es_principal', da.es_principal, 'activo', da.activo
      ) ORDER BY da.es_principal DESC, da.fecha_creacion)
      FROM direccion_asignacion da JOIN direccion d ON d.id = da.direccion_id
      WHERE da.persona_id = p_persona_id AND da.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    'telefonos', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'asignacion_id', ta.id, 'telefono_id', t.id,
        'tipo_codigo', tt.codigo, 'tipo_nombre', tt.nombre,
        'numero', t.numero, 'observaciones', t.observaciones,
        'es_principal', ta.es_principal, 'activo', ta.activo
      ) ORDER BY ta.es_principal DESC, ta.fecha_creacion)
      FROM telefono_asignacion ta
      JOIN telefono t ON t.id = ta.telefono_id
      JOIN tipo_telefono tt ON tt.id = t.tipo_telefono_id
      WHERE ta.persona_id = p_persona_id AND ta.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    'llegadas', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', pl.id, 'motivo_codigo', ml.codigo, 'motivo_nombre', ml.nombre,
        'fecha_ingreso', pl.fecha_ingreso,
        'invitado_por_id', pl.invitado_por_id,
        'invitado_por_nombre', (SELECT fn_nombre_completo(ip) FROM persona ip WHERE ip.id = pl.invitado_por_id),
        'invitado_por_txt', pl.invitado_por_txt, 'comentarios', pl.comentarios
      ) ORDER BY pl.fecha_ingreso DESC)
      FROM persona_llegada pl JOIN motivo_llegada ml ON ml.id = pl.motivo_llegada_id
      WHERE pl.persona_id = p_persona_id AND pl.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    'familia', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', f.id, 'familiar_id', fp.id, 'familiar_nombre', fn_nombre_completo(fp),
        'tipo_codigo', tr.codigo, 'tipo_nombre', tr.nombre
      ) ORDER BY tr.orden)
      FROM familia f
      JOIN persona fp ON fp.id = f.familiar_id
      JOIN tipo_relacion tr ON tr.id = f.tipo_relacion_id
      WHERE f.persona_id = p_persona_id AND f.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    'referencias_familiares', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', rf.id, 'nombre_familiar', rf.nombre_familiar,
        'tipo_codigo', tr.codigo, 'tipo_nombre', tr.nombre
      ) ORDER BY tr.orden)
      FROM referencia_familiar rf JOIN tipo_relacion tr ON tr.id = rf.tipo_relacion_id
      WHERE rf.persona_id = p_persona_id AND rf.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    'estado_actual', (
      SELECT jsonb_build_object('sigla', e.sigla, 'nombre', e.nombre, 'fecha_inicio', pe.fecha_inicio)
      FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
      WHERE pe.persona_id = p_persona_id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL
    ),
    'casa_de_paz', (
      SELECT jsonb_build_object('id', cdp.id, 'etiqueta', fn_etiqueta_cdp(cdp.id), 'red_id', r.id, 'red_nombre', r.nombre)
      FROM casa_de_paz_membresia cm
      JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
      LEFT JOIN casa_de_paz_red cr ON cr.casa_de_paz_id = cdp.id AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
      LEFT JOIN red r ON r.id = cr.red_id
      WHERE cm.persona_id = p_persona_id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
      LIMIT 1
    ),
    'cargos', COALESCE((
      SELECT jsonb_agg(x) FROM (
        SELECT jsonb_build_object('ambito', 'IGLESIA', 'entidad', i.nombre, 'cargo_codigo', c.codigo, 'cargo_nombre', c.nombre) AS x
        FROM persona_cargo pc JOIN cargo c ON c.id = pc.cargo_id JOIN iglesia i ON i.id = pc.iglesia_id
        WHERE pc.persona_id = p_persona_id AND pc.fecha_fin IS NULL AND pc.fecha_eliminacion IS NULL
        UNION ALL
        SELECT jsonb_build_object('ambito', 'RED', 'entidad', r.nombre, 'cargo_codigo', c.codigo, 'cargo_nombre', c.nombre)
        FROM red_cargo rc JOIN cargo c ON c.id = rc.cargo_id JOIN red r ON r.id = rc.red_id
        WHERE rc.persona_id = p_persona_id AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
        UNION ALL
        SELECT jsonb_build_object('ambito', 'CDP', 'entidad', fn_etiqueta_cdp(cd.id), 'cargo_codigo', c.codigo, 'cargo_nombre', c.nombre)
        FROM casa_de_paz_cargo cc JOIN cargo c ON c.id = cc.cargo_id JOIN casa_de_paz cd ON cd.id = cc.casa_de_paz_id
        WHERE cc.persona_id = p_persona_id AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
      ) sub
    ), '[]'::jsonb),
    'ministerios', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'participante_id', mp.id, 'ministerio_id', m.id, 'nombre', m.nombre, 'es_lider', mp.es_lider
      ) ORDER BY mp.es_lider DESC, m.nombre)
      FROM ministerio_persona mp JOIN ministerio m ON m.id = mp.ministerio_id
      WHERE mp.persona_id = p_persona_id AND mp.fecha_fin IS NULL AND mp.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    'evangelismo', (
      SELECT jsonb_build_object(
        'fecha', ev.fecha,
        'tipo_evangelismo_nombre', te.nombre,
        'evangelizado_por_nombre', (SELECT fn_nombre_completo(ep) FROM persona ep WHERE ep.id = ev.evangelizado_por_id),
        'casa_de_paz_etiqueta', fn_etiqueta_cdp(ev.casa_de_paz_id)
      )
      FROM evangelismo ev
      LEFT JOIN tipo_evangelismo te ON te.id = ev.tipo_evangelismo_id
      WHERE ev.persona_id = p_persona_id AND ev.fecha_eliminacion IS NULL
      ORDER BY ev.fecha ASC LIMIT 1
    ),
    'milagros', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', pm.id, 'categoria', pm.categoria, 'detalle', pm.detalle, 'fecha', pm.fecha
      ) ORDER BY pm.fecha DESC)
      FROM persona_milagro pm
      WHERE pm.persona_id = p_persona_id AND pm.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    -- KAN-408: los 4 grupos que faltaban del formulario de 10 pasos.
    'discipulados', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', pdis.id, 'tipo_discipulado_id', td.id, 'tipo_discipulado_nombre', td.nombre,
        'anio', pdis.anio, 'mes', pdis.mes, 'dia', pdis.dia, 'precision_fecha', pdis.precision_fecha
      ) ORDER BY td.orden)
      FROM persona_discipulado pdis JOIN tipo_discipulado td ON td.id = pdis.tipo_discipulado_id
      WHERE pdis.persona_id = p_persona_id AND pdis.fecha_eliminacion IS NULL
    ), '[]'::jsonb),
    'seminario', (
      SELECT jsonb_build_object('id', ps.id, 'anio', ps.anio, 'mes', ps.mes, 'dia', ps.dia, 'precision_fecha', ps.precision_fecha)
      FROM persona_seminario ps WHERE ps.persona_id = p_persona_id AND ps.fecha_eliminacion IS NULL
    ),
    'universidad', (
      SELECT jsonb_build_object('id', pu.id, 'anio', pu.anio, 'mes', pu.mes, 'dia', pu.dia, 'precision_fecha', pu.precision_fecha)
      FROM persona_universidad_rey_jesus pu WHERE pu.persona_id = p_persona_id AND pu.fecha_eliminacion IS NULL
    ),
    'mentor', (
      SELECT jsonb_build_object('id', pm.id, 'mentor_nombre_txt', pm.mentor_nombre_txt, 'mentor_es_miembro', pm.mentor_es_miembro)
      FROM persona_mentor pm WHERE pm.persona_id = p_persona_id AND pm.fecha_eliminacion IS NULL
    ),
    'censo', (
      SELECT jsonb_build_object(
        'efesio_tipo', pcm.efesio_tipo, 'rango_miembro', pcm.rango_miembro,
        'cargo_ministro', pcm.cargo_ministro, 'cargo_anciano', pcm.cargo_anciano, 'cargo_diacono', pcm.cargo_diacono,
        'cargo_mentor', pcm.cargo_mentor, 'cargo_sub_mentor', pcm.cargo_sub_mentor,
        'cargo_lider_cdp', pcm.cargo_lider_cdp, 'cargo_sublider_cdp', pcm.cargo_sublider_cdp,
        'cargo_lider_ministerio', pcm.cargo_lider_ministerio
      )
      FROM persona_censo_membresia pcm WHERE pcm.persona_id = p_persona_id AND pcm.fecha_eliminacion IS NULL
    )
  ) INTO v_resultado;

  RETURN v_resultado;
END;
$function$


-- ===== public.fn_persona_normalizar() =====
CREATE OR REPLACE FUNCTION public.fn_persona_normalizar()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.correo IS NOT NULL THEN
    NEW.correo := lower(btrim(NEW.correo));
    IF NEW.correo = '' THEN NEW.correo := NULL; END IF;
  END IF;

  IF NEW.apellido_casada IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM persona_detalle
    WHERE persona_id = NEW.id AND estado_civil = 'CASADO' AND fecha_eliminacion IS NULL
  ) THEN
    RAISE EXCEPTION 'APELLIDO_CASADA_SIN_MATRIMONIO: apellido_casada requiere estado_civil = CASADO'
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$


-- ===== public.fn_persona_por_correo_cuenta(p_correo text) =====
CREATE OR REPLACE FUNCTION public.fn_persona_por_correo_cuenta(p_correo text)
 RETURNS TABLE(id uuid, nombre text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select p.id, public.fn_nombre_completo(p)
  from auth.users u
  join public.persona p on p.usuario_id = u.id and p.fecha_eliminacion is null
  where lower(u.email) = lower(p_correo)
  limit 1;
$function$


-- ===== public.fn_puede_administrar_sede_grupo(p_sede uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_administrar_sede_grupo(p_sede uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT private.fn_puede_administrar_sede_grupo(p_sede);
$function$


-- ===== public.fn_puede_asignar_rol_en(p_iglesia_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_asignar_rol_en(p_iglesia_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p_iglesia_id IN (SELECT fn_mis_iglesias())
    OR EXISTS (
      SELECT 1 FROM iglesia x
      WHERE fn_son_madre_satelite_vigente(p_iglesia_id, x.id) AND x.id IN (SELECT fn_mis_iglesias())
    );
$function$


-- ===== public.fn_puede_editar_reporte_cdp(p_reporte_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_editar_reporte_cdp(p_reporte_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    (
      fn_es_super_admin()
      or (
        r.fecha_creacion::date >= current_date - fn_criterio(r.iglesia_id, 'DIAS_LIMITE_EDICION_REPORTE_CDP')::int
        and (fn_es_lider_cdp(r.casa_de_paz_id) or fn_es_sublider_cdp(r.casa_de_paz_id))
      )
      or (
        r.fecha_creacion::date >= current_date - fn_criterio(r.iglesia_id, 'DIAS_LIMITE_EDICION_REPORTE_RED')::int
        and exists (
          select 1 from casa_de_paz_red cdr
          where cdr.casa_de_paz_id = r.casa_de_paz_id
            and cdr.fecha_fin is null and cdr.fecha_eliminacion is null
            and fn_es_lider_de_red(cdr.red_id)
        )
      )
      or (
        r.fecha_creacion::date >= current_date - fn_criterio(r.iglesia_id, 'DIAS_LIMITE_EDICION_REPORTE_RED')::int
        and (fn_es_pastor_en(r.iglesia_id) or fn_es_supervisor_en(r.iglesia_id))
      )
      or exists (
        select 1 from reporte_autorizacion_edicion a
        where a.reporte_id = r.id
          and a.autorizado_por = auth.uid()
          and a.fecha_creacion >= now() - interval '15 minutes'
      )
    )
  from casa_de_paz_reporte r
  where r.id = p_reporte_id and r.fecha_eliminacion is null;
$function$


-- ===== public.fn_puede_gestionar_afirmacion(p_iglesia_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_gestionar_afirmacion(p_iglesia_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT fn_es_super_admin()
    OR fn_es_operativo_en(p_iglesia_id)
    OR fn_es_pastor_en(p_iglesia_id)
    OR fn_es_lider_afirmacion_en(p_iglesia_id)
    OR fn_es_colaborador_activo_en(p_iglesia_id, 'AFIRMACION');
$function$


-- ===== public.fn_puede_invitar(p_iglesia_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_invitar(p_iglesia_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT fn_es_super_admin() OR (p_iglesia_id IS NOT NULL AND (fn_es_operativo_en(p_iglesia_id) OR fn_es_pastor_en(p_iglesia_id)));
$function$


-- ===== public.fn_puede_reportar_cdp(p_casa_de_paz_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_reportar_cdp(p_casa_de_paz_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    fn_es_operativo_en((SELECT iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id))
    OR fn_es_pastor_en((SELECT iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id))
    OR fn_es_lider_cdp(p_casa_de_paz_id)
    OR fn_es_sublider_cdp(p_casa_de_paz_id);
$function$


-- ===== public.fn_puede_ver_cdp(p_casa_de_paz_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_ver_cdp(p_casa_de_paz_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.casa_de_paz cdp
    where cdp.id = p_casa_de_paz_id
      and (
        public.fn_es_super_admin()
        or public.fn_es_pastor_en(cdp.iglesia_id)
        or public.fn_es_operativo_en(cdp.iglesia_id)
        or public.fn_es_lider_departamento(cdp.iglesia_id, 'EVANGELISMO')
        or public.fn_es_lider_cdp(cdp.id)
        or public.fn_es_sublider_cdp(cdp.id)
        or exists (
          select 1
          from public.casa_de_paz_red cdr
          where cdr.casa_de_paz_id = cdp.id
            and cdr.fecha_fin is null
            and cdr.fecha_eliminacion is null
            and public.fn_es_lider_de_red(cdr.red_id)
        )
        or public.fn_es_operativo_en_o_par_satelite(cdp.iglesia_id)
      )
  );
$function$


-- ===== public.fn_puede_ver_confidencial(p_persona_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_ver_confidencial(p_persona_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    NOT fn_es_dato_confidencial(p_persona_id)
    OR fn_es_super_admin()
    OR fn_es_pastor_en((SELECT iglesia_id FROM persona WHERE id = p_persona_id));
$function$


-- ===== public.fn_puede_ver_red(p_red_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_puede_ver_red(p_red_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.red r
    where r.id = p_red_id
      and (
        public.fn_es_super_admin()
        or public.fn_es_pastor_en(r.iglesia_id)
        or public.fn_es_operativo_en(r.iglesia_id)
        or public.fn_es_lider_departamento(r.iglesia_id, 'EVANGELISMO')
        or public.fn_es_lider_de_red(r.id)
        or exists (
          select 1
          from public.casa_de_paz_red cdr
          join public.casa_de_paz_cargo cc
            on cc.casa_de_paz_id = cdr.casa_de_paz_id
          join public.cargo ca on ca.id = cc.cargo_id
          where cdr.red_id = r.id
            and cdr.fecha_fin is null
            and cdr.fecha_eliminacion is null
            and cc.persona_id = public.fn_mi_persona_id()
            and ca.codigo in ('LIDER_CDP', 'SUBLIDER_CDP')
            and cc.fecha_fin is null
            and cc.fecha_eliminacion is null
        )
        or public.fn_es_operativo_en_o_par_satelite(r.iglesia_id)
      )
  );
$function$


-- ===== public.fn_recalcular_estados_cdp_reporte(p_reporte_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_recalcular_estados_cdp_reporte(p_reporte_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_cdp_id uuid;
  v_iglesia_id uuid;
  v_fecha_reunion date;
  v_umbral_ausencias int;
  v_umbral_visitas int;
  v_dias_abandono int;
  v_estado_sim_id uuid;
  v_estado_cre_id uuid;
  v_estado_re_cdp_id uuid;
  v_estado_abandono_id uuid;
  v_reportes_recientes uuid[];
  v_miembro record;
  v_estado_activo_sigla text;
  v_asistio boolean;
  v_ultima_asistencia date;
  v_dias_sin_asistir int;
  v_tuvo_cre boolean;
  v_tuvo_nc_re boolean;      -- antecedente NC o RE de iglesia (obligatorio para CRE)
  v_primera_historia date;   -- inicio del primer NC/NC_CDP/RE/RE_CDP (base del conteo)
  v_asistencias_acumuladas int;
  v_ausencias_consecutivas int;
BEGIN
  SELECT r.casa_de_paz_id, r.iglesia_id, r.fecha_reunion
  INTO v_cdp_id, v_iglesia_id, v_fecha_reunion
  FROM public.casa_de_paz_reporte r
  WHERE r.id = p_reporte_id AND r.fecha_eliminacion IS NULL;

  IF v_cdp_id IS NULL OR NOT public.fn_puede_ver_cdp(v_cdp_id) THEN
    RETURN;
  END IF;

  v_umbral_ausencias := greatest(1, coalesce(public.fn_criterio(v_iglesia_id, 'AUSENCIAS_SIMPATIZANTE')::int, 3));
  v_umbral_visitas := greatest(1, coalesce(public.fn_criterio(v_iglesia_id, 'VISITAS_PARA_CRE')::int, 3));
  v_dias_abandono := greatest(1, coalesce(public.fn_criterio(v_iglesia_id, 'DIAS_PARA_ABANDONO')::int, 60));

  SELECT id INTO v_estado_sim_id FROM public.estado WHERE sigla = 'SIM' AND fecha_eliminacion IS NULL;
  SELECT id INTO v_estado_cre_id FROM public.estado WHERE sigla = 'CRE' AND fecha_eliminacion IS NULL;
  SELECT id INTO v_estado_re_cdp_id FROM public.estado WHERE sigla = 'RE_CDP' AND fecha_eliminacion IS NULL;
  SELECT id INTO v_estado_abandono_id FROM public.estado WHERE sigla = 'ABANDONO' AND fecha_eliminacion IS NULL;
  IF v_estado_sim_id IS NULL OR v_estado_cre_id IS NULL THEN
    RETURN;
  END IF;

  SELECT array_agg(id ORDER BY fecha_reunion DESC, fecha_creacion DESC)
  INTO v_reportes_recientes
  FROM (
    SELECT id, fecha_reunion, fecha_creacion
    FROM public.casa_de_paz_reporte
    WHERE casa_de_paz_id = v_cdp_id AND fecha_eliminacion IS NULL
    ORDER BY fecha_reunion DESC, fecha_creacion DESC
    LIMIT v_umbral_ausencias
  ) x;

  FOR v_miembro IN
    SELECT cm.persona_id
    FROM public.casa_de_paz_membresia cm
    WHERE cm.casa_de_paz_id = v_cdp_id
      AND cm.es_principal
      AND cm.fecha_fin IS NULL
      AND cm.fecha_eliminacion IS NULL
  LOOP
    SELECT e.sigla INTO v_estado_activo_sigla
    FROM public.persona_estado pe
    JOIN public.estado e ON e.id = pe.estado_id
    WHERE pe.persona_id = v_miembro.persona_id
      AND pe.fecha_fin IS NULL
      AND pe.fecha_eliminacion IS NULL
    ORDER BY pe.fecha_inicio DESC
    LIMIT 1;

    SELECT EXISTS (
      SELECT 1
      FROM public.casa_de_paz_asistencia a
      WHERE a.reporte_id = p_reporte_id
        AND a.persona_id = v_miembro.persona_id
        AND a.fecha_eliminacion IS NULL
    ) INTO v_asistio;

    -- Última asistencia válida a cualquier Casa de Paz de la iglesia.
    SELECT max(r2.fecha_reunion)
    INTO v_ultima_asistencia
    FROM public.casa_de_paz_asistencia a2
    JOIN public.casa_de_paz_reporte r2 ON r2.id = a2.reporte_id
    WHERE a2.persona_id = v_miembro.persona_id
      AND a2.fecha_eliminacion IS NULL
      AND r2.fecha_eliminacion IS NULL
      AND r2.iglesia_id = v_iglesia_id;

    v_dias_sin_asistir := CASE
      WHEN v_ultima_asistencia IS NULL THEN NULL
      ELSE current_date - v_ultima_asistencia
    END;

    -- Antecedentes en el historial de estados.
    -- Para ser CRE se exige al menos un NC o RE de iglesia: NC_CDP/RE_CDP
    -- solos NO alcanzan (son estados de Casa de Paz).
    SELECT
      EXISTS (
        SELECT 1
        FROM public.persona_estado pe2
        JOIN public.estado e2 ON e2.id = pe2.estado_id
        WHERE pe2.persona_id = v_miembro.persona_id
          AND pe2.fecha_eliminacion IS NULL
          AND e2.sigla = 'CRE'
      ),
      EXISTS (
        SELECT 1
        FROM public.persona_estado pe3
        JOIN public.estado e3 ON e3.id = pe3.estado_id
        WHERE pe3.persona_id = v_miembro.persona_id
          AND pe3.fecha_eliminacion IS NULL
          AND e3.sigla IN ('NC', 'RE')
      ),
      (
        SELECT min(pe4.fecha_inicio)
        FROM public.persona_estado pe4
        JOIN public.estado e4 ON e4.id = pe4.estado_id
        WHERE pe4.persona_id = v_miembro.persona_id
          AND pe4.fecha_eliminacion IS NULL
          AND e4.sigla IN ('NC', 'NC_CDP', 'RE', 'RE_CDP')
      )
    INTO v_tuvo_cre, v_tuvo_nc_re, v_primera_historia;

    -- Asistencias acumuladas en su CdP principal desde su primer NC/RE
    -- (cualquiera de sus variantes CdP).
    IF v_primera_historia IS NOT NULL THEN
      SELECT count(DISTINCT r5.id)::int
      INTO v_asistencias_acumuladas
      FROM public.casa_de_paz_asistencia a5
      JOIN public.casa_de_paz_reporte r5 ON r5.id = a5.reporte_id
      WHERE a5.persona_id = v_miembro.persona_id
        AND a5.fecha_eliminacion IS NULL
        AND r5.fecha_eliminacion IS NULL
        AND r5.casa_de_paz_id = v_cdp_id
        AND r5.fecha_reunion >= v_primera_historia
        AND r5.fecha_reunion <= v_fecha_reunion;
    ELSE
      v_asistencias_acumuladas := 0;
    END IF;

    IF v_asistio THEN
      -- ABANDONO que vuelve: pasa a RE_CDP en esta reunión.
      IF v_estado_activo_sigla = 'ABANDONO' THEN
        IF v_estado_re_cdp_id IS NOT NULL THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'RE_CDP', current_date,
            'Volvió a asistir después de un abandono', true
          );
        END IF;

      -- SIM que vuelve: solo recupera CRE si ya fue Creyente, o si ya tenía
      -- antecedente NC o RE de iglesia y alcanzó las asistencias acumuladas.
      ELSIF v_estado_activo_sigla = 'SIM' THEN
        IF v_tuvo_cre THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'CRE', current_date,
            'Volvió a asistir a su Casa de Paz', true
          );
        ELSIF v_tuvo_nc_re AND v_asistencias_acumuladas >= v_umbral_visitas THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'CRE', current_date,
            format('%s asistencias acumuladas en su Casa de Paz', v_asistencias_acumuladas), true
          );
        END IF;

      -- NC/NC_CDP que asiste: pasa a RE_CDP, salvo que ya complete las
      -- asistencias acumuladas para Creyente.
      ELSIF v_estado_activo_sigla IN ('NC', 'NC_CDP') THEN
        IF v_tuvo_nc_re AND v_asistencias_acumuladas >= v_umbral_visitas THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'CRE', current_date,
            format('%s asistencias acumuladas en su Casa de Paz', v_asistencias_acumuladas), true
          );
        ELSIF v_estado_re_cdp_id IS NOT NULL THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'RE_CDP', current_date,
            'Asistió a Casa de Paz', true
          );
        END IF;

      -- RE/RE_CDP: recupera CRE si ya fue Creyente o si completa las
      -- asistencias acumuladas con antecedente NC/RE.
      ELSIF v_estado_activo_sigla IN ('RE', 'RE_CDP') THEN
        IF v_tuvo_cre THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'CRE', current_date,
            'Volvió a asistir a su Casa de Paz', true
          );
        ELSIF v_tuvo_nc_re AND v_asistencias_acumuladas >= v_umbral_visitas THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'CRE', current_date,
            format('%s asistencias acumuladas en su Casa de Paz', v_asistencias_acumuladas), true
          );
        END IF;
      END IF;

    ELSE
      -- No asistió a este reporte.
      IF v_estado_abandono_id IS NOT NULL
         AND v_estado_activo_sigla IS DISTINCT FROM 'ABANDONO'
         AND v_ultima_asistencia IS NOT NULL
         AND v_dias_sin_asistir >= v_dias_abandono THEN
        PERFORM public.fn_transicionar_estado(
          v_miembro.persona_id, 'ABANDONO', current_date,
          format('%s días sin asistir a su Casa de Paz', v_dias_sin_asistir), true
        );

      ELSIF v_estado_activo_sigla IS DISTINCT FROM 'ABANDONO'
        AND v_estado_activo_sigla IS DISTINCT FROM 'SIM'
        AND v_reportes_recientes IS NOT NULL
        AND array_length(v_reportes_recientes, 1) >= v_umbral_ausencias THEN

        SELECT count(*)
        INTO v_ausencias_consecutivas
        FROM unnest(v_reportes_recientes) AS rid
        WHERE NOT EXISTS (
          SELECT 1
          FROM public.casa_de_paz_asistencia a
          WHERE a.reporte_id = rid
            AND a.persona_id = v_miembro.persona_id
            AND a.fecha_eliminacion IS NULL
        );

        IF v_ausencias_consecutivas >= v_umbral_ausencias THEN
          PERFORM public.fn_transicionar_estado(
            v_miembro.persona_id, 'SIM', current_date,
            format('%s reuniones consecutivas sin asistir', v_ausencias_consecutivas), true
          );
        END IF;
      END IF;
    END IF;
  END LOOP;
END;
$function$


-- ===== public.fn_registrar_persona_afirmacion(p_datos jsonb, p_casa_de_paz_cargo_id uuid) =====
CREATE OR REPLACE FUNCTION public.fn_registrar_persona_afirmacion(p_datos jsonb, p_casa_de_paz_cargo_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_cargo        casa_de_paz_cargo;
  v_iglesia_id   uuid;
  v_persona_id   uuid;
BEGIN
  SELECT cc.* INTO v_cargo
  FROM casa_de_paz_cargo cc
  JOIN cargo c ON c.id = cc.cargo_id
  JOIN casa_de_paz cdp ON cdp.id = cc.casa_de_paz_id
  WHERE cc.id = p_casa_de_paz_cargo_id
    AND c.codigo = 'LIDER_CDP'
    AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
    AND cdp.activo AND cdp.fecha_eliminacion IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'AFIRMACION_LIDER_CDP_INVALIDO: el lider de casa de paz elegido no tiene un cargo vigente'
      USING ERRCODE = 'P0001';
  END IF;

  v_iglesia_id := v_cargo.iglesia_id;

  IF NOT (fn_es_super_admin() OR fn_es_lider_afirmacion_en(v_iglesia_id) OR fn_es_operativo_en(v_iglesia_id) OR fn_es_pastor_en(v_iglesia_id)
          OR fn_es_colaborador_activo_en(v_iglesia_id, 'AFIRMACION')) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene acceso al modulo de Afirmacion en esta iglesia'
      USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona (iglesia_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
                        sexo, fecha_nacimiento, ci, correo)
  VALUES (v_iglesia_id, p_datos->>'primer_nombre', p_datos->>'segundo_nombre',
          p_datos->>'primer_apellido', p_datos->>'segundo_apellido',
          (p_datos->>'sexo')::sexo_enum, (p_datos->>'fecha_nacimiento')::date,
          p_datos->>'ci', p_datos->>'correo')
  RETURNING id INTO v_persona_id;

  INSERT INTO persona_detalle (persona_id, estado_civil, grado_instruccion, ocupacion, nacimiento_ciudad)
  VALUES (v_persona_id, (p_datos->>'estado_civil')::estado_civil_enum,
          (p_datos->>'grado_instruccion')::grado_instruccion_enum,
          p_datos->>'ocupacion', p_datos->>'nacimiento_ciudad');

  INSERT INTO persona_llegada (iglesia_id, persona_id, motivo_llegada_id, fecha_ingreso, invitado_por_id)
  VALUES (v_iglesia_id, v_persona_id,
          (SELECT id FROM motivo_llegada WHERE codigo = 'INVITACION_PERSONAL'),
          CURRENT_DATE, v_cargo.persona_id);

  INSERT INTO casa_de_paz_membresia (iglesia_id, casa_de_paz_id, persona_id, es_principal, fecha_inicio)
  VALUES (v_iglesia_id, v_cargo.casa_de_paz_id, v_persona_id, true, CURRENT_DATE);

  -- KAN-123: campos ampliados, incluye Ministerios.
  PERFORM fn_guardar_membresia_extendida(v_persona_id, v_iglesia_id, p_datos);

  -- Celular: no-op si p_datos->>'telefono' viene NULL/vacio.
  PERFORM fn_guardar_telefono_membresia(v_persona_id, v_iglesia_id, p_datos->>'telefono');

  RETURN jsonb_build_object(
    'persona_id', v_persona_id,
    'nombre_completo', (SELECT fn_nombre_completo(p) FROM persona p WHERE p.id = v_persona_id),
    'casa_de_paz_nombre', fn_etiqueta_cdp(v_cargo.casa_de_paz_id)
  );
END;
$function$


-- ===== public.fn_registrar_persona_via_url(p_slug character varying, p_datos jsonb) =====
CREATE OR REPLACE FUNCTION public.fn_registrar_persona_via_url(p_slug character varying, p_datos jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_url casa_paz_url;
  v_persona_id UUID;
  v_intentos INT;
BEGIN
  SELECT * INTO v_url FROM casa_paz_url WHERE slug = p_slug AND fecha_eliminacion IS NULL;

  IF NOT FOUND OR v_url.estado <> 'ACTIVO'
     OR NOT fn_config_bool(v_url.iglesia_id, 'REGISTRO_URL_ACTIVO') THEN
    RAISE EXCEPTION 'REGISTRO_URL_NO_DISPONIBLE: el enlace no admite registro en este momento'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT count(*) INTO v_intentos FROM persona_llegada
  WHERE casa_paz_url_id = v_url.id AND fecha_creacion > now() - interval '10 minutes';
  IF v_intentos >= 20 THEN
    RAISE EXCEPTION 'REGISTRO_URL_LIMITE_EXCEDIDO: demasiados registros recientes para este enlace'
      USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona (iglesia_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
                        sexo, fecha_nacimiento, ci, correo)
  VALUES (v_url.iglesia_id, p_datos->>'primer_nombre', p_datos->>'segundo_nombre',
          p_datos->>'primer_apellido', p_datos->>'segundo_apellido',
          (p_datos->>'sexo')::sexo_enum, (p_datos->>'fecha_nacimiento')::date,
          p_datos->>'ci', p_datos->>'correo')
  RETURNING id INTO v_persona_id;

  INSERT INTO persona_detalle (persona_id, estado_civil, grado_instruccion, ocupacion, nacimiento_ciudad)
  VALUES (v_persona_id, (p_datos->>'estado_civil')::estado_civil_enum,
          (p_datos->>'grado_instruccion')::grado_instruccion_enum,
          p_datos->>'ocupacion', p_datos->>'nacimiento_ciudad');

  INSERT INTO persona_llegada (iglesia_id, persona_id, motivo_llegada_id, fecha_ingreso,
                                invitado_por_id, casa_paz_url_id)
  VALUES (v_url.iglesia_id, v_persona_id,
          (SELECT id FROM motivo_llegada WHERE codigo = 'INVITACION_PERSONAL'),
          CURRENT_DATE, v_url.persona_id, v_url.id);

  INSERT INTO casa_de_paz_membresia (iglesia_id, casa_de_paz_id, persona_id, es_principal, fecha_inicio)
  VALUES (v_url.iglesia_id, v_url.casa_de_paz_id, v_persona_id, true, CURRENT_DATE);

  PERFORM fn_guardar_membresia_extendida(v_persona_id, v_url.iglesia_id, p_datos);

  -- Celular (nuevo): no-op si p_datos->>'telefono' viene NULL/vacio.
  PERFORM fn_guardar_telefono_membresia(v_persona_id, v_url.iglesia_id, p_datos->>'telefono');

  RETURN jsonb_build_object(
    'persona_id', v_persona_id,
    'nombre_completo', (SELECT fn_nombre_completo(p) FROM persona p WHERE p.id = v_persona_id),
    'casa_de_paz_nombre', fn_etiqueta_cdp(v_url.casa_de_paz_id)
  );
END;
$function$


-- ===== public.fn_restringir_oculto() =====
CREATE OR REPLACE FUNCTION public.fn_restringir_oculto()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  IF NOT (fn_es_operativo_en(NEW.iglesia_id) OR fn_es_pastor_en(NEW.iglesia_id)) THEN
    RAISE EXCEPTION 'OCULTO_REQUIERE_OPERATIVO: solo el Pastor o Supervisor puede cambiar la visibilidad de una persona'
      USING ERRCODE = 'P0001';
  END IF;
  RETURN NEW;
END;
$function$


-- ===== public.fn_son_madre_satelite_vigente(p_iglesia_a uuid, p_iglesia_b uuid) =====
CREATE OR REPLACE FUNCTION public.fn_son_madre_satelite_vigente(p_iglesia_a uuid, p_iglesia_b uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM iglesia i
    WHERE i.tipo = 'SATELITE' AND i.fecha_eliminacion IS NULL
      AND (
        (i.id = p_iglesia_a AND i.iglesia_padre_id = p_iglesia_b)
        OR (i.id = p_iglesia_b AND i.iglesia_padre_id = p_iglesia_a)
      )
  );
$function$


-- ===== public.fn_transicionar_estado(p_persona_id uuid, p_sigla character varying, p_fecha date, p_motivo character varying, p_automatico boolean) =====
CREATE OR REPLACE FUNCTION public.fn_transicionar_estado(p_persona_id uuid, p_sigla character varying, p_fecha date, p_motivo character varying, p_automatico boolean DEFAULT true)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_estado_id    UUID;
  v_iglesia_id   UUID;
  v_actual       UUID;
  v_actual_inicio DATE;
BEGIN
  SELECT id INTO v_estado_id FROM estado WHERE sigla = p_sigla;
  SELECT iglesia_id INTO v_iglesia_id FROM persona WHERE id = p_persona_id;

  SELECT estado_id, fecha_inicio INTO v_actual, v_actual_inicio
  FROM persona_estado
  WHERE persona_id = p_persona_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL
  ORDER BY fecha_inicio DESC
  LIMIT 1;

  -- Ya está en ese estado: nada que hacer.
  IF v_actual = v_estado_id THEN RETURN; END IF;

  -- Transición atrasada: el estado vigente empezó DESPUÉS de la fecha del
  -- evento. No se reescribe hacia atrás (evita fecha_fin < fecha_inicio y
  -- respeta que el estado actual es más nuevo). Un reporte histórico no debe
  -- mover el estado presente de la persona.
  IF v_actual_inicio IS NOT NULL AND v_actual_inicio > p_fecha THEN
    RETURN;
  END IF;

  UPDATE persona_estado SET fecha_fin = p_fecha
  WHERE persona_id = p_persona_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;

  INSERT INTO persona_estado (iglesia_id, persona_id, estado_id, fecha_inicio, motivo, es_automatico)
  VALUES (v_iglesia_id, p_persona_id, v_estado_id, p_fecha, p_motivo, p_automatico);
END;
$function$


-- ===== public.fn_usuario_huerfano_por_correo(p_correo text) =====
CREATE OR REPLACE FUNCTION public.fn_usuario_huerfano_por_correo(p_correo text)
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select u.id
  from auth.users u
  where lower(u.email) = lower(p_correo)
    and not exists (
      select 1 from public.persona p where p.usuario_id = u.id and p.fecha_eliminacion is null
    )
  limit 1;
$function$


-- ===== public.fn_validar_asignacion_rol() =====
CREATE OR REPLACE FUNCTION public.fn_validar_asignacion_rol()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.fecha_eliminacion IS NULL AND NEW.fecha_eliminacion IS NOT NULL
     AND NEW.usuario_id = OLD.usuario_id AND NEW.rol = OLD.rol
     AND NEW.iglesia_id IS NOT DISTINCT FROM OLD.iglesia_id THEN
    RETURN NEW;
  END IF;

  -- Acceso derivado de un cargo real ya vigente; nunca de una marca enviada por el cliente.
  -- El traslado asegura estos roles después de cambiar la sede actual de la casa.
  IF TG_OP = 'INSERT' AND NEW.fecha_eliminacion IS NULL
     AND NEW.rol IN ('LIDER_CDP', 'SUBLIDER_CDP')
     AND private.fn_puede_administrar_sede_grupo(NEW.iglesia_id)
     AND EXISTS (
       SELECT 1 FROM public.casa_de_paz_cargo cc
       JOIN public.casa_de_paz c ON c.id = cc.casa_de_paz_id
       JOIN public.persona p ON p.id = cc.persona_id
       JOIN public.cargo ca ON ca.id = cc.cargo_id
       WHERE p.usuario_id = NEW.usuario_id AND p.fecha_eliminacion IS NULL
         AND c.iglesia_id = NEW.iglesia_id AND c.activo AND c.fecha_eliminacion IS NULL
         AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
         AND ca.codigo = NEW.rol::text
     ) THEN
    RETURN NEW;
  END IF;

  IF NEW.usuario_id = auth.uid() THEN
    RAISE EXCEPTION 'ROL_AUTOASIGNACION: un usuario no puede asignarse un rol a si mismo'
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'SUPER_ADMIN' AND NOT fn_es_super_admin_principal() THEN
    RAISE EXCEPTION 'SUPER_ADMIN_SOLO_PRINCIPAL: solo el Super Admin principal puede crear, editar o quitar otro Super Admin'
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'PASTOR' AND NOT fn_es_super_admin() THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: solo un SUPER_ADMIN puede asignar el rol PASTOR'
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'SUPERVISOR_VISION_ACCION' AND NOT (
    fn_es_super_admin() OR fn_es_pastor_en(NEW.iglesia_id)
    OR EXISTS (SELECT 1 FROM iglesia x WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id) AND fn_es_pastor_en(x.id))
  ) THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: se requiere ser PASTOR de la iglesia % para asignar SUPERVISOR_VISION_ACCION', NEW.iglesia_id
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'LIDER_RED' AND NOT (
    fn_es_super_admin() OR fn_es_operativo_en(NEW.iglesia_id) OR fn_es_pastor_en(NEW.iglesia_id)
    OR EXISTS (SELECT 1 FROM iglesia x WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id)
                 AND (fn_es_operativo_en(x.id) OR fn_es_pastor_en(x.id)))
  ) THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: se requiere ser Pastor o Supervisor en la iglesia % para asignar %', NEW.iglesia_id, NEW.rol
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol IN ('LIDER_CDP', 'SUBLIDER_CDP') AND NOT (
    fn_es_super_admin() OR fn_es_operativo_en(NEW.iglesia_id) OR fn_es_pastor_en(NEW.iglesia_id) OR fn_es_lider_de_red_en_iglesia(NEW.iglesia_id)
    OR EXISTS (SELECT 1 FROM iglesia x WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id)
                 AND (fn_es_operativo_en(x.id) OR fn_es_pastor_en(x.id) OR fn_es_lider_de_red_en_iglesia(x.id)))
  ) THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: se requiere ser Pastor, Supervisor o Lider de Red en la iglesia % para asignar %', NEW.iglesia_id, NEW.rol
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.iglesia_id IS NOT NULL AND NEW.iglesia_id NOT IN (SELECT fn_mis_iglesias())
     AND NOT EXISTS (
       SELECT 1 FROM iglesia x
       WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id) AND x.id IN (SELECT fn_mis_iglesias())
     ) THEN
    RAISE EXCEPTION 'ROL_FUERA_DE_ALCANCE: la iglesia % no esta entre sus iglesias accesibles', NEW.iglesia_id
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$


-- ===== public.fn_validar_asistencia() =====
CREATE OR REPLACE FUNCTION public.fn_validar_asistencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_tiene_fecha BOOLEAN;
  v_iglesia_persona UUID;
BEGIN
  SELECT fecha_nacimiento IS NOT NULL, iglesia_id INTO v_tiene_fecha, v_iglesia_persona
  FROM persona WHERE id = NEW.persona_id;

  IF v_iglesia_persona IS DISTINCT FROM NEW.iglesia_id
     AND NOT private.fn_son_del_mismo_grupo(v_iglesia_persona, NEW.iglesia_id) THEN
    RAISE EXCEPTION 'ASISTENCIA_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia %',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  IF NOT v_tiene_fecha AND NEW.es_menor IS NULL THEN
    RAISE EXCEPTION 'ASISTENCIA_EDAD_INDEFINIDA: la persona % no tiene fecha de nacimiento; indique es_menor',
      NEW.persona_id USING ERRCODE = 'P0001';
  END IF;

  IF NOT NEW.confirmado_manualmente THEN
    NEW.es_visita := NOT EXISTS (
      SELECT 1 FROM casa_de_paz_membresia m
      JOIN casa_de_paz_reporte r ON r.id = NEW.reporte_id
      WHERE m.persona_id = NEW.persona_id AND m.casa_de_paz_id = r.casa_de_paz_id
        AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
    );
  END IF;

  RETURN NEW;
END;
$function$


-- ===== public.fn_validar_campos_membresia_persona() =====
CREATE OR REPLACE FUNCTION public.fn_validar_campos_membresia_persona()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF btrim(NEW.primer_nombre) = '' THEN
    RAISE EXCEPTION 'CAMPO_OBLIGATORIO: el campo "primer_nombre" no puede estar vacío' USING ERRCODE = 'P0001';
  END IF;

  IF btrim(NEW.primer_apellido) = '' THEN
    RAISE EXCEPTION 'CAMPO_OBLIGATORIO: el campo "primer_apellido" no puede estar vacío' USING ERRCODE = 'P0001';
  END IF;

  IF NEW.membresia_completada
     AND (TG_OP = 'INSERT' OR OLD.membresia_completada IS DISTINCT FROM true)
     AND fn_config_bool(NEW.iglesia_id, 'MEMBRESIA_CI_OBLIGATORIO') AND NEW.ci IS NULL THEN
    RAISE EXCEPTION 'CAMPO_OBLIGATORIO: el campo "ci" es obligatorio en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  IF NEW.membresia_completada
     AND (TG_OP = 'INSERT' OR OLD.membresia_completada IS DISTINCT FROM true)
     AND fn_config_bool(NEW.iglesia_id, 'MEMBRESIA_FECHA_NACIMIENTO_OBLIGATORIO') AND NEW.fecha_nacimiento IS NULL THEN
    RAISE EXCEPTION 'CAMPO_OBLIGATORIO: el campo "fecha_nacimiento" es obligatorio en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$


-- ===== public.fn_validar_casa_de_paz_membresia() =====
CREATE OR REPLACE FUNCTION public.fn_validar_casa_de_paz_membresia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_persona UUID;
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.fecha_eliminacion IS NULL AND NEW.fecha_eliminacion IS NOT NULL
     AND NEW.casa_de_paz_id = OLD.casa_de_paz_id AND NEW.persona_id = OLD.persona_id
     AND NEW.iglesia_id = OLD.iglesia_id THEN
    RETURN NEW;
  END IF;

  SELECT iglesia_id INTO v_iglesia_persona FROM persona WHERE id = NEW.persona_id;
  IF v_iglesia_persona IS DISTINCT FROM NEW.iglesia_id
     AND NOT private.fn_son_del_mismo_grupo(v_iglesia_persona, NEW.iglesia_id) THEN
    RAISE EXCEPTION 'MEMBRESIA_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia %',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$


-- ===== public.fn_validar_cdp_cargo() =====
CREATE OR REPLACE FUNCTION public.fn_validar_cdp_cargo()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_codigo VARCHAR;
  v_iglesia_persona UUID;
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.fecha_eliminacion IS NULL AND NEW.fecha_eliminacion IS NOT NULL
     AND NEW.casa_de_paz_id = OLD.casa_de_paz_id AND NEW.cargo_id = OLD.cargo_id
     AND NEW.persona_id = OLD.persona_id AND NEW.iglesia_id = OLD.iglesia_id THEN
    RETURN NEW;
  END IF;

  SELECT codigo INTO v_codigo FROM cargo WHERE id = NEW.cargo_id;

  SELECT iglesia_id INTO v_iglesia_persona FROM persona WHERE id = NEW.persona_id;
  IF v_iglesia_persona IS DISTINCT FROM NEW.iglesia_id
     AND NOT private.fn_son_del_mismo_grupo(v_iglesia_persona, NEW.iglesia_id) THEN
    RAISE EXCEPTION 'CDP_CARGO_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia % de esta casa de paz',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  IF v_codigo IN ('LIDER_CDP', 'ANFITRION') AND NEW.fecha_fin IS NULL THEN
    IF EXISTS (
      SELECT 1 FROM casa_de_paz_cargo cc
      WHERE cc.casa_de_paz_id = NEW.casa_de_paz_id AND cc.cargo_id = NEW.cargo_id
        AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
        AND cc.id <> COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::uuid)
    ) THEN
      RAISE EXCEPTION 'CDP_CARGO_DUPLICADO: la casa de paz % ya tiene un % vigente', NEW.casa_de_paz_id, v_codigo
        USING ERRCODE = 'P0001';
    END IF;
  END IF;
  -- SUBLIDER_CDP no tiene limite: de 0 a infinito
  RETURN NEW;
END;
$function$


-- ===== public.fn_validar_estado_activo() =====
CREATE OR REPLACE FUNCTION public.fn_validar_estado_activo()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE v_sigla VARCHAR; v_activo BOOLEAN;
BEGIN
  SELECT sigla, activo INTO v_sigla, v_activo FROM estado WHERE id = NEW.estado_id;
  IF NOT v_activo THEN
    RAISE EXCEPTION 'ESTADO_NO_DISPONIBLE: el estado % no esta activo en este modulo', v_sigla
      USING ERRCODE = 'P0001';
  END IF;
  RETURN NEW;
END;
$function$

