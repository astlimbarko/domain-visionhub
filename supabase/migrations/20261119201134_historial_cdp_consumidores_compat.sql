SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='30s';
DO $guard$ BEGIN
IF md5(pg_get_functiondef('public.fn_dashboard_lider_red(uuid, date)'::regprocedure))<>'87349b82429f1b3a081a85de96a0d286' THEN RAISE EXCEPTION 'FUNCION_CAMBIO_REVISAR: public.fn_dashboard_lider_red(uuid, date)'; END IF;
IF md5(pg_get_functiondef('public.fn_dashboard_supervisor(uuid, date)'::regprocedure))<>'c4c5e980936b73dc21ce962275e2ac70' THEN RAISE EXCEPTION 'FUNCION_CAMBIO_REVISAR: public.fn_dashboard_supervisor(uuid, date)'; END IF;
IF md5(pg_get_functiondef('public.fn_evangelismo_red(uuid, date, date)'::regprocedure))<>'4498b0974b0d9e2f7d350081600cf5f2' THEN RAISE EXCEPTION 'FUNCION_CAMBIO_REVISAR: public.fn_evangelismo_red(uuid, date, date)'; END IF;
IF md5(pg_get_functiondef('public.fn_ingresos_red(uuid, date, date)'::regprocedure))<>'a9d4ba2da8eb4069a452aec4def79d51' THEN RAISE EXCEPTION 'FUNCION_CAMBIO_REVISAR: public.fn_ingresos_red(uuid, date, date)'; END IF;
IF md5(pg_get_functiondef('public.fn_megafiesta_obtener_o_crear(uuid, date)'::regprocedure))<>'239d0bfd0f1f950778b646fd2bf22284' THEN RAISE EXCEPTION 'FUNCION_CAMBIO_REVISAR: public.fn_megafiesta_obtener_o_crear(uuid, date)'; END IF;
IF md5(pg_get_functiondef('public.fn_validar_reporte_megafiesta()'::regprocedure))<>'04d4a7ce9e10c3a917fdaa6445c25c7d' THEN RAISE EXCEPTION 'FUNCION_CAMBIO_REVISAR: public.fn_validar_reporte_megafiesta()'; END IF;
END $guard$;
-- Compatibilidad: casas sin traslado auditado conservan el comportamiento anterior.
-- Casas trasladadas resuelven relación y membresía por fecha. No repara datos antiguos.
-- fn_cdp_sin_reporte no se reemplaza: la lectura histórica usa la RPC acotada 06/07.
CREATE OR REPLACE FUNCTION private.fn_relacion_cdp_para_lectura(p_cdp uuid,p_fecha date)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT cr.id FROM public.casa_de_paz_red cr
  WHERE cr.casa_de_paz_id=p_cdp AND cr.fecha_eliminacion IS NULL
    AND CASE WHEN EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=p_cdp)
      THEN cr.fecha_inicio<=p_fecha AND (cr.fecha_fin IS NULL OR p_fecha<cr.fecha_fin)
      ELSE cr.fecha_fin IS NULL END;
$$;
REVOKE ALL ON FUNCTION private.fn_relacion_cdp_para_lectura(uuid,date) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_red_cdp_para_lectura(p_cdp uuid,p_fecha date)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT cr.red_id FROM public.casa_de_paz_red cr
  WHERE cr.id=private.fn_relacion_cdp_para_lectura(p_cdp,p_fecha);
$$;
REVOKE ALL ON FUNCTION private.fn_red_cdp_para_lectura(uuid,date) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_membresia_cdp_para_lectura(
  p_cdp uuid,p_inicio date,p_fin date,p_principal boolean,p_fecha date)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT CASE WHEN EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=p_cdp)
    THEN p_principal AND p_inicio<=p_fecha AND (p_fin IS NULL OR p_fecha<p_fin)
    ELSE p_fin IS NULL END;
$$;
REVOKE ALL ON FUNCTION private.fn_membresia_cdp_para_lectura(uuid,date,date,boolean,date) FROM PUBLIC,anon,authenticated;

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
  JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,i.fecha) AND cdr.fecha_eliminacion IS NULL
  WHERE cdr.red_id = p_red_id AND i.fecha BETWEEN p_desde AND p_hasta AND i.fecha_eliminacion IS NULL
  GROUP BY c.id, t.codigo, m.codigo, m.simbolo, t.orden, m.orden
  ORDER BY fn_etiqueta_cdp(c.id), t.orden, m.orden;
END;
$function$;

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
  join casa_de_paz_red cdr on cdr.casa_de_paz_id = ev.casa_de_paz_id and cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,ev.fecha) AND cdr.fecha_eliminacion IS NULL
  join casa_de_paz c on c.id = ev.casa_de_paz_id and c.activo and c.fecha_eliminacion is null
  join persona p on p.id = ev.persona_id
  left join tipo_evangelismo te on te.id = ev.tipo_evangelismo_id
  where cdr.red_id = p_red_id
    and ev.fecha_eliminacion is null
    and ev.fecha between p_desde and p_hasta
  order by ev.fecha desc;
end;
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
        WHERE cdr.red_id = p_red_id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,p_fecha) AND cdr.fecha_eliminacion IS NULL
          AND c.activo AND c.fecha_eliminacion IS NULL
      ),
      'miembros_totales', (
        SELECT count(DISTINCT m.persona_id) FROM casa_de_paz_membresia m
        JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = m.casa_de_paz_id
        WHERE cdr.red_id = p_red_id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,p_fecha) AND cdr.fecha_eliminacion IS NULL
          AND private.fn_membresia_cdp_para_lectura(m.casa_de_paz_id,m.fecha_inicio,m.fecha_fin,m.es_principal,p_fecha) AND m.fecha_eliminacion IS NULL
      ),
      'asistencia_promedio', (
        SELECT round(avg(vt.total_asistentes), 1) FROM v_reporte_totales vt
        JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = vt.casa_de_paz_id
        WHERE cdr.red_id = p_red_id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,vt.fecha_reunion) AND cdr.fecha_eliminacion IS NULL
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
           WHERE vt.casa_de_paz_id = c.id AND (NOT EXISTS (SELECT 1 FROM public.casa_de_paz_traslado tr WHERE tr.casa_de_paz_id=c.id) OR (vt.fecha_reunion<=p_fecha AND private.fn_red_cdp_para_lectura(c.id,vt.fecha_reunion)=p_red_id)) ORDER BY vt.fecha_reunion DESC LIMIT 1) AS ultima_asistencia,
          (SELECT vt.fecha_reunion FROM v_reporte_totales vt
           WHERE vt.casa_de_paz_id = c.id AND (NOT EXISTS (SELECT 1 FROM public.casa_de_paz_traslado tr WHERE tr.casa_de_paz_id=c.id) OR (vt.fecha_reunion<=p_fecha AND private.fn_red_cdp_para_lectura(c.id,vt.fecha_reunion)=p_red_id)) ORDER BY vt.fecha_reunion DESC LIMIT 1) AS ultima_fecha
        FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
        WHERE cdr.red_id = p_red_id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,p_fecha) AND cdr.fecha_eliminacion IS NULL
          AND c.activo AND c.fecha_eliminacion IS NULL
      ) x
    ),
    'cdp_sin_reporte_semana', (
      SELECT jsonb_agg(jsonb_build_object('id', c.id, 'etiqueta', fn_etiqueta_cdp(c.id)))
      FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
      WHERE cdr.red_id = p_red_id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,v_semana_lunes) AND cdr.fecha_eliminacion IS NULL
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

-- PROPUESTA LOCAL, NO APLICADA. Conservar tipo, fecha exacta y demás validaciones.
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

  SELECT private.fn_red_cdp_para_lectura(NEW.casa_de_paz_id, NEW.fecha_reunion) INTO v_red_cdp;

  IF v_red_cdp IS DISTINCT FROM v_evento.red_id THEN
    RAISE EXCEPTION 'REPORTE_MEGAFIESTA_RED_DISTINTA: la Mega Fiesta % no es de la red de esta casa de paz', NEW.evento_megafiesta_id
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$;
