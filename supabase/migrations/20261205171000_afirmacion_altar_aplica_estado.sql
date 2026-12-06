-- Afirmación: al registrar proceso ALTAR, aplica transición de estado SSVA.

CREATE OR REPLACE FUNCTION public.fn_afirmacion_registrar_proceso(
  p_persona_id uuid, p_proceso_codigo proceso_afirmacion_codigo_enum, p_fecha date,
  p_evento_id uuid DEFAULT NULL
)
 RETURNS uuid
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id UUID;
  v_id UUID;
  v_campana_id UUID;
  v_campana_fija UUID;
BEGIN
  SELECT iglesia_id INTO v_iglesia_id FROM persona WHERE id = p_persona_id AND fecha_eliminacion IS NULL;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'PERSONA_INEXISTENTE: la persona no existe' USING ERRCODE = 'P0001';
  END IF;
  IF NOT fn_puede_gestionar_afirmacion(v_iglesia_id) THEN
    RAISE EXCEPTION 'AFIRMACION_SIN_PERMISO: no tiene permiso para registrar este proceso' USING ERRCODE = 'P0001';
  END IF;
  IF p_fecha IS NULL OR p_fecha > CURRENT_DATE THEN
    RAISE EXCEPTION 'FECHA_INVALIDA: la fecha no puede estar vacia ni ser futura' USING ERRCODE = 'P0001';
  END IF;

  v_campana_fija := fn_colaborador_campana_fija(v_iglesia_id);
  v_campana_id := COALESCE(v_campana_fija, p_evento_id);

  IF v_campana_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM campana_afirmacion c
    WHERE c.id = v_campana_id
      AND c.fecha_eliminacion IS NULL
      AND (c.iglesia_id = v_iglesia_id OR fn_son_madre_satelite_vigente(c.iglesia_id, v_iglesia_id))
  ) THEN
    RAISE EXCEPTION 'CAMPANA_INVALIDA: la campaña no existe en esta iglesia' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona_proceso_afirmacion (persona_id, iglesia_id, proceso_codigo, fecha, campana_id)
  VALUES (p_persona_id, v_iglesia_id, p_proceso_codigo, p_fecha, v_campana_id)
  RETURNING id INTO v_id;

  -- Regla SSVA: altar de Afirmación define estado de iglesia.
  IF p_proceso_codigo = 'ALTAR' THEN
    PERFORM fn_aplicar_estado_altar(p_persona_id, v_iglesia_id, 'AFIRMACION', p_fecha);
  END IF;

  RETURN v_id;
END;
$function$;

GRANT EXECUTE ON FUNCTION public.fn_afirmacion_registrar_proceso(uuid, proceso_afirmacion_codigo_enum, date, uuid) TO authenticated;
