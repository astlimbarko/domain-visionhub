-- SSVA: regulariza DA por cargo eclesial vigente (solo elegibles por cargo).
-- Regla: harness/05-estados-ssva/requirements.md ("Regla vigente — DA por cargo eclesial").
-- Alcance confirmado: solo personas elegibles por cargo vigente; no toca otros casos.
-- Idempotente: omite personas que ya están en DA.

BEGIN;

-- 1) Habilitar DA en catálogo (necesario para fn_transicionar_estado / trg_validar_estado_activo).
UPDATE public.estado
SET activo = true,
    nombre = COALESCE(nombre, 'Discípulo Activo'),
    descripcion = COALESCE(descripcion, 'Discípulo activo por seguimiento/cargo eclesial vigente.')
WHERE sigla = 'DA';

-- 2) Función de soporte: ¿la persona tiene un cargo eclesial elegible vigente?
--    Excluye SUBLIDER_CDP/SUBLIDER_RED, ANFITRION, OPERADOR y ENCARGADO_*.
CREATE OR REPLACE FUNCTION public.fn_tiene_cargo_eclesial_vigente(p_persona_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = 'public'
AS $function$
  WITH cargos_elegibles AS (
    SELECT c.id
    FROM cargo c
    WHERE c.fecha_eliminacion IS NULL
      AND c.codigo IN (
        'PASTOR','ANCIANO','DIACONO','MINISTRO','EVANGELISTA',
        'LIDER_CDP','LIDER_RED','LIDER_DEPARTAMENTO','LIDER_JOVENES','LIDER_MINISTERIO',
        'APOSTOL','PROFETA','MAESTRO','SUPERVISOR_VISION_ACCION'
      )
  )
  SELECT EXISTS (
    SELECT 1
    FROM persona_cargo pc
    JOIN cargos_elegibles ce ON ce.id = pc.cargo_id
    JOIN persona p ON p.id = pc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = pc.iglesia_id AND i.fecha_eliminacion IS NULL
    WHERE pc.persona_id = p_persona_id
      AND pc.fecha_fin IS NULL AND pc.fecha_eliminacion IS NULL
  )
  OR EXISTS (
    SELECT 1
    FROM casa_de_paz_cargo cc
    JOIN cargos_elegibles ce ON ce.id = cc.cargo_id
    JOIN persona p ON p.id = cc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = cc.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN casa_de_paz cdp ON cdp.id = cc.casa_de_paz_id AND cdp.fecha_eliminacion IS NULL
    WHERE cc.persona_id = p_persona_id
      AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
  )
  OR EXISTS (
    SELECT 1
    FROM red_cargo rc
    JOIN cargos_elegibles ce ON ce.id = rc.cargo_id
    JOIN persona p ON p.id = rc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = rc.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN red r ON r.id = rc.red_id AND r.fecha_eliminacion IS NULL
    WHERE rc.persona_id = p_persona_id
      AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
  )
  OR EXISTS (
    SELECT 1
    FROM departamento_cargo dc
    JOIN cargos_elegibles ce ON ce.id = dc.cargo_id
    JOIN persona p ON p.id = dc.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = dc.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN departamento d ON d.id = dc.departamento_id AND d.fecha_eliminacion IS NULL AND d.activo = true
    WHERE dc.persona_id = p_persona_id
      AND dc.fecha_fin IS NULL AND dc.fecha_eliminacion IS NULL
  )
  OR EXISTS (
    SELECT 1
    FROM ministerio_persona mp
    JOIN persona p ON p.id = mp.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = mp.iglesia_id AND i.fecha_eliminacion IS NULL
    JOIN ministerio m ON m.id = mp.ministerio_id AND m.fecha_eliminacion IS NULL AND m.activo = true
    WHERE mp.persona_id = p_persona_id
      AND mp.es_lider = true
      AND mp.fecha_fin IS NULL AND mp.fecha_eliminacion IS NULL
  )
  OR EXISTS (
    SELECT 1
    FROM persona_evangelista pe
    JOIN persona p ON p.id = pe.persona_id AND p.fecha_eliminacion IS NULL
    JOIN iglesia i ON i.id = pe.iglesia_id AND i.fecha_eliminacion IS NULL
    WHERE pe.persona_id = p_persona_id
      AND pe.activo = true AND pe.fecha_eliminacion IS NULL
  );
$function$;

COMMENT ON FUNCTION public.fn_tiene_cargo_eclesial_vigente(uuid) IS
'True si la persona tiene cargo eclesial elegible vigente (excluye sublíderes/ANFITRION/OPERADOR/ENCARGADO_*). Usada por SSVA para proteger/regularizar DA.';

-- 3) Regularización: solo elegibles por cargo vigente que NO están ya en DA.
--    Conserva historial (fn_transicionar_estado cierra anterior y abre DA).
DO $$
DECLARE
  r record;
  v_procesadas int := 0;
BEGIN
  FOR r IN
    SELECT DISTINCT c.persona_id
    FROM public.fn_ssva_candidatos_da_por_cargo() c
    WHERE coalesce(c.estado_actual_sigla, '') <> 'DA'
  LOOP
    PERFORM public.fn_transicionar_estado(
      r.persona_id,
      'DA',
      current_date,
      'Discípulo activo por cargo eclesial vigente',
      true
    );
    v_procesadas := v_procesadas + 1;
  END LOOP;

  RAISE NOTICE 'SSVA DA-por-cargo: % personas regularizadas a DA.', v_procesadas;
END $$;

COMMIT;
