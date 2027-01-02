DO $$ BEGIN
 IF (SELECT count(*) FROM public.fn_estructura_correos_respaldo(test_id(2)))<>2 THEN RAISE EXCEPTION 'Resultado esperado: nativo y responsable actual, sin duplicados'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.fn_estructura_correos_respaldo(test_id(2)) WHERE persona_id=test_id(2) AND correo='persona2@example.invalid') THEN RAISE EXCEPTION 'Falta correo de cuenta'; END IF;
 IF EXISTS(SELECT 1 FROM public.fn_estructura_correos_respaldo(test_id(2)) WHERE persona_id NOT IN(test_id(1),test_id(2))) THEN RAISE EXCEPTION 'Se filtro un caso negativo'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.fn_estructura_correos_respaldo(test_id(4)) WHERE persona_id=test_id(3)) THEN RAISE EXCEPTION 'No respeta sede elegida'; END IF;
 IF EXISTS(SELECT 1 FROM public.test_metadata a JOIN pg_proc b ON b.oid=a.oid WHERE (a.proacl,a.proconfig,a.proowner,a.prosecdef,a.provolatile) IS DISTINCT FROM (b.proacl,b.proconfig,b.proowner,b.prosecdef,b.provolatile)) THEN RAISE EXCEPTION 'Metadatos cambiaron'; END IF;
 IF (SELECT huella FROM public.test_data) IS DISTINCT FROM (SELECT md5(jsonb_agg(to_jsonb(p) ORDER BY id)::text) FROM public.persona p) THEN RAISE EXCEPTION 'Se modificaron fichas'; END IF;
END $$;
SET test.allowed='false';
DO $$ BEGIN
 BEGIN PERFORM public.fn_estructura_correos_respaldo(test_id(2)); RAISE EXCEPTION 'Falta rechazo de permiso';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN IF SQLERRM NOT LIKE 'SIN_PERMISO:%' THEN RAISE; END IF; END;
END $$;
RESET test.allowed;
SELECT 'PASS: original, responsable actual, aislamiento sede/grupo, cargos cerrados/eliminados, casa eliminada/no visible, persona eliminada, correo propio, sin cuenta, sin duplicados, permisos, datos y metadatos' resultado;
