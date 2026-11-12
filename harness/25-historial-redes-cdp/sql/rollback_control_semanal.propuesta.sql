-- Reversión de la protección, no de reportes. Ejecutar dentro de una transacción.
LOCK TABLE public.casa_de_paz_reporte IN SHARE ROW EXCLUSIVE MODE;
DROP TRIGGER trg_reporte_reservar_semana ON public.casa_de_paz_reporte;
DROP TRIGGER trg_reporte_liberar_semana ON public.casa_de_paz_reporte;
DROP FUNCTION private.fn_reporte_reservar_semana();
DROP FUNCTION private.fn_reporte_liberar_semana();
DROP TABLE private.reporte_cdp_semana_ocupada;
-- No se borran ni cambian reportes, asistencias, personas o relaciones de red.
