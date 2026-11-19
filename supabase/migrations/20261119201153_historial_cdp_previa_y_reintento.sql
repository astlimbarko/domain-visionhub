SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='30s';
DO $guard$ BEGIN
IF md5(pg_get_functiondef('public.fn_trasladar_cdp_red(uuid, uuid, uuid, date, text, text)'::regprocedure))<>'98d6f8d35cf950261982b52d6d751c8f' THEN RAISE EXCEPTION 'FUNCION_CAMBIO_REVISAR: public.fn_trasladar_cdp_red(uuid, uuid, uuid, date, text, text)'; END IF;
END $guard$;
-- Impedir que el primer traslado vuelva invisibles reportes sin período comprobable.
CREATE OR REPLACE FUNCTION private.fn_validar_historia_cdp_traslado(p_cdp uuid)
RETURNS void LANGUAGE plpgsql STABLE SET search_path='' AS $$
BEGIN
  IF EXISTS(SELECT 1 FROM public.casa_de_paz_reporte rp
    WHERE rp.casa_de_paz_id=p_cdp AND rp.fecha_eliminacion IS NULL
      AND (SELECT count(*) FROM public.casa_de_paz_red cr
        WHERE cr.casa_de_paz_id=p_cdp AND cr.fecha_eliminacion IS NULL
          AND cr.fecha_inicio<=rp.fecha_reunion
          AND (cr.fecha_fin IS NULL OR rp.fecha_reunion<cr.fecha_fin))<>1) THEN
    RAISE EXCEPTION 'TRASLADO_HISTORIA_REQUIERE_REVISION';
  END IF;
END $$;
REVOKE ALL ON FUNCTION private.fn_validar_historia_cdp_traslado(uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.fn_previsualizar_traslado_cdp(
  p_cdp_id uuid,p_red_destino_id uuid,p_fecha_efectiva date
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_casa public.casa_de_paz%ROWTYPE;v_actual public.casa_de_paz_red%ROWTYPE;
  v_destino public.red%ROWTYPE;v_resultado jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT * INTO v_casa FROM public.casa_de_paz WHERE id=p_cdp_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT(public.fn_es_super_admin() OR public.fn_es_pastor_en(v_casa.iglesia_id)
    OR public.fn_es_operativo_en(v_casa.iglesia_id)) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  IF p_fecha_efectiva IS NULL OR NOT isfinite(p_fecha_efectiva)
    OR p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
    OR extract(isodow FROM p_fecha_efectiva)<>1 THEN
    RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO';
  END IF;
  SELECT * INTO v_actual FROM public.casa_de_paz_red
    WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO'; END IF;
  IF v_actual.red_id=p_red_destino_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN
    RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS'; END IF;
  SELECT * INTO v_destino FROM public.red WHERE id=p_red_destino_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND OR v_destino.iglesia_id<>v_casa.iglesia_id OR NOT EXISTS(
    SELECT 1 FROM public.red WHERE id=v_actual.red_id AND activo AND fecha_eliminacion IS NULL
      AND iglesia_id=v_casa.iglesia_id) THEN
    RAISE EXCEPTION 'TRASLADO_REDES_DEBEN_SER_DE_LA_MISMA_IGLESIA'; END IF;
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  SELECT jsonb_build_object('casa_de_paz_id',p_cdp_id,'casa_nombre',public.fn_etiqueta_cdp(p_cdp_id),
    'red_origen_id',v_actual.red_id,'red_origen_nombre',(SELECT nombre FROM public.red WHERE id=v_actual.red_id),
    'red_destino_id',v_destino.id,'red_destino_nombre',v_destino.nombre,'fecha_efectiva',p_fecha_efectiva,
    'integrantes',(SELECT count(DISTINCT persona_id) FROM public.casa_de_paz_membresia
      WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL),
    'reportes_origen',(SELECT count(*) FROM public.casa_de_paz_reporte
      WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion<p_fecha_efectiva),
    'reportes_destino',(SELECT count(*) FROM public.casa_de_paz_reporte
      WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion>=p_fecha_efectiva),
    'otp_requerido',coalesce((SELECT otp_requerido FROM public.estructura_organigrama WHERE iglesia_id=v_casa.iglesia_id),false),
    'misma_iglesia',true
  ) INTO v_resultado;
  RETURN v_resultado;
END $$;
REVOKE ALL ON FUNCTION public.fn_previsualizar_traslado_cdp(uuid,uuid,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_previsualizar_traslado_cdp(uuid,uuid,date) TO authenticated;


CREATE OR REPLACE FUNCTION public.fn_trasladar_cdp_red(
  p_cdp_id uuid, p_red_origen_id uuid, p_red_destino_id uuid,
  p_fecha_efectiva date, p_motivo text, p_otp text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_iglesia uuid; v_actual public.casa_de_paz_red%ROWTYPE;
  v_nuevo_id uuid; v_auditoria public.casa_de_paz_traslado%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT iglesia_id INTO v_iglesia FROM public.casa_de_paz
    WHERE id=p_cdp_id AND fecha_eliminacion IS NULL AND activo;
  IF v_iglesia IS NULL THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT (public.fn_es_super_admin() OR public.fn_es_pastor_en(v_iglesia)
          OR public.fn_es_operativo_en(v_iglesia)) THEN
    RAISE EXCEPTION 'TRASLADO_SIN_PERMISO';
  END IF;
  IF p_fecha_efectiva IS NULL OR p_red_origen_id IS NULL OR p_red_destino_id IS NULL
     OR p_red_origen_id=p_red_destino_id OR nullif(btrim(p_motivo),'') IS NULL THEN
    RAISE EXCEPTION 'TRASLADO_DATOS_INVALIDOS';
  END IF;
  IF p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
     OR extract(isodow FROM p_fecha_efectiva)<>1 THEN
    RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO';
  END IF;
  -- Serializar también dos solicitudes simultáneas para esta misma casa.
  PERFORM 1 FROM public.casa_de_paz WHERE id=p_cdp_id FOR UPDATE;
  PERFORM 1 FROM public.red WHERE id IN (p_red_origen_id,p_red_destino_id)
    ORDER BY id FOR UPDATE;
  IF (SELECT count(*) FROM public.red WHERE id IN (p_red_origen_id,p_red_destino_id)
      AND iglesia_id=v_iglesia AND activo AND fecha_eliminacion IS NULL)<>2 THEN
    RAISE EXCEPTION 'TRASLADO_REDES_DEBEN_SER_DE_LA_MISMA_IGLESIA';
  END IF;
  SELECT * INTO STRICT v_actual FROM public.casa_de_paz_red
    WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL
    FOR UPDATE;
  IF v_actual.red_id=p_red_destino_id THEN
    SELECT t.* INTO v_auditoria FROM public.casa_de_paz_traslado t
      JOIN public.casa_de_paz_red o ON o.id=t.relacion_origen_id
      WHERE t.relacion_destino_id=v_actual.id AND o.red_id=p_red_origen_id
        AND t.fecha_efectiva=p_fecha_efectiva;
    IF FOUND THEN RETURN jsonb_build_object('traslado_id',v_auditoria.id,
      'relacion_destino_id',v_actual.id,'ya_aplicado',true); END IF;
    RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO';
  END IF;
  IF v_actual.red_id<>p_red_origen_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN
    RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS';
  END IF;
  -- Una repetición ya aplicada no consume otro OTP. Un movimiento nuevo sí lo exige.
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  PERFORM private.fn_estructura_exigir_otp(v_iglesia,p_otp);
  UPDATE public.casa_de_paz_red SET fecha_fin=p_fecha_efectiva WHERE id=v_actual.id;
  INSERT INTO public.casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio)
    VALUES(v_iglesia,p_cdp_id,p_red_destino_id,p_fecha_efectiva) RETURNING id INTO v_nuevo_id;
  INSERT INTO public.casa_de_paz_traslado(iglesia_id,casa_de_paz_id,relacion_origen_id,
    relacion_destino_id,fecha_efectiva,motivo,solicitado_por)
    VALUES(v_iglesia,p_cdp_id,v_actual.id,v_nuevo_id,p_fecha_efectiva,btrim(p_motivo),auth.uid())
    RETURNING * INTO v_auditoria;
  -- No hay escrituras a personas, membresías, cargos, reportes ni asistencias.
  RETURN jsonb_build_object('traslado_id',v_auditoria.id,
    'relacion_destino_id',v_nuevo_id,'ya_aplicado',false);
END $$;
REVOKE ALL ON FUNCTION public.fn_trasladar_cdp_red(uuid,uuid,uuid,date,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_trasladar_cdp_red(uuid,uuid,uuid,date,text,text) TO authenticated;
