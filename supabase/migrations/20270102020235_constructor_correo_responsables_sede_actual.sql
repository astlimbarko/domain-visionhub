-- Solo lectura: conservar el respaldo existente y cubrir responsables actuales
-- de CdP de esta sede, aunque la ficha conserve otra sede del mismo grupo.
-- No copia correos a persona ni modifica cuentas, cargos o historia.
DO $patch$
DECLARE
  v_oid regprocedure := 'public.fn_estructura_correos_respaldo(uuid)'::regprocedure;
  v_def text := pg_get_functiondef(v_oid);
  v_old constant text := 'WHERE p.iglesia_id = p_iglesia_id';
  v_new constant text := $new$WHERE (
      p.iglesia_id = p_iglesia_id
      OR (
        private.fn_son_del_mismo_grupo(p.iglesia_id, p_iglesia_id)
        AND EXISTS (
          SELECT 1
          FROM public.casa_de_paz_cargo cc
          JOIN public.casa_de_paz cd ON cd.id = cc.casa_de_paz_id
          WHERE cc.persona_id = p.id
            AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
            AND cd.iglesia_id = p_iglesia_id
            AND cd.fecha_eliminacion IS NULL
            AND public.fn_puede_ver_cdp(cd.id)
        )
      )
    )$new$;
BEGIN
  IF strpos(v_def, v_new)>0 AND strpos(v_def, v_old)=0 THEN RETURN; END IF;
  IF (length(v_def)-length(replace(v_def,v_old,'')))/length(v_old)<>1 THEN
    RAISE EXCEPTION 'CORREOS_RESPALDO_DEFINICION_DIVERGENTE: revisar funcion vigente';
  END IF;
  EXECUTE replace(v_def,v_old,v_new);
END;
$patch$;
