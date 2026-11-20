-- PROPUESTA LOCAL: contexto de nuevas cargas; nunca reescribe reportes existentes.
CREATE OR REPLACE FUNCTION public.fn_sede_reporte_cdp(p_cdp_id uuid,p_fecha date)
RETURNS uuid LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_sede uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT public.fn_puede_reportar_cdp(p_cdp_id) THEN RAISE EXCEPTION 'REPORTE_SIN_PERMISO';END IF;
  IF p_fecha IS NULL OR NOT isfinite(p_fecha) THEN RAISE EXCEPTION 'REPORTE_FECHA_INVALIDA';END IF;
  SELECT private.fn_iglesia_cdp_para_lectura(c.id,p_fecha,c.iglesia_id) INTO v_sede
  FROM public.casa_de_paz c WHERE c.id=p_cdp_id AND c.activo AND c.fecha_eliminacion IS NULL;
  IF v_sede IS NULL THEN RAISE EXCEPTION 'REPORTE_SIN_PERIODO_HISTORICO';END IF;
  IF v_sede NOT IN(SELECT public.fn_mis_iglesias()) THEN RAISE EXCEPTION 'REPORTE_SEDE_FUERA_DE_ALCANCE';END IF;
  RETURN v_sede;
END $$;
REVOKE ALL ON FUNCTION public.fn_sede_reporte_cdp(uuid,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_sede_reporte_cdp(uuid,date) TO authenticated;

CREATE OR REPLACE FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=NEW.casa_de_paz_id)
    AND NEW.iglesia_id IS DISTINCT FROM private.fn_iglesia_cdp_para_lectura(NEW.casa_de_paz_id,NEW.fecha_reunion,NEW.iglesia_id)
  THEN RAISE EXCEPTION 'REPORTE_SEDE_NO_CORRESPONDE_A_FECHA';END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER trg_sede_nuevo_reporte_trasladado BEFORE INSERT ON public.casa_de_paz_reporte
FOR EACH ROW EXECUTE FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado();
