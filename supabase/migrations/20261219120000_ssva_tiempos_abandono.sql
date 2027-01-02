-- VisionHub -- SSVA Casa de Paz: reglas por tiempo (2026-12-19, decisión del owner).
--
-- Reglas acordadas:
-- - Una persona pasa a Creyente (CRE) al acumular 3 asistencias válidas en su
--   Casa de Paz principal (VISITAS_PARA_CRE, default 3), siempre que en su
--   historial haya pasado al menos una vez por NC o RE (estados de iglesia:
--   altar/reconciliación; NC_CDP/RE_CDP no alcanzan por sí solos). Si ya fue
--   Creyente alguna vez, recupera CRE con una
--   asistencia (protección del antecedente de Creyente).
-- - Tres (3) faltas consecutivas a su Casa de Paz -> Simpatizante (SIM)
--   (AUSENCIAS_SIMPATIZANTE, default 3).
-- - Nuevo estado ABANDONO: cualquier persona con 2 meses (60 días) o más sin
--   asistir a ninguna Casa de Paz pasa a ABANDONO al guardarse un reporte de
--   su Casa de Paz (DIAS_PARA_ABANDONO, default 60, configurable).
-- - Quien está en ABANDONO y vuelve a asistir pasa a RE_CDP (Reconciliado en
--   Casa de Paz) y desde ahí sigue el camino normal hacia CRE.
--
-- No hay recálculo retroactivo: las reglas se aplican al guardar cada reporte
-- (fn_recalcular_estados_cdp_reporte), hacia adelante.

BEGIN;

-- 1) Nuevo estado de catálogo: ABANDONO.
INSERT INTO public.estado (sigla, nombre, descripcion, activo, orden)
SELECT
  'ABANDONO',
  'Abandono',
  'Persona que dejó de asistir a su Casa de Paz por 2 meses o más.',
  true,
  9
WHERE NOT EXISTS (
  SELECT 1 FROM public.estado WHERE sigla = 'ABANDONO'
);

-- 2) Criterios configurables desde el Panel del Supervisor.
UPDATE public.configuracion_definicion
SET valor_defecto = '3',
    nombre = 'Ausencias consecutivas para pasar a Simpatizante',
    descripcion = 'Reuniones consecutivas de su propia Casa de Paz en las que una persona no registra asistencia antes de clasificarla automáticamente como Simpatizante (valor por defecto 3).'
WHERE codigo = 'AUSENCIAS_SIMPATIZANTE';

UPDATE public.configuracion_definicion
SET valor_defecto = '3',
    nombre = 'Asistencias acumuladas para pasar a Creyente',
    descripcion = 'Asistencias acumuladas en su Casa de Paz principal necesarias para pasar a Creyente (valor por defecto 3). Requiere antecedente de Nuevo Convertido o Reconciliado en el historial.'
WHERE codigo = 'VISITAS_PARA_CRE';

INSERT INTO public.configuracion_definicion
  (codigo, nombre, descripcion, tipo, valor_defecto, valor_min, valor_max, unidad, categoria, modulo, orden)
VALUES
  (
    'DIAS_PARA_ABANDONO',
    'Días sin asistir para pasar a Abandono',
    'Días corridos desde la última asistencia de la persona a cualquier Casa de Paz antes de clasificarla automáticamente como Abandono (valor por defecto 60).',
    'NUMERICO', '60', 7, 730, 'dias', 'SSVA', 1, 93
  )
ON CONFLICT (codigo) DO UPDATE SET
  nombre = EXCLUDED.nombre,
  descripcion = EXCLUDED.descripcion,
  tipo = EXCLUDED.tipo,
  valor_defecto = EXCLUDED.valor_defecto,
  valor_min = EXCLUDED.valor_min,
  valor_max = EXCLUDED.valor_max,
  unidad = EXCLUDED.unidad,
  categoria = EXCLUDED.categoria,
  modulo = EXCLUDED.modulo,
  orden = EXCLUDED.orden;

-- 3) Motor de recálculo por reporte de Casa de Paz.
CREATE OR REPLACE FUNCTION public.fn_recalcular_estados_cdp_reporte(p_reporte_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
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
$function$;

REVOKE ALL ON FUNCTION public.fn_recalcular_estados_cdp_reporte(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.fn_recalcular_estados_cdp_reporte(uuid) TO authenticated;

-- 4) Registro en /avances (cambio visible para el usuario final).
INSERT INTO public.avance (tipo, area, titulo, descripcion, alcance_codigo, fecha_publicacion) VALUES
(
  'TERMINADO', 'Membresía',
  'Estados SSVA: 3 asistencias para Creyente, 3 faltas para Simpatizante y nuevo estado Abandono',
  'Ahora una persona pasa a Creyente al sumar 3 asistencias a su Casa de Paz (con antecedente de Nuevo Convertido o Reconciliado). Si falta 3 reuniones seguidas pasa a Simpatizante, y si lleva 2 meses sin asistir pasa al nuevo estado Abandono; cuando vuelve queda como Reconciliado en Casa de Paz. El Panel del Supervisor permite ajustar estos tiempos.',
  'GLOBAL', now()
);

COMMIT;
