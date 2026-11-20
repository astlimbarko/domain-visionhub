DO $$BEGIN IF md5(pg_get_functiondef('public.fn_cargos_cdp_sede_grupo(uuid)'::regprocedure))<>'823eb5719c37d587e2b0a3bf0a49d9ac' THEN RAISE EXCEPTION 'CONSTRUCTOR_FUNCION_CAMBIO';END IF;END$$;
-- Conserva el criterio de visibilidad de casas archivadas del constructor V1.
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
  WHERE c.iglesia_id=p_iglesia_id AND (c.fecha_eliminacion IS NULL OR c.fecha_eliminacion >= now() -
      ((public.fn_criterio(c.iglesia_id,'DIAS_RETENCION_CDP')::text || ' days')::interval))
    AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL AND p.fecha_eliminacion IS NULL
    AND (private.fn_puede_administrar_sede_grupo(c.iglesia_id) OR public.fn_puede_ver_cdp(c.id));
END $$;
REVOKE ALL ON FUNCTION public.fn_cargos_cdp_sede_grupo(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_cargos_cdp_sede_grupo(uuid) TO authenticated;




NOTIFY pgrst,'reload schema';

