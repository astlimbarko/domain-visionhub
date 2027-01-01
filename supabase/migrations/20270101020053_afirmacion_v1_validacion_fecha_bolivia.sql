-- Solo cambia el límite de fecha para Altar/Bautismo/RSIL.
-- Fiesta y los demás procesos conservan CURRENT_DATE.
-- No modifica datos, zona horaria global, permisos ni reglas SSVA.
DO $migration$
DECLARE
  v_oid regprocedure := 'public.fn_afirmacion_registrar_proceso(uuid, public.proceso_afirmacion_codigo_enum, date, uuid)'::regprocedure;
  v_def text;
  v_old constant text := $old$IF p_fecha IS NULL OR p_fecha > CURRENT_DATE THEN$old$;
  v_new constant text := $new$IF p_fecha IS NULL OR p_fecha > (CASE
    WHEN p_proceso_codigo IN ('ALTAR', 'BAUTISMO', 'RSIL')
      THEN (now() AT TIME ZONE 'America/La_Paz')::date
    ELSE CURRENT_DATE
  END) THEN$new$;
BEGIN
  v_def := pg_get_functiondef(v_oid);
  IF strpos(v_def, v_new) > 0 AND strpos(v_def, v_old) = 0 THEN
    RETURN; -- Ya aplicada.
  END IF;
  IF (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 THEN
    RAISE EXCEPTION 'VALIDACION_FECHA_DIVERGENTE: revisar la funcion vigente antes de migrar';
  END IF;
  -- CREATE OR REPLACE conserva la firma, el OID y los permisos existentes.
  -- Se edita la definición vigente, sin sobreescribir cambios ajenos en su resto.
  EXECUTE replace(v_def, v_old, v_new);
END;
$migration$;
