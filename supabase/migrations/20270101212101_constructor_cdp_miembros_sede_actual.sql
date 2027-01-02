-- Personas con origen en otra sede, pero miembros principales vigentes de esta sede.
-- No cambia iglesia de origen, personas, correos, membresias ni permisos.
DO $patch0$
DECLARE
 v_oid regprocedure := 'public.fn_buscar_personas(uuid,text,boolean,integer,boolean,integer,integer,boolean)'::regprocedure;
 v_def text := pg_get_functiondef(v_oid);
 v_old constant text := $old$WHERE (v_global OR p.iglesia_id = p_iglesia_id)$old$;
 v_new constant text := $new$WHERE (v_global OR (p.iglesia_id = p_iglesia_id OR (
        private.fn_son_del_mismo_grupo(p.iglesia_id, p_iglesia_id)
        AND EXISTS (
          SELECT 1 FROM public.casa_de_paz_membresia sede_m
          JOIN public.casa_de_paz sede_c ON sede_c.id = sede_m.casa_de_paz_id
          WHERE sede_m.persona_id = p.id AND sede_m.es_principal
            AND sede_m.fecha_fin IS NULL AND sede_m.fecha_eliminacion IS NULL
            AND sede_c.iglesia_id = p_iglesia_id AND sede_c.activo
            AND sede_c.fecha_eliminacion IS NULL
        )
      )))$new$;
BEGIN
 IF strpos(v_def,v_new)>0 AND strpos(v_def,v_old)=0 THEN RETURN; END IF;
 IF (length(v_def)-length(replace(v_def,v_old,'')))/length(v_old)<>1 THEN
  RAISE EXCEPTION 'CDP_SEDE_DEFINICION_DIVERGENTE: revisar fn_buscar_personas';
 END IF;
 EXECUTE replace(v_def,v_old,v_new);
END;
$patch0$;
DO $patch1$
DECLARE
 v_oid regprocedure := 'public.fn_estructura_crear_cdp(uuid,uuid,text)'::regprocedure;
 v_def text := pg_get_functiondef(v_oid);
 v_old constant text := $old$and p.iglesia_id = v_iglesia_id$old$;
 v_new constant text := $new$and (p.iglesia_id = v_iglesia_id OR (
        private.fn_son_del_mismo_grupo(p.iglesia_id, v_iglesia_id)
        AND EXISTS (
          SELECT 1 FROM public.casa_de_paz_membresia sede_m
          JOIN public.casa_de_paz sede_c ON sede_c.id = sede_m.casa_de_paz_id
          WHERE sede_m.persona_id = p.id AND sede_m.es_principal
            AND sede_m.fecha_fin IS NULL AND sede_m.fecha_eliminacion IS NULL
            AND sede_c.iglesia_id = v_iglesia_id AND sede_c.activo
            AND sede_c.fecha_eliminacion IS NULL
        )
      ))$new$;
BEGIN
 IF strpos(v_def,v_new)>0 AND strpos(v_def,v_old)=0 THEN RETURN; END IF;
 IF (length(v_def)-length(replace(v_def,v_old,'')))/length(v_old)<>1 THEN
  RAISE EXCEPTION 'CDP_SEDE_DEFINICION_DIVERGENTE: revisar fn_estructura_crear_cdp';
 END IF;
 EXECUTE replace(v_def,v_old,v_new);
END;
$patch1$;
