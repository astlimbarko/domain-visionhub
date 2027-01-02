-- VisionHub -- SSVA: backfill global de estados, alta obligatoria y métricas (2026-12-19).
--
-- Decisiones del owner (2026-12-19, continuación de los tiempos SSVA):
-- - Nadie puede quedar sin estado SSVA: trigger AFTER INSERT en persona crea SIM.
-- - Backfill de las 616 personas activas sin estado vigente:
--     * 12 con proceso ALTAR vigente -> NC (fecha del primer altar, excepción
--       pedida por el owner).
--     * 5 con última asistencia >= 60 días -> ABANDONO.
--     * 599 restantes -> SIM.
-- - Barrido global por métricas para el resto de las personas activas:
--     * 60+ días sin asistir a ninguna CdP de su iglesia -> ABANDONO.
--     * 3 ausencias consecutivas en los últimos reportes de su CdP principal
--       -> SIM (salvo que esté en ABANDONO/SIM).
--     * asistencia al último reporte de su CdP principal -> CRE/RE_CDP según
--       antecedentes y asistencias acumuladas (mismas reglas de
--       fn_recalcular_estados_cdp_reporte).
-- - Se conserva el historial: cada cambio usa fn_transicionar_estado, que
--   cierra el estado vigente y agrega uno nuevo con motivo auditable.
-- - Se expone fn_ssva_auditoria_personas para revisar métricas y estado
--   propuesto por persona (base para la purga posterior).

BEGIN;

-- 1) Alta obligatoria de estado SSVA (SIM) al crear una persona.
CREATE OR REPLACE FUNCTION public.fn_persona_estado_inicial()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = 'public'
AS $function$
DECLARE
  v_estado_id uuid;
BEGIN
  IF NEW.fecha_eliminacion IS NOT NULL THEN
    RETURN NEW;
  END IF;

  SELECT id INTO v_estado_id
  FROM public.estado
  WHERE sigla = 'SIM' AND fecha_eliminacion IS NULL;

  IF v_estado_id IS NULL THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.persona_estado pe
    WHERE pe.persona_id = NEW.id
      AND pe.fecha_fin IS NULL
      AND pe.fecha_eliminacion IS NULL
  ) THEN
    INSERT INTO public.persona_estado
      (iglesia_id, persona_id, estado_id, fecha_inicio, motivo, es_automatico)
    VALUES
      (NEW.iglesia_id, NEW.id, v_estado_id, CURRENT_DATE, 'Alta de persona', true);
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_persona_estado_inicial ON public.persona;
CREATE TRIGGER trg_persona_estado_inicial
  AFTER INSERT ON public.persona
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_persona_estado_inicial();

-- 2) Membresía (Nuevos): conservar que una persona nueva no-visita parta como
--    NC; el trigger ya crea SIM, así que se ajusta el estado inicial creado.
CREATE OR REPLACE FUNCTION public.fn_guardar_membresia_nuevos(p_iglesia_id uuid, p_payload jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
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

  -- SSVA (2026-12-19): el trigger de alta ya creó el estado inicial SIM.
  -- Si es una persona nueva que ingresa por Membresía (Nuevos) y no es visita,
  -- se mantiene la regla previa de partir como NC (y no como SIM).
  IF NOT v_es_actualizar THEN
    UPDATE persona_estado pe
       SET estado_id = (SELECT id FROM estado WHERE sigla = CASE WHEN v_es_visita THEN 'SIM' ELSE 'NC' END),
           motivo = 'Membresía desde 0',
           es_automatico = false
     WHERE pe.persona_id = v_persona_id
       AND pe.fecha_fin IS NULL
       AND pe.fecha_eliminacion IS NULL
       AND pe.motivo = 'Alta de persona';
    IF NOT FOUND THEN
      PERFORM fn_transicionar_estado(v_persona_id, CASE WHEN v_es_visita THEN 'SIM' ELSE 'NC' END, CURRENT_DATE, 'Membresía desde 0', false);
    END IF;
  ELSE
    SELECT EXISTS (SELECT 1 FROM persona_estado WHERE persona_id=v_persona_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL) INTO v_tiene_estado;
    IF NOT v_tiene_estado THEN
      PERFORM fn_transicionar_estado(v_persona_id, CASE WHEN v_es_visita THEN 'SIM' ELSE 'NC' END, CURRENT_DATE, 'Membresía desde 0', false);
    END IF;
  END IF;

  RETURN jsonb_build_object('persona_id', v_persona_id,
    'nombre_completo', (SELECT fn_nombre_completo(p) FROM persona p WHERE p.id=v_persona_id),
    'casa_de_paz_id', v_casa_de_paz_id, 'sin_casa_de_paz', v_casa_de_paz_id IS NULL, 'actualizada', v_es_actualizar);
END;
$function$;

GRANT EXECUTE ON FUNCTION public.fn_guardar_membresia_nuevos(uuid, jsonb) TO authenticated;

-- 3) Backfill de personas activas sin estado vigente.
WITH sin_estado AS (
  SELECT p.id, p.iglesia_id
  FROM public.persona p
  WHERE p.fecha_eliminacion IS NULL
    AND NOT EXISTS (
      SELECT 1
      FROM public.persona_estado pe
      WHERE pe.persona_id = p.id
        AND pe.fecha_fin IS NULL
        AND pe.fecha_eliminacion IS NULL
    )
),
datos AS (
  SELECT
    s.id,
    s.iglesia_id,
    alt.primera_altar,
    u.ultima_asistencia,
    greatest(1, coalesce(public.fn_criterio(s.iglesia_id, 'DIAS_PARA_ABANDONO')::int, 60)) AS dias_abandono
  FROM sin_estado s
  LEFT JOIN LATERAL (
    SELECT min(ppa.fecha) AS primera_altar
    FROM public.persona_proceso_afirmacion ppa
    WHERE ppa.persona_id = s.id
      AND ppa.fecha_eliminacion IS NULL
      AND ppa.proceso_codigo = 'ALTAR'
  ) alt ON true
  LEFT JOIN LATERAL (
    SELECT max(r.fecha_reunion) AS ultima_asistencia
    FROM public.casa_de_paz_asistencia a
    JOIN public.casa_de_paz_reporte r ON r.id = a.reporte_id
    WHERE a.persona_id = s.id
      AND a.fecha_eliminacion IS NULL
      AND r.fecha_eliminacion IS NULL
      AND r.iglesia_id = s.iglesia_id
  ) u ON true
),
clasif AS (
  SELECT d.*,
    CASE
      WHEN d.primera_altar IS NOT NULL THEN 'NC'
      WHEN d.ultima_asistencia IS NOT NULL
        AND CURRENT_DATE - d.ultima_asistencia >= d.dias_abandono THEN 'ABANDONO'
      ELSE 'SIM'
    END AS sigla
  FROM datos d
)
INSERT INTO public.persona_estado
  (iglesia_id, persona_id, estado_id, fecha_inicio, motivo, es_automatico)
SELECT
  c.iglesia_id,
  c.id,
  e.id,
  CASE WHEN c.primera_altar IS NOT NULL THEN c.primera_altar ELSE CURRENT_DATE END,
  CASE
    WHEN c.sigla = 'NC' THEN 'Altar (normalización SSVA)'
    WHEN c.sigla = 'ABANDONO' THEN format('Backfill SSVA: %s días sin asistir', CURRENT_DATE - c.ultima_asistencia)
    ELSE 'Backfill SSVA: persona sin estado'
  END,
  c.sigla <> 'NC'
FROM clasif c
JOIN public.estado e ON e.sigla = c.sigla AND e.fecha_eliminacion IS NULL;

-- 4) Métricas y propuesta de estado por persona (uso interno + RPC autorizado).
CREATE OR REPLACE FUNCTION public._fn_ssva_auditoria_personas(p_iglesia_id uuid DEFAULT NULL)
RETURNS TABLE (
  persona_id uuid,
  iglesia_id uuid,
  estado_actual text,
  fecha_inicio_estado date,
  estado_propuesto text,
  motivo_propuesta text,
  tiene_casa_de_paz_principal boolean,
  asistencias_total integer,
  ultima_asistencia date,
  dias_sin_asistir integer,
  reportes_recientes integer,
  ausencias_consecutivas integer,
  asistio_ultimo_reporte boolean,
  asistencias_acumuladas integer,
  tuvo_creyente boolean,
  tuvo_nc_re boolean,
  primera_historia date,
  procesos_altar integer,
  primera_altar date,
  membresia_completada boolean,
  tiene_cuenta boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH act AS (
    SELECT p.id, p.iglesia_id, p.membresia_completada, p.usuario_id
    FROM public.persona p
    WHERE p.fecha_eliminacion IS NULL
      AND (p_iglesia_id IS NULL OR p.iglesia_id = p_iglesia_id)
  ),
  est AS (
    SELECT DISTINCT ON (pe.persona_id) pe.persona_id, e.sigla, pe.fecha_inicio
    FROM public.persona_estado pe
    JOIN public.estado e ON e.id = pe.estado_id
    WHERE pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL
    ORDER BY pe.persona_id, pe.fecha_inicio DESC
  ),
  memb AS (
    SELECT DISTINCT ON (cm.persona_id) cm.persona_id, cm.casa_de_paz_id
    FROM public.casa_de_paz_membresia cm
    WHERE cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL AND cm.es_principal
    ORDER BY cm.persona_id, cm.fecha_inicio DESC
  ),
  ultasis AS (
    SELECT a.persona_id, max(r.fecha_reunion) AS ultima, count(*)::int AS n_asist
    FROM public.casa_de_paz_asistencia a
    JOIN public.casa_de_paz_reporte r ON r.id = a.reporte_id
    JOIN public.persona p ON p.id = a.persona_id
    WHERE a.fecha_eliminacion IS NULL AND r.fecha_eliminacion IS NULL
      AND r.iglesia_id = p.iglesia_id
    GROUP BY a.persona_id
  ),
  hist AS (
    SELECT pe.persona_id,
      bool_or(e.sigla = 'CRE') AS ever_cre,
      bool_or(e.sigla IN ('NC', 'RE')) AS ever_ncre,
      min(pe.fecha_inicio) FILTER (WHERE e.sigla IN ('NC', 'NC_CDP', 'RE', 'RE_CDP')) AS primera_hist
    FROM public.persona_estado pe
    JOIN public.estado e ON e.id = pe.estado_id
    WHERE pe.fecha_eliminacion IS NULL
    GROUP BY pe.persona_id
  ),
  altar AS (
    SELECT ppa.persona_id, count(*)::int AS n_altar, min(ppa.fecha) AS primera_altar
    FROM public.persona_proceso_afirmacion ppa
    WHERE ppa.fecha_eliminacion IS NULL AND ppa.proceso_codigo = 'ALTAR'
    GROUP BY ppa.persona_id
  ),
  recent AS (
    SELECT x.persona_id, x.casa_de_paz_id,
      count(*)::int AS total_rep,
      count(*) FILTER (WHERE NOT x.asistio)::int AS ausentes,
      bool_or(x.asistio) FILTER (WHERE x.rn = 1) AS ultimo_asistio
    FROM (
      SELECT m.persona_id, m.casa_de_paz_id, r.id,
        row_number() OVER (
          PARTITION BY m.persona_id
          ORDER BY r.fecha_reunion DESC, r.fecha_creacion DESC
        ) AS rn,
        greatest(1, coalesce(public.fn_criterio(p.iglesia_id, 'AUSENCIAS_SIMPATIZANTE')::int, 3)) AS umbral,
        EXISTS (
          SELECT 1 FROM public.casa_de_paz_asistencia a
          WHERE a.reporte_id = r.id
            AND a.persona_id = m.persona_id
            AND a.fecha_eliminacion IS NULL
        ) AS asistio
      FROM memb m
      JOIN public.persona p ON p.id = m.persona_id
      JOIN public.casa_de_paz_reporte r
        ON r.casa_de_paz_id = m.casa_de_paz_id AND r.fecha_eliminacion IS NULL
    ) x
    WHERE x.rn <= x.umbral
    GROUP BY x.persona_id, x.casa_de_paz_id
  ),
  acum AS (
    SELECT h.persona_id, count(DISTINCT r.id)::int AS n_acum
    FROM hist h
    JOIN memb m ON m.persona_id = h.persona_id AND h.primera_hist IS NOT NULL
    JOIN public.casa_de_paz_reporte r
      ON r.casa_de_paz_id = m.casa_de_paz_id
      AND r.fecha_eliminacion IS NULL
      AND r.fecha_reunion >= h.primera_hist
      AND r.fecha_reunion <= CURRENT_DATE
    JOIN public.casa_de_paz_asistencia a
      ON a.reporte_id = r.id
      AND a.persona_id = h.persona_id
      AND a.fecha_eliminacion IS NULL
    GROUP BY h.persona_id
  ),
  metrics AS (
    SELECT
      a.id AS persona_id,
      a.iglesia_id,
      e.sigla AS estado_actual,
      e.fecha_inicio AS fecha_inicio_estado,
      a.membresia_completada,
      (a.usuario_id IS NOT NULL) AS tiene_cuenta,
      (m.casa_de_paz_id IS NOT NULL) AS tiene_cdp_principal,
      u.ultima AS ultima_asistencia,
      coalesce(u.n_asist, 0)::int AS asistencias_total,
      CASE WHEN u.ultima IS NULL THEN NULL ELSE (CURRENT_DATE - u.ultima)::int END AS dias_sin_asistir,
      coalesce(rec.total_rep, 0)::int AS reportes_recientes,
      coalesce(rec.ausentes, 0)::int AS ausencias_consecutivas,
      coalesce(rec.ultimo_asistio, false) AS asistio_ultimo_reporte,
      coalesce(ac.n_acum, 0)::int AS asistencias_acumuladas,
      coalesce(h.ever_cre, false) AS tuvo_creyente,
      coalesce(h.ever_ncre, false) AS tuvo_nc_re,
      h.primera_hist AS primera_historia,
      coalesce(alt.n_altar, 0)::int AS procesos_altar,
      alt.primera_altar,
      greatest(1, coalesce(public.fn_criterio(a.iglesia_id, 'DIAS_PARA_ABANDONO')::int, 60)) AS umbral_abandono,
      greatest(1, coalesce(public.fn_criterio(a.iglesia_id, 'AUSENCIAS_SIMPATIZANTE')::int, 3)) AS umbral_ausencias,
      greatest(1, coalesce(public.fn_criterio(a.iglesia_id, 'VISITAS_PARA_CRE')::int, 3)) AS umbral_cre
    FROM act a
    LEFT JOIN est e ON e.persona_id = a.id
    LEFT JOIN memb m ON m.persona_id = a.id
    LEFT JOIN ultasis u ON u.persona_id = a.id
    LEFT JOIN hist h ON h.persona_id = a.id
    LEFT JOIN altar alt ON alt.persona_id = a.id
    LEFT JOIN recent rec ON rec.persona_id = a.id
    LEFT JOIN acum ac ON ac.persona_id = a.id
  ),
  base AS (
    SELECT mt.*,
      CASE
        WHEN mt.estado_actual IS NULL AND mt.procesos_altar > 0 THEN 'NC'
        WHEN mt.estado_actual IS NULL THEN 'SIM'
        ELSE mt.estado_actual
      END AS st_eff
    FROM metrics mt
  ),
  prop AS (
    SELECT b.*,
      CASE
        WHEN b.ultima_asistencia IS NOT NULL
          AND b.dias_sin_asistir >= b.umbral_abandono
          AND b.st_eff IS DISTINCT FROM 'ABANDONO' THEN 'ABANDONO'
        WHEN b.ultima_asistencia IS NOT NULL
          AND b.dias_sin_asistir >= b.umbral_abandono THEN b.st_eff
        WHEN b.tiene_cdp_principal AND b.reportes_recientes > 0 AND b.asistio_ultimo_reporte THEN
          CASE
            WHEN b.st_eff = 'ABANDONO' THEN 'RE_CDP'
            WHEN b.st_eff = 'SIM'
              AND (b.tuvo_creyente OR (b.tuvo_nc_re AND b.asistencias_acumuladas >= b.umbral_cre)) THEN 'CRE'
            WHEN b.st_eff IN ('NC', 'NC_CDP')
              AND (b.tuvo_nc_re AND b.asistencias_acumuladas >= b.umbral_cre) THEN 'CRE'
            WHEN b.st_eff IN ('NC', 'NC_CDP') THEN 'RE_CDP'
            WHEN b.st_eff IN ('RE', 'RE_CDP')
              AND (b.tuvo_creyente OR (b.tuvo_nc_re AND b.asistencias_acumuladas >= b.umbral_cre)) THEN 'CRE'
            ELSE b.st_eff
          END
        WHEN b.st_eff NOT IN ('SIM', 'ABANDONO')
          AND b.reportes_recientes >= b.umbral_ausencias
          AND b.ausencias_consecutivas >= b.umbral_ausencias THEN 'SIM'
        ELSE b.st_eff
      END AS estado_propuesto
    FROM base b
  )
  SELECT
    pr.persona_id,
    pr.iglesia_id,
    pr.estado_actual,
    pr.fecha_inicio_estado,
    pr.estado_propuesto,
    CASE
      WHEN pr.estado_propuesto = pr.st_eff THEN 'Sin cambios'
      WHEN pr.estado_propuesto = 'ABANDONO'
        THEN format('%s días sin asistir (umbral %s)', pr.dias_sin_asistir, pr.umbral_abandono)
      WHEN pr.estado_propuesto = 'SIM'
        THEN format('%s ausencias consecutivas en su CdP', pr.ausencias_consecutivas)
      WHEN pr.estado_propuesto = 'CRE' THEN 'Cumple regla de Creyente en su CdP'
      WHEN pr.estado_propuesto = 'RE_CDP' THEN 'Retorno/asistencia en su CdP'
      ELSE 'Regla SSVA'
    END AS motivo_propuesta,
    pr.tiene_cdp_principal,
    pr.asistencias_total,
    pr.ultima_asistencia,
    pr.dias_sin_asistir,
    pr.reportes_recientes,
    pr.ausencias_consecutivas,
    pr.asistio_ultimo_reporte,
    pr.asistencias_acumuladas,
    pr.tuvo_creyente,
    pr.tuvo_nc_re,
    pr.primera_historia,
    pr.procesos_altar,
    pr.primera_altar,
    pr.membresia_completada,
    pr.tiene_cuenta
  FROM prop pr;
$function$;

REVOKE ALL ON FUNCTION public._fn_ssva_auditoria_personas(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fn_ssva_auditoria_personas(p_iglesia_id uuid DEFAULT NULL)
RETURNS TABLE (
  persona_id uuid,
  iglesia_id uuid,
  estado_actual text,
  fecha_inicio_estado date,
  estado_propuesto text,
  motivo_propuesta text,
  tiene_casa_de_paz_principal boolean,
  asistencias_total integer,
  ultima_asistencia date,
  dias_sin_asistir integer,
  reportes_recientes integer,
  ausencias_consecutivas integer,
  asistio_ultimo_reporte boolean,
  asistencias_acumuladas integer,
  tuvo_creyente boolean,
  tuvo_nc_re boolean,
  primera_historia date,
  procesos_altar integer,
  primera_altar date,
  membresia_completada boolean,
  tiene_cuenta boolean
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT (
    public.fn_es_super_admin()
    OR (
      p_iglesia_id IS NOT NULL
      AND (public.fn_es_operativo_en(p_iglesia_id) OR public.fn_es_pastor_en(p_iglesia_id))
    )
  ) THEN
    RAISE EXCEPTION 'SSVA_SIN_PERMISO: no tiene permiso para consultar las métricas SSVA'
      USING ERRCODE = 'P0001';
  END IF;

  RETURN QUERY SELECT * FROM public._fn_ssva_auditoria_personas(p_iglesia_id);
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_ssva_auditoria_personas(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_ssva_auditoria_personas(uuid) TO authenticated;

-- 5) Barrido global: aplicar las transiciones que propone el motor de métricas.
DO $do$
DECLARE
  r record;
  v_aplicadas int := 0;
BEGIN
  FOR r IN
    SELECT a.persona_id, a.estado_actual, a.estado_propuesto, a.motivo_propuesta
    FROM public._fn_ssva_auditoria_personas(NULL) a
    WHERE a.estado_propuesto IS DISTINCT FROM a.estado_actual
    ORDER BY a.persona_id
  LOOP
    PERFORM public.fn_transicionar_estado(
      r.persona_id,
      r.estado_propuesto::varchar,
      CURRENT_DATE,
      'Barrido SSVA: ' || coalesce(r.motivo_propuesta, 'regla de negocio'),
      true
    );
    v_aplicadas := v_aplicadas + 1;
  END LOOP;
  RAISE NOTICE 'SSVA barrido global: % transiciones aplicadas', v_aplicadas;
END;
$do$;

-- 6) /avances: cambio visible para el usuario final.
INSERT INTO public.avance (tipo, area, titulo, descripcion, alcance_codigo, fecha_publicacion)
SELECT
  'CORRECCION'::public.avance_tipo_enum,
  'Membresía',
  'Todas las personas ya tienen su estado SSVA y los nuevos registros parten como Simpatizante',
  'Ahora toda persona registrada aparece con su estado (Simpatizante, Nuevo Convertido, Creyente, Reconciliado o Abandono) en Personas y en la ficha de su Casa de Paz; antes algunas quedaban sin estado. Los registros nuevos parten como Simpatizante, y quienes llevan 2 meses o más sin asistir a ninguna Casa de Paz se muestran como Abandono.',
  'GLOBAL',
  now()
WHERE NOT EXISTS (
  SELECT 1 FROM public.avance
  WHERE titulo = 'Todas las personas ya tienen su estado SSVA y los nuevos registros parten como Simpatizante'
    AND fecha_eliminacion IS NULL
);

COMMIT;
