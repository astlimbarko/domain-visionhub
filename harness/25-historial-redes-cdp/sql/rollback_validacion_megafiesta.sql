-- Copia leída de producción: solo usar para reversión del cambio correspondiente.
CREATE OR REPLACE FUNCTION public.fn_validar_reporte_megafiesta()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_evento    evento;
  v_tipo_cod  VARCHAR;
  v_red_cdp   UUID;
BEGIN
  IF NEW.evento_megafiesta_id IS NULL THEN RETURN NEW; END IF;

  SELECT * INTO v_evento FROM evento WHERE id = NEW.evento_megafiesta_id;
  SELECT codigo INTO v_tipo_cod FROM tipo_evento WHERE id = v_evento.tipo_evento_id;

  IF v_tipo_cod IS DISTINCT FROM 'MEGA_FIESTA' THEN
    RAISE EXCEPTION 'REPORTE_EVENTO_NO_ES_MEGAFIESTA: el evento % no es una Mega Fiesta', NEW.evento_megafiesta_id
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.fecha_reunion IS DISTINCT FROM v_evento.fecha_inicio THEN
    RAISE EXCEPTION 'REPORTE_MEGAFIESTA_FECHA_DISTINTA: el reporte es del % y la Mega Fiesta es del %',
      NEW.fecha_reunion, v_evento.fecha_inicio USING ERRCODE = 'P0001';
  END IF;

  SELECT cdr.red_id INTO v_red_cdp FROM casa_de_paz_red cdr
  WHERE cdr.casa_de_paz_id = NEW.casa_de_paz_id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL;

  IF v_red_cdp IS DISTINCT FROM v_evento.red_id THEN
    RAISE EXCEPTION 'REPORTE_MEGAFIESTA_RED_DISTINTA: la Mega Fiesta % no es de la red de esta casa de paz', NEW.evento_megafiesta_id
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$;
