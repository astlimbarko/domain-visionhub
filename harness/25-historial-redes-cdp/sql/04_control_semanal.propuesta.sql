-- PROPUESTA LOCAL, no aplicada. Ejecutar todo dentro de UNA transacción.
-- Megafiesta, ordinaria y no realizada ocupan la misma semana de celebración.
-- No crear un índice único sobre reportes mientras existan colisiones históricas.
LOCK TABLE public.casa_de_paz_reporte IN SHARE ROW EXCLUSIVE MODE;

CREATE TABLE private.reporte_cdp_semana_ocupada (
  casa_de_paz_id uuid NOT NULL REFERENCES public.casa_de_paz(id),
  lunes date NOT NULL CHECK(extract(isodow FROM lunes)=1),
  PRIMARY KEY(casa_de_paz_id,lunes)
);
ALTER TABLE private.reporte_cdp_semana_ocupada ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.reporte_cdp_semana_ocupada FROM PUBLIC, anon, authenticated;

-- Inicializar una ocupación por semana, aunque existan varios reportes históricos.
-- No se elige un reporte ganador ni se modifica ninguno de ellos.
INSERT INTO private.reporte_cdp_semana_ocupada(casa_de_paz_id,lunes)
SELECT DISTINCT casa_de_paz_id,fecha_reunion-(extract(isodow FROM fecha_reunion)::integer-1)
FROM public.casa_de_paz_reporte WHERE fecha_eliminacion IS NULL;

CREATE OR REPLACE FUNCTION private.fn_reporte_reservar_semana()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_lunes date; v_filas integer;
BEGIN
  IF NEW.fecha_eliminacion IS NOT NULL THEN RETURN NEW; END IF;
  v_lunes:=NEW.fecha_reunion-(extract(isodow FROM NEW.fecha_reunion)::integer-1);
  -- Corregir contenido o día dentro de una semana histórica no añade otra fila.
  -- El índice diario original sigue evitando chocar con otra fecha exacta.
  IF TG_OP='UPDATE' THEN
    IF OLD.fecha_eliminacion IS NULL AND OLD.casa_de_paz_id=NEW.casa_de_paz_id
       AND OLD.fecha_reunion-(extract(isodow FROM OLD.fecha_reunion)::integer-1)=v_lunes THEN
      RETURN NEW;
    END IF;
  END IF;
  -- La PK serializa escritores concurrentes, incluidos clientes con snapshot anterior.
  INSERT INTO private.reporte_cdp_semana_ocupada(casa_de_paz_id,lunes)
    VALUES(NEW.casa_de_paz_id,v_lunes) ON CONFLICT DO NOTHING;
  GET DIAGNOSTICS v_filas=ROW_COUNT;
  IF v_filas=0 THEN
    RAISE EXCEPTION 'REPORTE_SEMANA_OCUPADA: ya existe un reporte de esta Casa de Paz para la semana del % al %. Revisá el reporte existente o corregí la fecha real de celebración.',v_lunes,v_lunes+6
      USING ERRCODE='P0001',DETAIL=jsonb_build_object('lunes',v_lunes,'domingo',v_lunes+6)::text;
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.fn_reporte_reservar_semana() FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_reporte_liberar_semana()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_lunes date;
BEGIN
  IF OLD.fecha_eliminacion IS NOT NULL THEN RETURN NEW; END IF;
  v_lunes:=OLD.fecha_reunion-(extract(isodow FROM OLD.fecha_reunion)::integer-1);
  IF NEW.fecha_eliminacion IS NULL AND NEW.casa_de_paz_id=OLD.casa_de_paz_id
    AND NEW.fecha_reunion-(extract(isodow FROM NEW.fecha_reunion)::integer-1)=v_lunes THEN
    RETURN NEW;
  END IF;
  DELETE FROM private.reporte_cdp_semana_ocupada o
  WHERE o.casa_de_paz_id=OLD.casa_de_paz_id AND o.lunes=v_lunes
    AND NOT EXISTS(SELECT 1 FROM public.casa_de_paz_reporte rp
      WHERE rp.casa_de_paz_id=o.casa_de_paz_id AND rp.fecha_eliminacion IS NULL
        AND rp.fecha_reunion>=v_lunes AND rp.fecha_reunion<v_lunes+7);
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.fn_reporte_liberar_semana() FROM PUBLIC,anon,authenticated;

CREATE TRIGGER trg_reporte_reservar_semana
BEFORE INSERT OR UPDATE OF casa_de_paz_id,fecha_reunion,fecha_eliminacion ON public.casa_de_paz_reporte
FOR EACH ROW EXECUTE FUNCTION private.fn_reporte_reservar_semana();
CREATE TRIGGER trg_reporte_liberar_semana
AFTER UPDATE OF casa_de_paz_id,fecha_reunion,fecha_eliminacion ON public.casa_de_paz_reporte
FOR EACH ROW EXECUTE FUNCTION private.fn_reporte_liberar_semana();
