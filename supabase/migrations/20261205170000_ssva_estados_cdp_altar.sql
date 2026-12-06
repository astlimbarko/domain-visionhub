-- SSVA: estados de Casa de Paz + reglas de altar/asistencia (2026-12-05).
-- Casos confirmados con el owner:
-- - Nuevos estados: NC_CDP, RE_CDP (solo contexto Casa de Paz/reporte).
-- - Altar Afirmación: 1ra vez => NC; evangelizado/1ra vez => NC; ya fue NC/NC_CDP => RE.
-- - Altar CdP (ingreso por reporte, nuevos o miembros): 1ra vez => NC_CDP;
--   si ya es NC o NC_CDP => RE_CDP.
-- - Asistencia CdP: NC/NC_CDP al asistir => RE_CDP; RE_CDP a la siguiente asistencia => CRE.
-- - CRE + 2 reuniones/reportes consecutivos sin asistir => SIM; SIM + asiste => CRE.
-- - Manda el estado de Afirmación sobre el de CdP.

BEGIN;

-- Ampliar sigla para estados compuestos (NC_CDP / RE_CDP).
ALTER TABLE public.estado ALTER COLUMN sigla TYPE varchar(10);

-- 1) Nuevos estados de catálogo.
INSERT INTO public.estado (sigla, nombre, orden)
SELECT 'NC_CDP', 'Nuevo Convertido (Casa de Paz)', 7
WHERE NOT EXISTS (SELECT 1 FROM public.estado WHERE sigla = 'NC_CDP');

INSERT INTO public.estado (sigla, nombre, orden)
SELECT 'RE_CDP', 'Reconciliado (Casa de Paz)', 8
WHERE NOT EXISTS (SELECT 1 FROM public.estado WHERE sigla = 'RE_CDP');

-- 2) La ausencia para SIM pasa a 2 reuniones (antes 1).
UPDATE public.configuracion_definicion
SET valor_defecto = '2',
    descripcion = 'Reuniones consecutivas de su propia Casa de Paz en las que una persona no registra asistencia antes de clasificarla automáticamente como Simpatizante. Si vuelve a asistir, pasa de nuevo a Creyente.'
WHERE codigo = 'AUSENCIAS_SIMPATIZANTE';

-- 3) Transición de altar según contexto.
CREATE OR REPLACE FUNCTION public.fn_aplicar_estado_altar(
  p_persona_id uuid,
  p_iglesia_id uuid,
  p_contexto text, -- 'AFIRMACION' | 'CDP'
  p_fecha date DEFAULT CURRENT_DATE
)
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
$function$;

GRANT EXECUTE ON FUNCTION public.fn_aplicar_estado_altar(uuid, uuid, text, date) TO authenticated;

-- 4) Recalcular estados por asistencia CdP con nuevas reglas.
CREATE OR REPLACE FUNCTION public.fn_recalcular_estados_cdp_reporte(p_reporte_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
declare
  v_cdp_id uuid;
  v_iglesia_id uuid;
  v_umbral int;
  v_estado_sim_id uuid;
  v_estado_cre_id uuid;
  v_estado_re_cdp_id uuid;
  v_reportes_recientes uuid[];
  v_miembro record;
  v_ausencias_consecutivas int;
  v_estado_activo_id uuid;
  v_estado_activo_sigla text;
begin
  select r.casa_de_paz_id, r.iglesia_id
  into v_cdp_id, v_iglesia_id
  from public.casa_de_paz_reporte r
  where r.id = p_reporte_id and r.fecha_eliminacion is null;

  if v_cdp_id is null or not public.fn_puede_ver_cdp(v_cdp_id) then
    return;
  end if;

  v_umbral := greatest(1, coalesce(public.fn_criterio(v_iglesia_id, 'AUSENCIAS_SIMPATIZANTE')::int, 2));

  select id into v_estado_sim_id from public.estado where sigla = 'SIM' and fecha_eliminacion is null;
  select id into v_estado_cre_id from public.estado where sigla = 'CRE' and fecha_eliminacion is null;
  select id into v_estado_re_cdp_id from public.estado where sigla = 'RE_CDP' and fecha_eliminacion is null;
  if v_estado_sim_id is null or v_estado_cre_id is null then
    return;
  end if;

  select array_agg(id order by fecha_reunion desc, fecha_creacion desc)
  into v_reportes_recientes
  from (
    select id, fecha_reunion, fecha_creacion
    from public.casa_de_paz_reporte
    where casa_de_paz_id = v_cdp_id and fecha_eliminacion is null
    order by fecha_reunion desc, fecha_creacion desc
    limit v_umbral
  ) x;

  for v_miembro in
    select cm.persona_id
    from public.casa_de_paz_membresia cm
    where cm.casa_de_paz_id = v_cdp_id
      and cm.es_principal
      and cm.fecha_fin is null
      and cm.fecha_eliminacion is null
  loop
    select pe.estado_id, e.sigla into v_estado_activo_id, v_estado_activo_sigla
    from public.persona_estado pe
    join public.estado e on e.id = pe.estado_id
    where pe.persona_id = v_miembro.persona_id
      and pe.fecha_fin is null and pe.fecha_eliminacion is null
    order by pe.fecha_inicio desc
    limit 1;

    if exists (
      select 1 from public.casa_de_paz_asistencia a
      where a.reporte_id = p_reporte_id and a.persona_id = v_miembro.persona_id
        and a.fecha_eliminacion is null
    ) then
      -- Asistió: reglas de avance.
      if v_estado_activo_sigla = 'SIM' then
        -- SIM vuelve a asistir => CRE.
        update public.persona_estado
        set fecha_fin = current_date
        where persona_id = v_miembro.persona_id
          and estado_id = v_estado_sim_id
          and fecha_fin is null and fecha_eliminacion is null;
        insert into public.persona_estado (iglesia_id, persona_id, estado_id, fecha_inicio, es_automatico, motivo)
        values (v_iglesia_id, v_miembro.persona_id, v_estado_cre_id, current_date, true, 'Volvió a asistir a su Casa de Paz');
      elsif v_estado_activo_sigla in ('NC', 'NC_CDP') then
        -- Primera asistencia (en este camino) => RE_CDP.
        perform public.fn_transicionar_estado(v_miembro.persona_id, 'RE_CDP', current_date, 'Asistió a Casa de Paz', true);
      elsif v_estado_activo_sigla = 'RE_CDP' then
        -- Siguiente asistencia => CRE.
        perform public.fn_transicionar_estado(v_miembro.persona_id, 'CRE', current_date, 'Asistió a Casa de Paz', true);
      elsif v_estado_activo_sigla = 'RE' then
        -- RE que vuelve a CdP => CRE.
        perform public.fn_transicionar_estado(v_miembro.persona_id, 'CRE', current_date, 'Volvió a asistir a su Casa de Paz', true);
      end if;
    elsif v_reportes_recientes is not null and array_length(v_reportes_recientes, 1) >= v_umbral then
      -- No asistió: ausencias consecutivas en los últimos v_umbral reportes.
      select count(*)
      into v_ausencias_consecutivas
      from unnest(v_reportes_recientes) as rid
      where not exists (
        select 1 from public.casa_de_paz_asistencia a
        where a.reporte_id = rid and a.persona_id = v_miembro.persona_id
          and a.fecha_eliminacion is null
      );

      if v_ausencias_consecutivas >= v_umbral then
        if v_estado_activo_id is distinct from v_estado_sim_id then
          update public.persona_estado
          set fecha_fin = current_date
          where persona_id = v_miembro.persona_id
            and fecha_fin is null and fecha_eliminacion is null;
          insert into public.persona_estado (iglesia_id, persona_id, estado_id, fecha_inicio, es_automatico, motivo)
          values (v_iglesia_id, v_miembro.persona_id, v_estado_sim_id, current_date, true, 'Ausente en las últimas reuniones de su Casa de Paz');
        end if;
      end if;
    end if;
  end loop;
end;
$function$;

REVOKE ALL ON FUNCTION public.fn_recalcular_estados_cdp_reporte(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.fn_recalcular_estados_cdp_reporte(uuid) TO authenticated;

COMMIT;
