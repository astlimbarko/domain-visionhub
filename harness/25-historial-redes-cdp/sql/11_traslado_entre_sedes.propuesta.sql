-- PROPUESTA LOCAL: depende de 01/09/10. No ejecutar sin ensayo integral.
ALTER TABLE public.casa_de_paz_traslado
  ADD COLUMN iglesia_origen_id uuid REFERENCES public.iglesia(id),
  ADD COLUMN iglesia_destino_id uuid REFERENCES public.iglesia(id),
  ADD COLUMN grupo_administrativo_id uuid REFERENCES public.iglesia(id);
UPDATE public.casa_de_paz_traslado t SET iglesia_origen_id=o.iglesia_id,
  iglesia_destino_id=d.iglesia_id,
  grupo_administrativo_id=private.fn_grupo_administrativo_vigente(o.iglesia_id)
FROM public.casa_de_paz_red o,public.casa_de_paz_red d
WHERE o.id=t.relacion_origen_id AND d.id=t.relacion_destino_id;
ALTER TABLE public.casa_de_paz_traslado ALTER iglesia_origen_id SET NOT NULL,
  ALTER iglesia_destino_id SET NOT NULL,ALTER grupo_administrativo_id SET NOT NULL;

CREATE OR REPLACE FUNCTION public.fn_puede_administrar_sede_grupo(p_sede uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT private.fn_puede_administrar_sede_grupo(p_sede);
$$;
REVOKE ALL ON FUNCTION public.fn_puede_administrar_sede_grupo(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_puede_administrar_sede_grupo(uuid) TO authenticated;
DROP POLICY pol_traslado_lectura_administrativa ON public.casa_de_paz_traslado;
CREATE POLICY pol_traslado_lectura_administrativa ON public.casa_de_paz_traslado
FOR SELECT TO authenticated USING (
  public.fn_puede_administrar_sede_grupo(iglesia_origen_id)
  OR public.fn_puede_administrar_sede_grupo(iglesia_destino_id));

CREATE OR REPLACE FUNCTION private.fn_contexto_otp_traslado(p_origen uuid,p_destino uuid)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT coalesce((SELECT eo.iglesia_id FROM public.estructura_organigrama eo
    WHERE eo.otp_requerido AND eo.iglesia_id IN(p_origen,p_destino,
      CASE WHEN p_origen<>p_destino THEN private.fn_grupo_administrativo_vigente(p_origen) END)
    ORDER BY eo.iglesia_id LIMIT 1),
    CASE WHEN private.fn_puede_administrar_sede_grupo(private.fn_grupo_administrativo_vigente(p_origen))
      THEN private.fn_grupo_administrativo_vigente(p_origen) ELSE p_origen END);
$$;
REVOKE ALL ON FUNCTION private.fn_contexto_otp_traslado(uuid,uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.fn_destinos_traslado_cdp(p_cdp_id uuid)
RETURNS TABLE(id uuid,nombre character varying,iglesia_id uuid,iglesia_nombre character varying)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_sede uuid;v_red uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT c.iglesia_id,cr.red_id INTO v_sede,v_red FROM public.casa_de_paz c
    JOIN public.casa_de_paz_red cr ON cr.casa_de_paz_id=c.id AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
    WHERE c.id=p_cdp_id AND c.activo AND c.fecha_eliminacion IS NULL;
  IF v_sede IS NULL THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_sede) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  RETURN QUERY SELECT r.id,r.nombre,r.iglesia_id,i.nombre
    FROM public.red r JOIN public.iglesia i ON i.id=r.iglesia_id
    WHERE r.activo AND r.fecha_eliminacion IS NULL AND r.id<>v_red
      AND private.fn_son_del_mismo_grupo(v_sede,i.id)
      AND private.fn_puede_administrar_sede_grupo(i.id)
    ORDER BY i.nombre,r.nombre,r.id;
END $$;
REVOKE ALL ON FUNCTION public.fn_destinos_traslado_cdp(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_destinos_traslado_cdp(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.fn_previsualizar_traslado_cdp(
  p_cdp_id uuid,p_red_destino_id uuid,p_fecha_efectiva date
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_casa public.casa_de_paz%ROWTYPE;v_actual public.casa_de_paz_red%ROWTYPE;
  v_destino public.red%ROWTYPE;v_grupo uuid;v_contexto uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT * INTO v_casa FROM public.casa_de_paz WHERE id=p_cdp_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_casa.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  IF p_fecha_efectiva IS NULL OR NOT isfinite(p_fecha_efectiva)
    OR p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
    OR extract(isodow FROM p_fecha_efectiva)<>1 THEN RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO'; END IF;
  SELECT * INTO v_actual FROM public.casa_de_paz_red WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
  IF NOT FOUND OR v_actual.iglesia_id<>v_casa.iglesia_id THEN RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO'; END IF;
  IF v_actual.red_id=p_red_destino_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS'; END IF;
  SELECT * INTO v_destino FROM public.red WHERE id=p_red_destino_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_DESTINO_INVALIDO'; END IF;
  IF NOT private.fn_son_del_mismo_grupo(v_casa.iglesia_id,v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_GRUPO_DISTINTO'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO_DESTINO'; END IF;
  IF v_casa.iglesia_membresia_id=v_destino.iglesia_id THEN RAISE EXCEPTION 'TRASLADO_MEMBRESIA_ESPECIAL_REQUIERE_REVISION'; END IF;
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  v_grupo:=private.fn_grupo_administrativo_vigente(v_casa.iglesia_id);
  v_contexto:=private.fn_contexto_otp_traslado(v_casa.iglesia_id,v_destino.iglesia_id);
  RETURN jsonb_build_object('casa_de_paz_id',p_cdp_id,'casa_nombre',public.fn_etiqueta_cdp(p_cdp_id),
    'red_origen_id',v_actual.red_id,'red_origen_nombre',(SELECT nombre FROM public.red WHERE id=v_actual.red_id),
    'red_destino_id',v_destino.id,'red_destino_nombre',v_destino.nombre,'fecha_efectiva',p_fecha_efectiva,
    'iglesia_origen_id',v_casa.iglesia_id,'iglesia_origen_nombre',(SELECT nombre FROM public.iglesia WHERE id=v_casa.iglesia_id),
    'iglesia_destino_id',v_destino.iglesia_id,'iglesia_destino_nombre',(SELECT nombre FROM public.iglesia WHERE id=v_destino.iglesia_id),
    'grupo_administrativo_id',v_grupo,'misma_iglesia',v_casa.iglesia_id=v_destino.iglesia_id,
    'integrantes',(SELECT count(DISTINCT persona_id) FROM public.casa_de_paz_membresia WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL),
    'reportes_origen',(SELECT count(*) FROM public.casa_de_paz_reporte WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion<p_fecha_efectiva),
    'reportes_destino',(SELECT count(*) FROM public.casa_de_paz_reporte WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion>=p_fecha_efectiva),
    'otp_requerido',coalesce((SELECT otp_requerido FROM public.estructura_organigrama WHERE iglesia_id=v_contexto),false));
END $$;
REVOKE ALL ON FUNCTION public.fn_previsualizar_traslado_cdp(uuid,uuid,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_previsualizar_traslado_cdp(uuid,uuid,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.fn_trasladar_cdp_red(
  p_cdp_id uuid,p_red_origen_id uuid,p_red_destino_id uuid,p_fecha_efectiva date,p_motivo text,p_otp text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_casa public.casa_de_paz%ROWTYPE;v_actual public.casa_de_paz_red%ROWTYPE;
  v_origen public.red%ROWTYPE;v_destino public.red%ROWTYPE;v_auditoria public.casa_de_paz_traslado%ROWTYPE;
  v_nuevo uuid;v_grupo uuid;v_cargo record;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  IF p_red_origen_id IS NULL OR p_red_destino_id IS NULL OR p_red_origen_id=p_red_destino_id
    OR nullif(btrim(p_motivo),'') IS NULL THEN RAISE EXCEPTION 'TRASLADO_DATOS_INVALIDOS'; END IF;
  IF p_fecha_efectiva IS NULL OR NOT isfinite(p_fecha_efectiva)
    OR p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
    OR extract(isodow FROM p_fecha_efectiva)<>1 THEN RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO'; END IF;
  SELECT * INTO v_casa FROM public.casa_de_paz WHERE id=p_cdp_id AND activo AND fecha_eliminacion IS NULL FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_casa.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  PERFORM 1 FROM public.red WHERE id IN(p_red_origen_id,p_red_destino_id) ORDER BY id FOR UPDATE;
  SELECT * INTO v_origen FROM public.red WHERE id=p_red_origen_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_ORIGEN_INVALIDO'; END IF;
  SELECT * INTO v_destino FROM public.red WHERE id=p_red_destino_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_DESTINO_INVALIDO'; END IF;
  IF NOT private.fn_son_del_mismo_grupo(v_origen.iglesia_id,v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_GRUPO_DISTINTO'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_origen.iglesia_id)
    OR NOT private.fn_puede_administrar_sede_grupo(v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO_DESTINO'; END IF;
  SELECT * INTO STRICT v_actual FROM public.casa_de_paz_red WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL FOR UPDATE;
  IF v_actual.red_id=p_red_destino_id THEN
    SELECT t.* INTO v_auditoria FROM public.casa_de_paz_traslado t
    JOIN public.casa_de_paz_red o ON o.id=t.relacion_origen_id
    WHERE t.relacion_destino_id=v_actual.id AND o.red_id=p_red_origen_id AND t.fecha_efectiva=p_fecha_efectiva;
    IF FOUND THEN RETURN jsonb_build_object('traslado_id',v_auditoria.id,'relacion_destino_id',v_actual.id,'ya_aplicado',true); END IF;
    RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO';
  END IF;
  IF v_actual.red_id<>p_red_origen_id OR v_actual.iglesia_id<>v_casa.iglesia_id
    OR v_origen.iglesia_id<>v_casa.iglesia_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS'; END IF;
  PERFORM public.fn_previsualizar_traslado_cdp(p_cdp_id,p_red_destino_id,p_fecha_efectiva);
  PERFORM private.fn_estructura_exigir_otp(private.fn_contexto_otp_traslado(v_origen.iglesia_id,v_destino.iglesia_id),p_otp);
  v_grupo:=private.fn_grupo_administrativo_vigente(v_origen.iglesia_id);
  UPDATE public.casa_de_paz_red SET fecha_fin=p_fecha_efectiva WHERE id=v_actual.id;
  INSERT INTO public.casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio)
    VALUES(v_destino.iglesia_id,p_cdp_id,p_red_destino_id,p_fecha_efectiva) RETURNING id INTO v_nuevo;
  IF v_origen.iglesia_id<>v_destino.iglesia_id THEN
    UPDATE public.casa_de_paz SET iglesia_id=v_destino.iglesia_id WHERE id=p_cdp_id;
    FOR v_cargo IN SELECT cc.persona_id,ca.codigo FROM public.casa_de_paz_cargo cc
      JOIN public.cargo ca ON ca.id=cc.cargo_id WHERE cc.casa_de_paz_id=p_cdp_id
      AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL AND ca.codigo IN('LIDER_CDP','SUBLIDER_CDP') LOOP
      PERFORM private.fn_asegurar_usuario_rol_por_cargo(v_cargo.persona_id,v_destino.iglesia_id,v_cargo.codigo::public.rol_sistema_enum);
    END LOOP;
  END IF;
  INSERT INTO public.casa_de_paz_traslado(iglesia_id,casa_de_paz_id,relacion_origen_id,relacion_destino_id,
    fecha_efectiva,motivo,solicitado_por,iglesia_origen_id,iglesia_destino_id,grupo_administrativo_id)
    VALUES(v_origen.iglesia_id,p_cdp_id,v_actual.id,v_nuevo,p_fecha_efectiva,btrim(p_motivo),auth.uid(),
      v_origen.iglesia_id,v_destino.iglesia_id,v_grupo) RETURNING * INTO v_auditoria;
  RETURN jsonb_build_object('traslado_id',v_auditoria.id,'relacion_destino_id',v_nuevo,'ya_aplicado',false);
END $$;
REVOKE ALL ON FUNCTION public.fn_trasladar_cdp_red(uuid,uuid,uuid,date,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_trasladar_cdp_red(uuid,uuid,uuid,date,text,text) TO authenticated;
