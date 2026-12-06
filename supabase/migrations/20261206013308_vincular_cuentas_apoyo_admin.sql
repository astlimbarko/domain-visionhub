-- Only the administrative service can provision a registered support identity.
-- No passwords are accepted or stored by this RPC.
CREATE FUNCTION public.fn_vincular_cuenta_apoyo(p_persona_id uuid,p_usuario_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
DECLARE v_persona public.persona; v_auth_id uuid; v_email text;
BEGIN
 SELECT p.* INTO v_persona FROM public.persona p
 JOIN private.cuenta_apoyo a ON a.persona_id=p.id
 WHERE p.id=p_persona_id AND p.fecha_eliminacion IS NULL FOR UPDATE OF p;
 IF NOT FOUND OR v_persona.correo IS NULL THEN RAISE EXCEPTION 'ALTA_APOYO_NO_PREPARADA'; END IF;
 IF p_usuario_id IS NULL THEN
   SELECT id INTO v_auth_id FROM auth.users WHERE lower(email)=lower(v_persona.correo);
   IF v_persona.usuario_id IS NOT NULL AND v_persona.usuario_id IS DISTINCT FROM v_auth_id THEN
     RAISE EXCEPTION 'ALTA_APOYO_VINCULO_DISTINTO';
   END IF;
   IF v_auth_id IS NOT NULL AND v_persona.usuario_id IS NULL THEN
     RAISE EXCEPTION 'ALTA_APOYO_CUENTA_EXISTENTE_SIN_VINCULO';
   END IF;
   RETURN jsonb_build_object('persona_id',v_persona.id,'correo',v_persona.correo,'usuario_id',v_persona.usuario_id,
     'estado',CASE WHEN v_persona.usuario_id IS NULL THEN 'ready' ELSE 'already_linked' END);
 END IF;
 SELECT email INTO v_email FROM auth.users WHERE id=p_usuario_id;
 IF v_email IS NULL OR lower(v_email)<>lower(v_persona.correo) THEN
   RAISE EXCEPTION 'ALTA_APOYO_CORREO_NO_COINCIDE';
 END IF;
 IF v_persona.usuario_id IS NOT NULL AND v_persona.usuario_id<>p_usuario_id THEN
   RAISE EXCEPTION 'ALTA_APOYO_YA_VINCULADA';
 END IF;
 IF EXISTS(SELECT 1 FROM public.persona WHERE usuario_id=p_usuario_id AND id<>p_persona_id AND fecha_eliminacion IS NULL) THEN
   RAISE EXCEPTION 'ALTA_APOYO_IDENTIDAD_DUPLICADA';
 END IF;
 UPDATE public.persona SET usuario_id=p_usuario_id WHERE id=p_persona_id;
 RETURN jsonb_build_object('persona_id',p_persona_id,'usuario_id',p_usuario_id,'estado','linked');
END;
$$;
REVOKE ALL ON FUNCTION public.fn_vincular_cuenta_apoyo(uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.fn_vincular_cuenta_apoyo(uuid,uuid) TO service_role;

