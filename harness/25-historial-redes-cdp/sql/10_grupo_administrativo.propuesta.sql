-- Preparación local. No fusiona iglesias ni amplía fn_mis_iglesias.
-- La identidad de cada sede se conserva; una HIJA corta la cadena administrativa.
CREATE OR REPLACE FUNCTION private.fn_grupo_administrativo_vigente(p_iglesia uuid)
RETURNS uuid LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_actual uuid:=p_iglesia;v_visitadas uuid[]:='{}';v_fila public.iglesia%ROWTYPE;
BEGIN
  LOOP
    IF v_actual IS NULL OR v_actual=ANY(v_visitadas) OR cardinality(v_visitadas)>=64 THEN RETURN NULL; END IF;
    v_visitadas:=array_append(v_visitadas,v_actual);
    SELECT * INTO v_fila FROM public.iglesia WHERE id=v_actual AND activo AND fecha_eliminacion IS NULL;
    IF NOT FOUND THEN RETURN NULL; END IF;
    IF v_fila.tipo::text<>'SATELITE' THEN RETURN v_fila.id; END IF;
    v_actual:=v_fila.iglesia_padre_id;
  END LOOP;
END $$;
REVOKE ALL ON FUNCTION private.fn_grupo_administrativo_vigente(uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_son_del_mismo_grupo(p_a uuid,p_b uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT coalesce(a IS NOT NULL AND a=b,false)
  FROM (SELECT private.fn_grupo_administrativo_vigente(p_a) a,
    private.fn_grupo_administrativo_vigente(p_b) b) g;
$$;
REVOKE ALL ON FUNCTION private.fn_son_del_mismo_grupo(uuid,uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_puede_administrar_sede_grupo(p_sede uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT coalesce(auth.uid() IS NOT NULL AND raiz IS NOT NULL AND (
    public.fn_es_super_admin() OR public.fn_es_pastor_en(p_sede) OR public.fn_es_operativo_en(p_sede)
    OR public.fn_es_pastor_en(raiz) OR public.fn_es_operativo_en(raiz)),false)
  FROM (SELECT private.fn_grupo_administrativo_vigente(p_sede) raiz) g;
$$;
REVOKE ALL ON FUNCTION private.fn_puede_administrar_sede_grupo(uuid) FROM PUBLIC,anon,authenticated;


