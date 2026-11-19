-- Definiciones anteriores a la entrega de compatibilidad del 19/11. No ejecutar sin revisar el estado de traslados.
CREATE OR REPLACE FUNCTION public.fn_dashboard_lider_red(p_red_id uuid, p_fecha date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_mes_desde DATE := date_trunc('month', p_fecha)::date;
  v_mes_hasta DATE := (date_trunc('month', p_fecha) + interval '1 month - 1 day')::date;
  v_semana_lunes DATE := date_trunc('week', p_fecha)::date;
  v_semana_domingo DATE := (date_trunc('week', p_fecha) + interval '6 days')::date;
  v_resultado JSONB;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM red WHERE id = p_red_id;
  IF v_iglesia_id IS NULL OR v_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'DASHBOARD_FUERA_DE_ALCANCE: sin acceso a la red %', p_red_id USING ERRCODE = 'P0001';
  END IF;
  IF NOT (fn_es_lider_de_red(p_red_id) OR fn_es_operativo_en(v_iglesia_id) OR fn_es_pastor_en(v_iglesia_id)) THEN
    RAISE EXCEPTION 'DASHBOARD_FUERA_DE_ALCANCE: sin cargo vigente en la red %', p_red_id USING ERRCODE = 'P0001';
  END IF;

  SELECT jsonb_build_object(
    'red', (SELECT jsonb_build_object('id', r.id, 'nombre', r.nombre, 'color', r.color) FROM red r WHERE r.id = p_red_id),
    'kpi', jsonb_build_object(
      'cdp_activas', (
        SELECT count(*) FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
        WHERE cdr.red_id = p_red_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
          AND c.activo AND c.fecha_eliminacion IS NULL
      ),
      'miembros_totales', (
        SELECT count(DISTINCT m.persona_id) FROM casa_de_paz_membresia m
        JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = m.casa_de_paz_id
        WHERE cdr.red_id = p_red_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
          AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
      ),
      'asistencia_promedio', (
        SELECT round(avg(vt.total_asistentes), 1) FROM v_reporte_totales vt
        JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = vt.casa_de_paz_id
        WHERE cdr.red_id = p_red_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
          AND vt.fecha_reunion BETWEEN v_mes_desde AND v_mes_hasta
      ),
      'ofrendas_mes', (
        SELECT jsonb_agg(jsonb_build_object('moneda', x.moneda_codigo, 'total', x.total))
        FROM (
          SELECT moneda_codigo, sum(total) AS total FROM fn_ingresos_red(p_red_id, v_mes_desde, v_mes_hasta)
          GROUP BY moneda_codigo
        ) x
      )
    ),
    'casas_de_paz', (
      SELECT jsonb_agg(to_jsonb(x) ORDER BY x.ultima_asistencia DESC NULLS LAST)
      FROM (
        SELECT
          c.id AS casa_de_paz_id, fn_etiqueta_cdp(c.id) AS etiqueta,
          (SELECT vt.total_asistentes FROM v_reporte_totales vt
           WHERE vt.casa_de_paz_id = c.id ORDER BY vt.fecha_reunion DESC LIMIT 1) AS ultima_asistencia,
          (SELECT vt.fecha_reunion FROM v_reporte_totales vt
           WHERE vt.casa_de_paz_id = c.id ORDER BY vt.fecha_reunion DESC LIMIT 1) AS ultima_fecha
        FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
        WHERE cdr.red_id = p_red_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
          AND c.activo AND c.fecha_eliminacion IS NULL
      ) x
    ),
    'cdp_sin_reporte_semana', (
      SELECT jsonb_agg(jsonb_build_object('id', c.id, 'etiqueta', fn_etiqueta_cdp(c.id)))
      FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
      WHERE cdr.red_id = p_red_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
        AND c.activo AND c.fecha_eliminacion IS NULL
        AND NOT EXISTS (
          SELECT 1 FROM casa_de_paz_reporte rep
          WHERE rep.casa_de_paz_id = c.id AND rep.fecha_reunion BETWEEN v_semana_lunes AND v_semana_domingo
            AND rep.fecha_eliminacion IS NULL
        )
    ),
    'ingresos', (SELECT jsonb_agg(to_jsonb(x)) FROM fn_ingresos_red(p_red_id, v_mes_desde, v_mes_hasta) x)
  ) INTO v_resultado;

  RETURN v_resultado;
END;
$function$
;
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
        JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = vt.casa_de_paz_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
        WHERE c.iglesia_id = p_iglesia_id AND vt.fecha_reunion BETWEEN v_mes_desde AND v_mes_hasta
        GROUP BY cdr.red_id
      )
      SELECT jsonb_agg(jsonb_build_object(
        'id', r.id, 'nombre', r.nombre,
        'cdp', (SELECT count(*) FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
                WHERE cdr.red_id = r.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
                  AND c.activo AND c.fecha_eliminacion IS NULL),
        'miembros', (
          SELECT count(DISTINCT m.persona_id) FROM casa_de_paz_membresia m
          JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = m.casa_de_paz_id
          WHERE cdr.red_id = r.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
            AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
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
$function$
;
CREATE OR REPLACE FUNCTION public.fn_evangelismo_red(p_red_id uuid, p_desde date, p_hasta date)
 RETURNS TABLE(id uuid, casa_de_paz_id uuid, casa_de_paz_etiqueta text, persona_id uuid, nombre_completo text, fecha date, domicilio text, tipo_evangelismo_nombre character varying, tipo_evangelismo_color character, tipo_evangelismo_codigo character varying)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_iglesia_id uuid;
begin
  select red.iglesia_id into v_iglesia_id from red where red.id = p_red_id;
  if v_iglesia_id is null or v_iglesia_id not in (select fn_mis_iglesias()) then
    raise exception 'RED_FUERA_DE_ALCANCE: sin acceso a la red %', p_red_id using errcode = 'P0001';
  end if;
  if not (fn_es_lider_de_red(p_red_id) or fn_es_operativo_en(v_iglesia_id) or fn_es_pastor_en(v_iglesia_id) or fn_es_lider_evangelismo_en(v_iglesia_id) or fn_es_super_admin()) then
    raise exception 'RED_FUERA_DE_ALCANCE: sin cargo vigente en la red %', p_red_id using errcode = 'P0001';
  end if;

  return query
  select ev.id, ev.casa_de_paz_id, fn_etiqueta_cdp(ev.casa_de_paz_id), ev.persona_id, fn_nombre_completo(p),
         ev.fecha, ev.domicilio, te.nombre, te.color, te.codigo
  from evangelismo ev
  join casa_de_paz_red cdr on cdr.casa_de_paz_id = ev.casa_de_paz_id and cdr.fecha_fin is null and cdr.fecha_eliminacion is null
  join casa_de_paz c on c.id = ev.casa_de_paz_id and c.activo and c.fecha_eliminacion is null
  join persona p on p.id = ev.persona_id
  left join tipo_evangelismo te on te.id = ev.tipo_evangelismo_id
  where cdr.red_id = p_red_id
    and ev.fecha_eliminacion is null
    and ev.fecha between p_desde and p_hasta
  order by ev.fecha desc;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.fn_ingresos_red(p_red_id uuid, p_desde date, p_hasta date)
 RETURNS TABLE(casa_de_paz_nombre character varying, tipo_codigo character varying, moneda_codigo character, moneda_simbolo character varying, total numeric)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_iglesia_id UUID;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM red WHERE id = p_red_id;
  IF v_iglesia_id IS NULL OR v_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'RED_FUERA_DE_ALCANCE: sin acceso a la red %', p_red_id
      USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY
  SELECT fn_etiqueta_cdp(c.id)::VARCHAR, t.codigo, m.codigo, m.simbolo, sum(i.monto)
  FROM finanzas_ingreso i
  JOIN finanzas_tipo_ingreso t ON t.id = i.tipo_ingreso_id
  JOIN moneda m ON m.id = i.moneda_id
  JOIN casa_de_paz c ON c.id = i.casa_de_paz_id
  JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
  WHERE cdr.red_id = p_red_id AND i.fecha BETWEEN p_desde AND p_hasta AND i.fecha_eliminacion IS NULL
  GROUP BY c.id, t.codigo, m.codigo, m.simbolo, t.orden, m.orden
  ORDER BY fn_etiqueta_cdp(c.id), t.orden, m.orden;
END;
$function$
;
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

  SELECT cdr.red_id INTO v_red_id
    FROM casa_de_paz_red cdr
    WHERE cdr.casa_de_paz_id = p_casa_de_paz_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL;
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
$function$
;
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
  PERFORM private.fn_estructura_exigir_otp(v_iglesia,p_otp);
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
END $function$
;
CREATE OR REPLACE FUNCTION public.fn_validar_reporte_megafiesta()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_evento    evento;
  v_tipo_cod  VARCHAR;
  v_red_cdp   UUID;
BEGIN
  IF NEW.evento_megafiesta_id IS NULL THEN RETURN NEW; END IF;

  SELECT * INTO v_evento FROM evento WHERE id = NEW.evento_megafiesta_id;
  SELECT codigo INTO v_tipo_cod FROM tipo_evento WHERE id = v_evento.tipo_evento_id;

  IF v_tipo_cod IS DISTINCT FROM 'MEGA_FIESTA' THEN
    RAISE EXCEPTION 'REPORTE_EVENTO_NO_ES_MEGAFIESTA: el evento % no es una Mega Fiesta', NEW.evento_megafiesta_id
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.fecha_reunion IS DISTINCT FROM v_evento.fecha_inicio THEN
    RAISE EXCEPTION 'REPORTE_MEGAFIESTA_FECHA_DISTINTA: el reporte es del % y la Mega Fiesta es del %',
      NEW.fecha_reunion, v_evento.fecha_inicio USING ERRCODE = 'P0001';
  END IF;

  SELECT cdr.red_id INTO v_red_cdp FROM casa_de_paz_red cdr
  WHERE cdr.casa_de_paz_id = NEW.casa_de_paz_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL;

  IF v_red_cdp IS DISTINCT FROM v_evento.red_id THEN
    RAISE EXCEPTION 'REPORTE_MEGAFIESTA_RED_DISTINTA: la Mega Fiesta % no es de la red de esta casa de paz', NEW.evento_megafiesta_id
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$
;
