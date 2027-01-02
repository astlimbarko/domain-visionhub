DO $$ BEGIN
 IF (SELECT count(*) FROM public.fn_estructura_correos_respaldo(test_id(2)))<>1 THEN RAISE EXCEPTION 'Baseline inesperado'; END IF;
 IF EXISTS(SELECT 1 FROM public.fn_estructura_correos_respaldo(test_id(2)) WHERE persona_id=test_id(2)) THEN RAISE EXCEPTION 'No se reprodujo exclusion'; END IF;
END $$;
CREATE TABLE public.test_metadata AS SELECT oid,proacl,proconfig,proowner,prosecdef,provolatile FROM pg_proc WHERE oid='public.fn_estructura_correos_respaldo(uuid)'::regprocedure;
CREATE TABLE public.test_data AS SELECT md5(jsonb_agg(to_jsonb(p) ORDER BY id)::text) huella FROM public.persona p;
