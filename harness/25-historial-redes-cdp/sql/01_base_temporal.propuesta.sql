-- PROPUESTA LOCAL. No es una migración desplegada. Revisar antes de aplicar.
-- Los períodos son [fecha_inicio, fecha_fin): el día del corte pertenece al destino.
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA extensions;

-- Fallar ante datos incompatibles; no reparar ni inferir fechas automáticamente.
DO $$
DECLARE v_esquema text;
BEGIN
  -- Producción ya tiene btree_gist en public; no mover ni reinstalar la extensión.
  SELECT n.nspname INTO STRICT v_esquema FROM pg_catalog.pg_extension e
    JOIN pg_catalog.pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='btree_gist';
  EXECUTE format('ALTER TABLE public.casa_de_paz_red
    ADD CONSTRAINT ex_cdp_red_periodos_no_superpuestos EXCLUDE USING gist (
      casa_de_paz_id %I.gist_uuid_ops WITH =,
      daterange(fecha_inicio,fecha_fin,''[)'') WITH &&
    ) WHERE (fecha_eliminacion IS NULL)',v_esquema);
END $$;

CREATE OR REPLACE FUNCTION private.fn_red_cdp_en_fecha(p_cdp_id uuid, p_fecha date)
RETURNS uuid LANGUAGE plpgsql STABLE SET search_path = '' AS $$
DECLARE v_ids uuid[];
BEGIN
  IF p_cdp_id IS NULL OR p_fecha IS NULL THEN
    RAISE EXCEPTION 'HISTORIAL_FECHA_REQUERIDA';
  END IF;
  SELECT array_agg(cr.red_id) INTO v_ids FROM public.casa_de_paz_red cr
  WHERE cr.casa_de_paz_id = p_cdp_id AND cr.fecha_eliminacion IS NULL
    AND cr.fecha_inicio <= p_fecha AND (cr.fecha_fin IS NULL OR p_fecha < cr.fecha_fin);
  IF cardinality(v_ids) > 1 THEN RAISE EXCEPTION 'HISTORIAL_RED_AMBIGUA'; END IF;
  -- NULL es un antecedente faltante: debe salir en la auditoría, nunca inferir red actual.
  RETURN v_ids[1];
END $$;
REVOKE ALL ON FUNCTION private.fn_red_cdp_en_fecha(uuid,date) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.fn_poblacion_red_en_fecha(p_red_id uuid, p_fecha date)
RETURNS bigint LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT count(DISTINCT m.persona_id)
  FROM public.casa_de_paz_membresia m
  JOIN public.casa_de_paz_red cr ON cr.casa_de_paz_id=m.casa_de_paz_id
  WHERE cr.red_id=p_red_id AND cr.fecha_eliminacion IS NULL
    AND cr.fecha_inicio<=p_fecha AND (cr.fecha_fin IS NULL OR p_fecha<cr.fecha_fin)
    AND m.es_principal AND m.fecha_eliminacion IS NULL
    AND m.fecha_inicio<=p_fecha AND (m.fecha_fin IS NULL OR p_fecha<m.fecha_fin);
$$;
REVOKE ALL ON FUNCTION private.fn_poblacion_red_en_fecha(uuid,date) FROM PUBLIC, anon, authenticated;

CREATE TABLE public.casa_de_paz_traslado (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  iglesia_id uuid NOT NULL REFERENCES public.iglesia(id),
  casa_de_paz_id uuid NOT NULL REFERENCES public.casa_de_paz(id),
  relacion_origen_id uuid NOT NULL REFERENCES public.casa_de_paz_red(id),
  relacion_destino_id uuid NOT NULL UNIQUE REFERENCES public.casa_de_paz_red(id),
  fecha_efectiva date NOT NULL,
  motivo text NOT NULL CHECK(length(btrim(motivo))>0),
  solicitado_por uuid NOT NULL REFERENCES auth.users(id),
  registrado_en timestamptz NOT NULL DEFAULT now(),
  CHECK(relacion_origen_id<>relacion_destino_id)
);
ALTER TABLE public.casa_de_paz_traslado ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.casa_de_paz_traslado FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.casa_de_paz_traslado TO authenticated;
CREATE POLICY pol_traslado_lectura_administrativa ON public.casa_de_paz_traslado
FOR SELECT TO authenticated USING (
  public.fn_es_super_admin() OR public.fn_es_pastor_en(iglesia_id)
  OR public.fn_es_operativo_en(iglesia_id)
);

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
