-- Cargos conservados se resuelven por la casa actual, no por el sello de sede original.
CREATE OR REPLACE FUNCTION public.fn_cargos_cdp_sede_grupo(p_iglesia_id uuid)
RETURNS TABLE(casa_de_paz_id uuid,persona_id uuid,cargo_id uuid,persona jsonb)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  RETURN QUERY SELECT cc.casa_de_paz_id,cc.persona_id,cc.cargo_id,
    jsonb_build_object('id',p.id,'primer_nombre',p.primer_nombre,'segundo_nombre',p.segundo_nombre,
      'primer_apellido',p.primer_apellido,'segundo_apellido',p.segundo_apellido,
      'correo',p.correo,'usuario_id',p.usuario_id,'membresia_completada',p.membresia_completada)
  FROM public.casa_de_paz c JOIN public.casa_de_paz_cargo cc ON cc.casa_de_paz_id=c.id
    JOIN public.persona p ON p.id=cc.persona_id
  WHERE c.iglesia_id=p_iglesia_id AND c.fecha_eliminacion IS NULL
    AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL AND p.fecha_eliminacion IS NULL
    AND (private.fn_puede_administrar_sede_grupo(c.iglesia_id) OR public.fn_puede_ver_cdp(c.id));
END $$;
REVOKE ALL ON FUNCTION public.fn_cargos_cdp_sede_grupo(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_cargos_cdp_sede_grupo(uuid) TO authenticated;

-- p_sede_registro conserva el comportamiento anterior en casas no trasladadas.
CREATE OR REPLACE FUNCTION private.fn_iglesia_cdp_para_lectura(p_cdp uuid,p_fecha date,p_sede_registro uuid)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT CASE WHEN EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=p_cdp)
    THEN (SELECT r.iglesia_id FROM public.casa_de_paz_red cr JOIN public.red r ON r.id=cr.red_id
      WHERE cr.id=private.fn_relacion_cdp_para_lectura(p_cdp,p_fecha))
    ELSE p_sede_registro END;
$$;
REVOKE ALL ON FUNCTION private.fn_iglesia_cdp_para_lectura(uuid,date,uuid) FROM PUBLIC,anon,authenticated;
