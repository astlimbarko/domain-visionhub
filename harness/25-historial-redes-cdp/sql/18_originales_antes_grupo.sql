-- REFERENCIA DE REVERSIÓN, NO EJECUTAR AISLADO. Definiciones verificadas 19/11/2026.
-- Después de una mudanza entre sedes se necesita reversión funcional específica; no restaurar RPC antigua.
CREATE OR REPLACE FUNCTION public.fn_buscar_personas_reporte(p_iglesia_id uuid, p_texto text, p_edad_minima integer DEFAULT NULL::integer, p_cdp_id uuid DEFAULT NULL::uuid, p_limite integer DEFAULT 10)
 RETURNS TABLE(id uuid, nombre_completo text, edad integer, estado_sigla text, telefono text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_tokens TEXT[];
  v_red_id UUID;
  v_count INT;
  v_iglesia_pareja UUID;
BEGIN
  IF p_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'IGLESIA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  v_tokens := regexp_split_to_array(btrim(coalesce(p_texto, '')), '\s+');
  IF v_tokens IS NULL OR array_length(v_tokens, 1) IS NULL OR v_tokens[1] = '' THEN
    RETURN;
  END IF;

  -- Nivel 1: dentro de la Casa de Paz activa.
  IF p_cdp_id IS NOT NULL THEN
    RETURN QUERY
    SELECT p.id, fn_nombre_completo(p),
           COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
           (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
             WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
           (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
             WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
    FROM persona p
    JOIN casa_de_paz_membresia cm
      ON cm.persona_id = p.id AND cm.casa_de_paz_id = p_cdp_id
      AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
    WHERE p.iglesia_id = p_iglesia_id AND p.fecha_eliminacion IS NULL
      AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
           OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
      AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
    ORDER BY p.primer_apellido, p.primer_nombre
    LIMIT p_limite;

    GET DIAGNOSTICS v_count = ROW_COUNT;
    IF v_count > 0 THEN RETURN; END IF;

    -- Nivel 2: toda la Red de esa Casa de Paz.
    SELECT red_id INTO v_red_id FROM casa_de_paz_red
      WHERE casa_de_paz_id = p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL
      LIMIT 1;

    IF v_red_id IS NOT NULL THEN
      RETURN QUERY
      SELECT p.id, fn_nombre_completo(p),
             COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
             (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
               WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
             (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
               WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
      FROM persona p
      JOIN casa_de_paz_membresia cm
        ON cm.persona_id = p.id
        AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
      JOIN casa_de_paz_red cr
        ON cr.casa_de_paz_id = cm.casa_de_paz_id
        AND cr.red_id = v_red_id AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
      WHERE p.iglesia_id = p_iglesia_id AND p.fecha_eliminacion IS NULL
        AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
             OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
        AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
      ORDER BY p.primer_apellido, p.primer_nombre
      LIMIT p_limite;

      GET DIAGNOSTICS v_count = ROW_COUNT;
      IF v_count > 0 THEN RETURN; END IF;
    END IF;
  END IF;

  -- Nivel 3: toda la iglesia.
  RETURN QUERY
  SELECT p.id, fn_nombre_completo(p),
         COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
         (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
           WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
         (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
           WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
  FROM persona p
  WHERE p.iglesia_id = p_iglesia_id AND p.fecha_eliminacion IS NULL
    AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
         OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
    AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
  ORDER BY p.primer_apellido, p.primer_nombre
  LIMIT p_limite;

  GET DIAGNOSTICS v_count = ROW_COUNT;
  IF v_count > 0 THEN RETURN; END IF;

  -- Nivel 4 (KAN-449): iglesia madre/satélite pareja de la iglesia activa.
  SELECT i.id INTO v_iglesia_pareja
  FROM iglesia i
  WHERE i.fecha_eliminacion IS NULL AND fn_son_madre_satelite_vigente(i.id, p_iglesia_id)
  LIMIT 1;

  IF v_iglesia_pareja IS NOT NULL THEN
    RETURN QUERY
    SELECT p.id, fn_nombre_completo(p),
           COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
           (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
             WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
           (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
             WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
    FROM persona p
    WHERE p.iglesia_id = v_iglesia_pareja AND p.fecha_eliminacion IS NULL
      AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
           OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
      AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
    ORDER BY p.primer_apellido, p.primer_nombre
    LIMIT p_limite;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fn_dashboard_supervisor(p_iglesia_id uuid, p_fecha date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_mes_desde DATE := date_trunc('month', p_fecha)::date;
  v_mes_hasta DATE := (date_trunc('month', p_fecha) + interval '1 month - 1 day')::date;
  v_resultado JSONB;
BEGIN
  IF NOT (fn_es_operativo_en(p_iglesia_id) OR fn_es_pastor_en(p_iglesia_id)) THEN
    RAISE EXCEPTION 'DASHBOARD_FUERA_DE_ALCANCE: se requiere ser Pastor o Supervisor en la iglesia %', p_iglesia_id
      USING ERRCODE = 'P0001';
  END IF;

  SELECT jsonb_build_object(
    'kpi', jsonb_build_object(
      'redes', (SELECT count(*) FROM red r WHERE r.iglesia_id = p_iglesia_id AND r.activo AND r.fecha_eliminacion IS NULL),
      'cdp', (SELECT count(*) FROM casa_de_paz c WHERE c.iglesia_id = p_iglesia_id AND c.activo AND c.fecha_eliminacion IS NULL),
      'miembros_totales', (
        SELECT count(DISTINCT m.persona_id) FROM casa_de_paz_membresia m
        WHERE m.iglesia_id = p_iglesia_id AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
      ),
      'asistencia_promedio', (
        SELECT round(avg(vt.total_asistentes), 1) FROM v_reporte_totales vt
        JOIN casa_de_paz c ON c.id = vt.casa_de_paz_id
        WHERE c.iglesia_id = p_iglesia_id AND vt.fecha_reunion BETWEEN v_mes_desde AND v_mes_hasta
      ),
      'ingresos_mes', (
        SELECT jsonb_agg(jsonb_build_object('moneda', x.moneda_codigo, 'total', x.total))
        FROM (
          SELECT m.codigo AS moneda_codigo, sum(fi.monto) AS total
          FROM finanzas_ingreso fi JOIN moneda m ON m.id = fi.moneda_id
          WHERE fi.iglesia_id = p_iglesia_id AND fi.fecha BETWEEN v_mes_desde AND v_mes_hasta AND fi.fecha_eliminacion IS NULL
          GROUP BY m.codigo
        ) x
      )
    ),
    'redes_detalle', (
      WITH asistencia_por_red AS (
        SELECT cdr.red_id, round(avg(vt.total_asistentes), 1) AS asistencia_promedio
        FROM v_reporte_totales vt
        JOIN casa_de_paz c ON c.id = vt.casa_de_paz_id
        JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = vt.casa_de_paz_id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,vt.fecha_reunion) AND cdr.fecha_eliminacion IS NULL
        WHERE c.iglesia_id = p_iglesia_id AND vt.fecha_reunion BETWEEN v_mes_desde AND v_mes_hasta
        GROUP BY cdr.red_id
      )
      SELECT jsonb_agg(jsonb_build_object(
        'id', r.id, 'nombre', r.nombre,
        'cdp', (SELECT count(*) FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
                WHERE cdr.red_id = r.id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,p_fecha) AND cdr.fecha_eliminacion IS NULL
                  AND c.activo AND c.fecha_eliminacion IS NULL),
        'miembros', (
          SELECT count(DISTINCT m.persona_id) FROM casa_de_paz_membresia m
          JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = m.casa_de_paz_id
          WHERE cdr.red_id = r.id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,p_fecha) AND cdr.fecha_eliminacion IS NULL
            AND private.fn_membresia_cdp_para_lectura(m.casa_de_paz_id,m.fecha_inicio,m.fecha_fin,m.es_principal,p_fecha) AND m.fecha_eliminacion IS NULL
        ),
        'asistencia_promedio', apr.asistencia_promedio,
        'incompleta', COALESCE(fi.falta_departamentos OR fi.falta_ministerio, false)
      ) ORDER BY r.nombre)
      FROM red r
      LEFT JOIN asistencia_por_red apr ON apr.red_id = r.id
      LEFT JOIN fn_redes_incompletas(p_iglesia_id) fi ON fi.red_id = r.id
      WHERE r.iglesia_id = p_iglesia_id AND r.activo AND r.fecha_eliminacion IS NULL
    ),
    'departamentos_activos', (
      SELECT jsonb_agg(jsonb_build_object('id', d.id, 'nombre', d.nombre) ORDER BY d.nombre)
      FROM departamento d WHERE d.iglesia_id = p_iglesia_id AND d.activo AND d.fecha_eliminacion IS NULL
    ),
    'estados', (SELECT jsonb_agg(to_jsonb(x)) FROM fn_conteo_estados(p_iglesia_id) x),
    'alertas', fn_alertas_supervisor(p_iglesia_id)
  ) INTO v_resultado;

  RETURN v_resultado;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fn_megafiesta_obtener_o_crear(p_casa_de_paz_id uuid, p_fecha date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id uuid;
  v_red_id uuid;
  v_evento_id uuid;
  v_tipo_megafiesta_id CONSTANT uuid := '58640324-aa09-4fb2-b581-ddf634c57c12';
BEGIN
  IF NOT fn_puede_reportar_cdp(p_casa_de_paz_id) THEN
    RAISE EXCEPTION 'MEGAFIESTA_SIN_PERMISO: no tenes permiso para reportar en esta Casa de Paz' USING ERRCODE = 'P0001';
  END IF;

  SELECT iglesia_id INTO v_iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'MEGAFIESTA_CDP_INEXISTENTE: la Casa de Paz no existe' USING ERRCODE = 'P0001';
  END IF;

  SELECT private.fn_red_cdp_para_lectura(p_casa_de_paz_id,p_fecha) INTO v_red_id;
  IF v_red_id IS NULL THEN
    RAISE EXCEPTION 'MEGAFIESTA_SIN_RED: esta Casa de Paz no pertenece a ninguna Red activa' USING ERRCODE = 'P0001';
  END IF;

  SELECT id INTO v_evento_id FROM evento
    WHERE red_id = v_red_id AND fecha_inicio = p_fecha
      AND tipo_evento_id = v_tipo_megafiesta_id AND fecha_eliminacion IS NULL;
  IF v_evento_id IS NOT NULL THEN
    RETURN v_evento_id;
  END IF;

  BEGIN
    INSERT INTO evento (iglesia_id, red_id, tipo_evento_id, titulo, fecha_inicio, creado_por)
    VALUES (v_iglesia_id, v_red_id, v_tipo_megafiesta_id, 'Megafiesta de Casas de Paz', p_fecha, auth.uid())
    RETURNING id INTO v_evento_id;
  EXCEPTION WHEN unique_violation THEN
    SELECT id INTO v_evento_id FROM evento
      WHERE red_id = v_red_id AND fecha_inicio = p_fecha
        AND tipo_evento_id = v_tipo_megafiesta_id AND fecha_eliminacion IS NULL;
  END;

  RETURN v_evento_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fn_previsualizar_traslado_cdp(p_cdp_id uuid, p_red_destino_id uuid, p_fecha_efectiva date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_casa public.casa_de_paz%ROWTYPE;v_actual public.casa_de_paz_red%ROWTYPE;
  v_destino public.red%ROWTYPE;v_resultado jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT * INTO v_casa FROM public.casa_de_paz WHERE id=p_cdp_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT(public.fn_es_super_admin() OR public.fn_es_pastor_en(v_casa.iglesia_id)
    OR public.fn_es_operativo_en(v_casa.iglesia_id)) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  IF p_fecha_efectiva IS NULL OR NOT isfinite(p_fecha_efectiva)
    OR p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
    OR extract(isodow FROM p_fecha_efectiva)<>1 THEN
    RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO';
  END IF;
  SELECT * INTO v_actual FROM public.casa_de_paz_red
    WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO'; END IF;
  IF v_actual.red_id=p_red_destino_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN
    RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS'; END IF;
  SELECT * INTO v_destino FROM public.red WHERE id=p_red_destino_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND OR v_destino.iglesia_id<>v_casa.iglesia_id OR NOT EXISTS(
    SELECT 1 FROM public.red WHERE id=v_actual.red_id AND activo AND fecha_eliminacion IS NULL
      AND iglesia_id=v_casa.iglesia_id) THEN
    RAISE EXCEPTION 'TRASLADO_REDES_DEBEN_SER_DE_LA_MISMA_IGLESIA'; END IF;
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  SELECT jsonb_build_object('casa_de_paz_id',p_cdp_id,'casa_nombre',public.fn_etiqueta_cdp(p_cdp_id),
    'red_origen_id',v_actual.red_id,'red_origen_nombre',(SELECT nombre FROM public.red WHERE id=v_actual.red_id),
    'red_destino_id',v_destino.id,'red_destino_nombre',v_destino.nombre,'fecha_efectiva',p_fecha_efectiva,
    'integrantes',(SELECT count(DISTINCT persona_id) FROM public.casa_de_paz_membresia
      WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL),
    'reportes_origen',(SELECT count(*) FROM public.casa_de_paz_reporte
      WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion<p_fecha_efectiva),
    'reportes_destino',(SELECT count(*) FROM public.casa_de_paz_reporte
      WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion>=p_fecha_efectiva),
    'otp_requerido',coalesce((SELECT otp_requerido FROM public.estructura_organigrama WHERE iglesia_id=v_casa.iglesia_id),false),
    'misma_iglesia',true
  ) INTO v_resultado;
  RETURN v_resultado;
END $function$;

CREATE OR REPLACE FUNCTION public.fn_trasladar_cdp_red(p_cdp_id uuid, p_red_origen_id uuid, p_red_destino_id uuid, p_fecha_efectiva date, p_motivo text, p_otp text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_iglesia uuid; v_actual public.casa_de_paz_red%ROWTYPE;
  v_nuevo_id uuid; v_auditoria public.casa_de_paz_traslado%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT iglesia_id INTO v_iglesia FROM public.casa_de_paz
    WHERE id=p_cdp_id AND fecha_eliminacion IS NULL AND activo;
  IF v_iglesia IS NULL THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT (public.fn_es_super_admin() OR public.fn_es_pastor_en(v_iglesia)
          OR public.fn_es_operativo_en(v_iglesia)) THEN
    RAISE EXCEPTION 'TRASLADO_SIN_PERMISO';
  END IF;
  IF p_fecha_efectiva IS NULL OR p_red_origen_id IS NULL OR p_red_destino_id IS NULL
     OR p_red_origen_id=p_red_destino_id OR nullif(btrim(p_motivo),'') IS NULL THEN
    RAISE EXCEPTION 'TRASLADO_DATOS_INVALIDOS';
  END IF;
  IF p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
     OR extract(isodow FROM p_fecha_efectiva)<>1 THEN
    RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO';
  END IF;
  -- Serializar también dos solicitudes simultáneas para esta misma casa.
  PERFORM 1 FROM public.casa_de_paz WHERE id=p_cdp_id FOR UPDATE;
  PERFORM 1 FROM public.red WHERE id IN (p_red_origen_id,p_red_destino_id)
    ORDER BY id FOR UPDATE;
  IF (SELECT count(*) FROM public.red WHERE id IN (p_red_origen_id,p_red_destino_id)
      AND iglesia_id=v_iglesia AND activo AND fecha_eliminacion IS NULL)<>2 THEN
    RAISE EXCEPTION 'TRASLADO_REDES_DEBEN_SER_DE_LA_MISMA_IGLESIA';
  END IF;
  SELECT * INTO STRICT v_actual FROM public.casa_de_paz_red
    WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL
    FOR UPDATE;
  IF v_actual.red_id=p_red_destino_id THEN
    SELECT t.* INTO v_auditoria FROM public.casa_de_paz_traslado t
      JOIN public.casa_de_paz_red o ON o.id=t.relacion_origen_id
      WHERE t.relacion_destino_id=v_actual.id AND o.red_id=p_red_origen_id
        AND t.fecha_efectiva=p_fecha_efectiva;
    IF FOUND THEN RETURN jsonb_build_object('traslado_id',v_auditoria.id,
      'relacion_destino_id',v_actual.id,'ya_aplicado',true); END IF;
    RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO';
  END IF;
  IF v_actual.red_id<>p_red_origen_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN
    RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS';
  END IF;
  -- Una repetición ya aplicada no consume otro OTP. Un movimiento nuevo sí lo exige.
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  PERFORM private.fn_estructura_exigir_otp(v_iglesia,p_otp);
  UPDATE public.casa_de_paz_red SET fecha_fin=p_fecha_efectiva WHERE id=v_actual.id;
  INSERT INTO public.casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio)
    VALUES(v_iglesia,p_cdp_id,p_red_destino_id,p_fecha_efectiva) RETURNING id INTO v_nuevo_id;
  INSERT INTO public.casa_de_paz_traslado(iglesia_id,casa_de_paz_id,relacion_origen_id,
    relacion_destino_id,fecha_efectiva,motivo,solicitado_por)
    VALUES(v_iglesia,p_cdp_id,v_actual.id,v_nuevo_id,p_fecha_efectiva,btrim(p_motivo),auth.uid())
    RETURNING * INTO v_auditoria;
  -- No hay escrituras a personas, membresías, cargos, reportes ni asistencias.
  RETURN jsonb_build_object('traslado_id',v_auditoria.id,
    'relacion_destino_id',v_nuevo_id,'ya_aplicado',false);
END $function$;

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
$function$;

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
     AND NOT fn_son_madre_satelite_vigente(v_iglesia_persona, NEW.iglesia_id) THEN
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
$function$;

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
     AND NOT fn_son_madre_satelite_vigente(v_iglesia_persona, NEW.iglesia_id) THEN
    RAISE EXCEPTION 'MEMBRESIA_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia %',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$;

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
     AND NOT fn_son_madre_satelite_vigente(v_iglesia_persona, NEW.iglesia_id) THEN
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
$function$;
