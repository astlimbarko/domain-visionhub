-- Precondiciones de funciones leídas el 19/11/2026. No sobrescribir trabajo concurrente.
DO $guard$
DECLARE v record;v_count integer;v_hash text;
BEGIN
 FOR v IN SELECT * FROM (VALUES ('fn_buscar_personas_reporte','9bf538ddc6191068c49d92d19c9a9a76'),
('fn_dashboard_supervisor','d6b6a28a9df0056ee90ba580d7e9450a'),
('fn_megafiesta_obtener_o_crear','c7de0607d13adc29ba23a726868b8dc0'),
('fn_previsualizar_traslado_cdp','4b31cf2dbd62c6c9c1505cbb5b247c0f'),
('fn_trasladar_cdp_red','2239d9b7b00bff53e87cf4bb5a5e17cc'),
('fn_validar_asignacion_rol','eb023c711a09ff260356568c3c21fb91'),
('fn_validar_asistencia','b6cd7d859c838e16e1d96279eb414a57'),
('fn_validar_casa_de_paz_membresia','96c6bbbaf8595050e1be413997dc3933'),
('fn_validar_cdp_cargo','2e0ab5d27a6ce9c8a2728a18dae76ec1')) q(nombre,huella) LOOP
  SELECT count(*),min(md5(pg_get_functiondef(p.oid))) INTO v_count,v_hash
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.proname=v.nombre;
  IF v_count<>1 OR v_hash IS DISTINCT FROM v.huella THEN
   RAISE EXCEPTION 'MIGRACION_GRUPO_FUNCION_CAMBIO: %',v.nombre;
  END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM pg_attribute WHERE attrelid='public.casa_de_paz_traslado'::regclass
  AND attname='iglesia_origen_id' AND NOT attisdropped) THEN RAISE EXCEPTION 'MIGRACION_GRUPO_YA_PREPARADA'; END IF;
END $guard$;

