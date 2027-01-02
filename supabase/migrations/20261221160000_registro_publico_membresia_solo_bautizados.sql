-- El enlace público conserva el origen y el contacto sin crear membresía si falta bautismo.
-- La ficha bautizada se completa después de guardar los datos extendidos.
BEGIN;

CREATE OR REPLACE FUNCTION public.fn_registrar_persona_via_url(p_slug character varying, p_datos jsonb)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $function$
DECLARE
  v_url casa_paz_url;
  v_persona_id UUID;
  v_intentos INT;
  v_bautizado boolean := coalesce(p_datos->'bautizado' = 'true'::jsonb, false);
BEGIN
  SELECT * INTO v_url FROM casa_paz_url WHERE slug = p_slug AND fecha_eliminacion IS NULL;

  IF NOT FOUND OR v_url.estado <> 'ACTIVO'
     OR NOT fn_config_bool(v_url.iglesia_id, 'REGISTRO_URL_ACTIVO') THEN
    RAISE EXCEPTION 'REGISTRO_URL_NO_DISPONIBLE: el enlace no admite registro en este momento'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT count(*) INTO v_intentos FROM persona_llegada
  WHERE casa_paz_url_id = v_url.id AND fecha_creacion > now() - interval '10 minutes';
  IF v_intentos >= 20 THEN
    RAISE EXCEPTION 'REGISTRO_URL_LIMITE_EXCEDIDO: demasiados registros recientes para este enlace'
      USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO persona (iglesia_id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido,
                        sexo, fecha_nacimiento, ci, correo, membresia_completada)
  VALUES (v_url.iglesia_id, p_datos->>'primer_nombre', p_datos->>'segundo_nombre',
          p_datos->>'primer_apellido', p_datos->>'segundo_apellido',
          (p_datos->>'sexo')::sexo_enum, (p_datos->>'fecha_nacimiento')::date,
          nullif(btrim(p_datos->>'ci'), ''), p_datos->>'correo', false)
  RETURNING id INTO v_persona_id;

  INSERT INTO persona_llegada (iglesia_id, persona_id, motivo_llegada_id, fecha_ingreso,
                                invitado_por_id, casa_paz_url_id)
  VALUES (v_url.iglesia_id, v_persona_id,
          (SELECT id FROM motivo_llegada WHERE codigo = 'INVITACION_PERSONAL'),
          CURRENT_DATE, v_url.persona_id, v_url.id);

  PERFORM fn_guardar_telefono_membresia(v_persona_id, v_url.iglesia_id, p_datos->>'telefono');

  IF v_bautizado THEN
    INSERT INTO persona_detalle (persona_id, estado_civil, grado_instruccion, ocupacion, nacimiento_ciudad)
    VALUES (v_persona_id, (p_datos->>'estado_civil')::estado_civil_enum,
            (p_datos->>'grado_instruccion')::grado_instruccion_enum,
            p_datos->>'ocupacion', p_datos->>'nacimiento_ciudad');

    PERFORM fn_guardar_membresia_extendida(v_persona_id, v_url.iglesia_id, p_datos);

    UPDATE persona SET membresia_completada = true WHERE id = v_persona_id;

    INSERT INTO casa_de_paz_membresia (iglesia_id, casa_de_paz_id, persona_id, es_principal, fecha_inicio)
    VALUES (v_url.iglesia_id, v_url.casa_de_paz_id, v_persona_id, true, CURRENT_DATE);
  ELSE
    INSERT INTO persona_detalle (persona_id, bautizado)
    VALUES (v_persona_id, false)
    ON CONFLICT (persona_id) DO UPDATE SET bautizado = false;
  END IF;

  RETURN jsonb_build_object(
    'persona_id', v_persona_id,
    'membresia_completada', v_bautizado,
    'nombre_completo', (SELECT fn_nombre_completo(p) FROM persona p WHERE p.id = v_persona_id),
    'casa_de_paz_nombre', fn_etiqueta_cdp(v_url.casa_de_paz_id)
  );
END;
$function$;

COMMIT;
