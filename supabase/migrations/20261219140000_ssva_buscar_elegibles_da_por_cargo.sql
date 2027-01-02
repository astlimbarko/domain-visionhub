-- SSVA (lectura/diagnóstico): identifica personas elegibles para DA por cargo eclesial vigente.
-- Regla: ver harness/05-estados-ssva/requirements.md ("Regla vigente — DA por cargo eclesial").
-- Esta migración NO modifica datos ni regulariza estados: solo crea una función de búsqueda.
-- La regularización (habilitar DA + fn_transicionar_estado con motivo
-- "Discípulo activo por cargo eclesial vigente", idempotente) va en una migración separada.

BEGIN;

CREATE OR REPLACE FUNCTION public.fn_ssva_candidatos_da_por_cargo()
RETURNS TABLE (
  iglesia_id uuid,
  persona_id uuid,
  nombre_completo text,
  estado_actual_sigla text,
  fuente text,
  cargo_codigo text,
  cargo_nombre text,
  estructura_id uuid,
  estructura_nombre text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = 'public'
AS $function$
  WITH cargos_elegibles AS (
    -- Cargos eclesiales elegibles (excluye SUBLIDER_CDP/SUBLIDER_RED, ANFITRION, OPERADOR y ENCARGADO_* administrativos).
    SELECT c.id, c.codigo, c.nombre
    FROM cargo c
    WHERE c.fecha_eliminacion IS NULL
      AND c.codigo IN (
        'PASTOR','ANCIANO','DIACONO','MINISTRO','EVANGELISTA',
        'LIDER_CDP','LIDER_RED','LIDER_DEPARTAMENTO','LIDER_JOVENES','LIDER_MINISTERIO',
        'APOSTOL','PROFETA','MAESTRO','SUPERVISOR_VISION_ACCION'
      )
  ),
  estado_actual AS (
    SELECT pe.persona_id, e.sigla
    FROM persona_estado pe
    JOIN estado e ON e.id = pe.estado_id
    WHERE pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL
  ),
  -- Pastor/cargos registrados directamente sobre la persona/iglesia.
  src_persona_cargo AS (
    SELECT pc.iglesia_id, pc.persona_id, 'persona_cargo'::text AS fuente,
           ce.codigo AS cargo_codigo, ce.nombre AS cargo_nombre,
           NULL::uuid AS estructura_id, NULL::text AS estructura_nombre
    FROM persona_cargo pc
    JOIN cargos_elegibles ce ON ce.id = pc.cargo_id
    JOIN persona p ON p.id = pc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = pc.iglesia_id AND i.fecha_eliminacion IS NULL
    WHERE pc.fecha_fin IS NULL AND pc.fecha_eliminacion IS NULL
  ),
  -- Líder titular de Casa de Paz (SUBLIDER_CDP queda fuera por lista de elegibles).
  src_cdp AS (
    SELECT cc.iglesia_id, cc.persona_id, 'casa_de_paz_cargo'::text AS fuente,
           ce.codigo, ce.nombre,
           cc.casa_de_paz_id AS estructura_id, cdp.nombre AS estructura_nombre
    FROM casa_de_paz_cargo cc
    JOIN cargos_elegibles ce ON ce.id = cc.cargo_id
    JOIN persona p ON p.id = cc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = cc.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN casa_de_paz cdp ON cdp.id = cc.casa_de_paz_id AND cdp.fecha_eliminacion IS NULL
    WHERE cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
  ),
  -- Líder titular de red (SUBLIDER_RED queda fuera por lista de elegibles).
  src_red AS (
    SELECT rc.iglesia_id, rc.persona_id, 'red_cargo'::text AS fuente,
           ce.codigo, ce.nombre,
           rc.red_id AS estructura_id, r.nombre AS estructura_nombre
    FROM red_cargo rc
    JOIN cargos_elegibles ce ON ce.id = rc.cargo_id
    JOIN persona p ON p.id = rc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = rc.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN red r ON r.id = rc.red_id AND r.fecha_eliminacion IS NULL
    WHERE rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
  ),
  -- Líder de departamento/jóvenes/ministerio (estructura departamento).
  src_departamento AS (
    SELECT dc.iglesia_id, dc.persona_id, 'departamento_cargo'::text AS fuente,
           ce.codigo, ce.nombre,
           dc.departamento_id AS estructura_id, d.nombre AS estructura_nombre
    FROM departamento_cargo dc
    JOIN cargos_elegibles ce ON ce.id = dc.cargo_id
    JOIN persona p ON p.id = dc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = dc.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN departamento d ON d.id = dc.departamento_id AND d.fecha_eliminacion IS NULL AND d.activo = true
    WHERE dc.fecha_fin IS NULL AND dc.fecha_eliminacion IS NULL
  ),
  -- Quien lidera un ministerio activo (participación con liderazgo).
  src_ministerio_lider AS (
    SELECT mp.iglesia_id, mp.persona_id, 'ministerio_persona_lider'::text AS fuente,
           'LIDER_MINISTERIO'::text AS cargo_codigo, 'Líder de Ministerio (es_lider)'::text AS cargo_nombre,
           mp.ministerio_id AS estructura_id, m.nombre AS estructura_nombre
    FROM ministerio_persona mp
    JOIN persona p ON p.id = mp.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = mp.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN ministerio m ON m.id = mp.ministerio_id AND m.fecha_eliminacion IS NULL AND m.activo = true
    WHERE mp.es_lider = true
      AND mp.fecha_fin IS NULL AND mp.fecha_eliminacion IS NULL
  ),
  -- Designación vigente como evangelista (tabla persona_evangelista).
  src_evangelista AS (
    SELECT pe.iglesia_id, pe.persona_id, 'persona_evangelista'::text AS fuente,
           'EVANGELISTA'::text AS cargo_codigo, 'Evangelista (designación vigente)'::text AS cargo_nombre,
           NULL::uuid AS estructura_id, NULL::text AS estructura_nombre
    FROM persona_evangelista pe
    JOIN persona p ON p.id = pe.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = pe.iglesia_id AND i.fecha_eliminacion IS NULL
    WHERE pe.activo = true AND pe.fecha_eliminacion IS NULL
  ),
  union_fuentes AS (
    SELECT * FROM src_persona_cargo
    UNION ALL SELECT * FROM src_cdp
    UNION ALL SELECT * FROM src_red
    UNION ALL SELECT * FROM src_departamento
    UNION ALL SELECT * FROM src_ministerio_lider
    UNION ALL SELECT * FROM src_evangelista
  )
  SELECT
    u.iglesia_id,
    u.persona_id,
    fn_nombre_completo(p) AS nombre_completo,
    ea.sigla AS estado_actual_sigla,
    u.fuente,
    u.cargo_codigo,
    u.cargo_nombre,
    u.estructura_id,
    u.estructura_nombre
  FROM union_fuentes u
  JOIN persona p ON p.id = u.persona_id
  LEFT JOIN estado_actual ea ON ea.persona_id = u.persona_id
  -- No mostrar como "candidato a regularizar" a quien ya está en DA; igual queda visible en la consulta base
  -- si se quiere auditar, pero la función se usa para BUSCAR elegibles. Se filtra DA solo en la vista de pendientes.
  ORDER BY u.iglesia_id, nombre_completo, u.cargo_codigo, u.fuente;
$function$;

COMMENT ON FUNCTION public.fn_ssva_candidatos_da_por_cargo() IS
'Búsqueda (solo lectura) de personas activas con cargo eclesial elegible vigente que deberían ser DA por cargo. Excluye SUBLIDER_CDP/SUBLIDER_RED, ANFITRION, OPERADOR y ENCARGADO_*. No modifica datos.';

-- Resumen de consulta (read-only): conteo por iglesia y estado actual.
DO $$
DECLARE
  v_total bigint;
  v_pendientes bigint;
  r record;
BEGIN
  SELECT count(*) INTO v_total FROM public.fn_ssva_candidatos_da_por_cargo();
  SELECT count(*) INTO v_pendientes
  FROM (
    SELECT DISTINCT persona_id
    FROM public.fn_ssva_candidatos_da_por_cargo()
    WHERE coalesce(estado_actual_sigla, '') <> 'DA'
  ) x;

  RAISE NOTICE 'SSVA DA-por-cargo: % filas (persona×fuente×cargo) elegibles; % personas distintas pendientes de DA.', v_total, v_pendientes;

  FOR r IN
    SELECT iglesia_id, coalesce(estado_actual_sigla, '(sin estado)') AS estado_actual, count(DISTINCT persona_id) AS personas
    FROM public.fn_ssva_candidatos_da_por_cargo()
    GROUP BY iglesia_id, coalesce(estado_actual_sigla, '(sin estado)')
    ORDER BY iglesia_id, estado_actual
  LOOP
    RAISE NOTICE '  iglesia=% estado=% personas=%', r.iglesia_id, r.estado_actual, r.personas;
  END LOOP;
END $$;

COMMIT;
