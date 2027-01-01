-- SOLO ejecutar en contenedor aislado con fixture, nunca en produccion.
\set ON_ERROR_STOP on
BEGIN;
DO $verify$ DECLARE a record;b record; BEGIN 
 SELECT * INTO b FROM public.test_before WHERE proname='fn_buscar_personas';
 SELECT oid,pg_get_functiondef(oid) AS definition,proacl::text acl,proowner,proconfig,prosecdef INTO a FROM pg_proc WHERE oid=b.oid;
 IF a.definition<>replace(b.definition,$old$WHERE (v_global OR p.iglesia_id = p_iglesia_id)$old$,$new$WHERE (v_global OR (p.iglesia_id = p_iglesia_id OR (
        private.fn_son_del_mismo_grupo(p.iglesia_id, p_iglesia_id)
        AND EXISTS (
          SELECT 1 FROM public.casa_de_paz_membresia sede_m
          JOIN public.casa_de_paz sede_c ON sede_c.id = sede_m.casa_de_paz_id
          WHERE sede_m.persona_id = p.id AND sede_m.es_principal
            AND sede_m.fecha_fin IS NULL AND sede_m.fecha_eliminacion IS NULL
            AND sede_c.iglesia_id = p_iglesia_id AND sede_c.activo
            AND sede_c.fecha_eliminacion IS NULL
        )
      )))$new$) THEN RAISE EXCEPTION 'Cambio ajeno fn_buscar_personas'; END IF;
 IF ROW(a.oid,a.acl,a.proowner,a.proconfig,a.prosecdef) IS DISTINCT FROM ROW(b.oid,b.acl,b.proowner,b.proconfig,b.prosecdef) THEN RAISE EXCEPTION 'Seguridad alterada fn_buscar_personas'; END IF;

 SELECT * INTO b FROM public.test_before WHERE proname='fn_estructura_crear_cdp';
 SELECT oid,pg_get_functiondef(oid) AS definition,proacl::text acl,proowner,proconfig,prosecdef INTO a FROM pg_proc WHERE oid=b.oid;
 IF a.definition<>replace(b.definition,$old$and p.iglesia_id = v_iglesia_id$old$,$new$and (p.iglesia_id = v_iglesia_id OR (
        private.fn_son_del_mismo_grupo(p.iglesia_id, v_iglesia_id)
        AND EXISTS (
          SELECT 1 FROM public.casa_de_paz_membresia sede_m
          JOIN public.casa_de_paz sede_c ON sede_c.id = sede_m.casa_de_paz_id
          WHERE sede_m.persona_id = p.id AND sede_m.es_principal
            AND sede_m.fecha_fin IS NULL AND sede_m.fecha_eliminacion IS NULL
            AND sede_c.iglesia_id = v_iglesia_id AND sede_c.activo
            AND sede_c.fecha_eliminacion IS NULL
        )
      ))$new$) THEN RAISE EXCEPTION 'Cambio ajeno fn_estructura_crear_cdp'; END IF;
 IF ROW(a.oid,a.acl,a.proowner,a.proconfig,a.prosecdef) IS DISTINCT FROM ROW(b.oid,b.acl,b.proowner,b.proconfig,b.prosecdef) THEN RAISE EXCEPTION 'Seguridad alterada fn_estructura_crear_cdp'; END IF;
 END; $verify$;
DO $cases$
DECLARE n int; pid int; cid uuid; msg text;
BEGIN
 SELECT count(*) INTO n FROM fn_buscar_personas(test_id(2),'Test',false,200,false,1,NULL,false);
 IF n<>2 THEN RAISE EXCEPTION 'Busqueda debe devolver solo miembro actual y nativo, devolvio %',n; END IF;
 IF NOT EXISTS(SELECT 1 FROM fn_buscar_personas(test_id(2),'Test Miembro',false,200,false,1,NULL,false) WHERE id=test_id(11) AND iglesia_id=test_id(1)) THEN RAISE EXCEPTION 'No encontro miembro o cambio origen'; END IF;
 FOREACH pid IN ARRAY ARRAY[11,12] LOOP
  cid:=fn_estructura_crear_cdp(test_id(201),test_id(pid),NULL);
  IF NOT EXISTS(SELECT 1 FROM casa_de_paz_cargo WHERE casa_de_paz_id=cid AND persona_id=test_id(pid)) THEN RAISE EXCEPTION 'No asigno lider'; END IF;
  IF NOT EXISTS(SELECT 1 FROM casa_de_paz_red WHERE casa_de_paz_id=cid AND red_id=test_id(201)) THEN RAISE EXCEPTION 'No relaciono red'; END IF;
 END LOOP;
 FOREACH pid IN ARRAY ARRAY[13,14,15,16,17,18,19,20,21] LOOP
  SELECT count(*) INTO n FROM casa_de_paz;
  BEGIN
   PERFORM fn_estructura_crear_cdp(test_id(201),test_id(pid),NULL);
   RAISE EXCEPTION 'Acepto persona fuera de alcance %',pid;
  EXCEPTION WHEN raise_exception THEN GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT;
   IF msg<>'ESTRUCTURA_PERSONA_FUERA_DE_IGLESIA' THEN RAISE; END IF;
  END;
  IF (SELECT count(*) FROM casa_de_paz)<>n THEN RAISE EXCEPTION 'Creacion parcial'; END IF;
 END LOOP;
 cid:=fn_estructura_crear_cdp(test_id(201),NULL,NULL);
 IF EXISTS(SELECT 1 FROM casa_de_paz_cargo WHERE casa_de_paz_id=cid) THEN RAISE EXCEPTION 'Casa sin lider asigno cargo'; END IF;
 PERFORM set_config('test.super','true',true);
 IF NOT EXISTS(SELECT 1 FROM fn_buscar_personas(test_id(2),'Test Sin',false,200,false,1,NULL,true) WHERE id=test_id(14)) THEN RAISE EXCEPTION 'Regresion busqueda global'; END IF;
 IF EXISTS(SELECT 1 FROM fn_buscar_personas(test_id(2),'Test Sin',false,200,false,1,NULL,false) WHERE id=test_id(14)) THEN RAISE EXCEPTION 'Fuga al desactivar global'; END IF;
 PERFORM set_config('test.logged','false',true);
 BEGIN
  PERFORM fn_estructura_crear_cdp(test_id(201),test_id(11),NULL);
  RAISE EXCEPTION 'Acepto sin login';
 EXCEPTION WHEN raise_exception THEN GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT; IF msg<>'NO_AUTENTICADO' THEN RAISE; END IF; END;
 PERFORM set_config('test.logged','true',true);
 PERFORM set_config('test.allowed','false',true);
 BEGIN
  PERFORM fn_estructura_crear_cdp(test_id(201),test_id(11),NULL);
  RAISE EXCEPTION 'Acepto sin permisos';
 EXCEPTION WHEN raise_exception THEN GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT; IF msg<>'SIN_PERMISO' THEN RAISE; END IF; END;
 BEGIN
  PERFORM fn_buscar_personas(test_id(2),'Test',false,200,false,1,NULL,false);
  RAISE EXCEPTION 'Busqueda fuera de alcance permitida';
 EXCEPTION WHEN raise_exception THEN GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT; IF msg<>'IGLESIA_FUERA_DE_ALCANCE' THEN RAISE; END IF; END;
 PERFORM set_config('test.allowed','true',true);
 PERFORM set_config('test.otp','true',true);
 BEGIN
  PERFORM fn_estructura_crear_cdp(test_id(201),test_id(11),'000000');
  RAISE EXCEPTION 'Acepto OTP invalido';
 EXCEPTION WHEN raise_exception THEN GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT; IF msg<>'OTP_INVALIDO' THEN RAISE; END IF; END;
 PERFORM fn_estructura_crear_cdp(test_id(201),test_id(11),'111111');
 IF (SELECT iglesia_id FROM persona WHERE id=test_id(11))<>test_id(1) THEN RAISE EXCEPTION 'Cambio origen'; END IF;
 IF (SELECT casa_de_paz_id FROM casa_de_paz_membresia WHERE persona_id=test_id(11))<>test_id(101) THEN RAISE EXCEPTION 'Cambio membresia'; END IF;
 RAISE NOTICE 'PASS: busqueda/creacion sede, 9 exclusiones, sin parciales, global acotado, login, permisos, OTP, identidad y membresia intactas';
END;
$cases$;
ROLLBACK;
