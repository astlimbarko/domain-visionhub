-- REGLA DE NEGOCIO: membresía solo para bautizados.
-- Una persona NO puede quedar como membresía completada si no está bautizada.
-- Si no está bautizada, permanece bajo reglas normales de SSVA.
--
-- Política aplicada:
-- - "No bautizada" = persona_detalle.bautizado IS DISTINCT FROM true
--   (false o NULL => no cuenta; sin fila detalle => no cuenta).
-- - En INSERT de persona: si viene membresia_completada=true pero no hay bautismo
--   confirmado, se fuerza membresia_completada=false (evita romper flujos que
--   insertan persona antes que persona_detalle).
-- - En UPDATE de persona que intenta completar membresía: se rechaza con excepción
--   clara (para mensaje amigable en UI/API).
-- - En INSERT/UPDATE de persona_detalle: si el bautismo queda no confirmado y la
--   persona ya figura como membresía completada, se fuerza membresia_completada=false.

BEGIN;

CREATE OR REPLACE FUNCTION public.fn_validar_campos_membresia_persona()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_bautizado boolean;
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

  -- Membresía solo para bautizados.
  IF NEW.membresia_completada = true THEN
    SELECT d.bautizado INTO v_bautizado
    FROM public.persona_detalle d
    WHERE d.persona_id = NEW.id
      AND d.fecha_eliminacion IS NULL;

    IF v_bautizado IS DISTINCT FROM true THEN
      IF TG_OP = 'INSERT' THEN
        -- Evita romper inserts que crean persona antes de persona_detalle.
        NEW.membresia_completada := false;
      ELSE
        RAISE EXCEPTION 'MEMBRESIA_REQUIERE_BAUTISMO: no se puede completar la membresía si la persona no está bautizada'
          USING ERRCODE = 'P0001';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fn_validar_campos_membresia_detalle()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
BEGIN
  -- Si la persona no está bautizada (false/null), no puede quedar como membresía completada.
  IF NEW.bautizado IS DISTINCT FROM true THEN
    UPDATE public.persona
    SET membresia_completada = false
    WHERE id = NEW.persona_id
      AND membresia_completada = true
      AND fecha_eliminacion IS NULL;
  END IF;

  RETURN NEW;
END;
$function$;

COMMIT;
