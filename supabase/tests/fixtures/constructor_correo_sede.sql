-- SOLO base vacia aislada. Autorizacion simulada explicitamente, sin datos reales.
CREATE SCHEMA auth; CREATE SCHEMA private;
CREATE ROLE anon; CREATE ROLE authenticated;
CREATE FUNCTION public.test_id(integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT lpad($1::text,32,'0')::uuid $$;
CREATE TABLE public.iglesia(id uuid PRIMARY KEY, grupo integer);
INSERT INTO public.iglesia VALUES(test_id(1),10),(test_id(2),10),(test_id(3),11),(test_id(4),10);
CREATE TABLE auth.users(id uuid PRIMARY KEY,email text);
CREATE TABLE public.persona(id uuid PRIMARY KEY,iglesia_id uuid,usuario_id uuid,correo text,fecha_eliminacion timestamptz);
CREATE TABLE public.cargo(id uuid PRIMARY KEY,codigo text);
CREATE TABLE public.red_cargo(iglesia_id uuid,persona_id uuid,cargo_id uuid,fecha_fin date,fecha_eliminacion timestamptz);
CREATE TABLE public.casa_de_paz(id uuid PRIMARY KEY,iglesia_id uuid,visible boolean default true,fecha_eliminacion timestamptz);
CREATE TABLE public.casa_de_paz_cargo(persona_id uuid,casa_de_paz_id uuid,fecha_fin date,fecha_eliminacion timestamptz);
CREATE FUNCTION public.fn_es_super_admin() RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT false $$;
CREATE FUNCTION public.fn_es_operativo_en(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT coalesce(current_setting('test.allowed',true),'true')='true' $$;
CREATE FUNCTION public.fn_es_pastor_en(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT false $$;
CREATE FUNCTION public.fn_mi_persona_id() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT public.test_id(900) $$;
CREATE FUNCTION private.fn_son_del_mismo_grupo(uuid,uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT coalesce((SELECT a.grupo=b.grupo FROM public.iglesia a CROSS JOIN public.iglesia b WHERE a.id=$1 AND b.id=$2),false) $$;
CREATE FUNCTION public.fn_puede_ver_cdp(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT visible FROM public.casa_de_paz WHERE id=$1 $$;
INSERT INTO auth.users SELECT test_id(100+n),'persona'||n||'@example.invalid' FROM generate_series(1,11) n;
INSERT INTO public.persona SELECT test_id(n),test_id(CASE WHEN n=1 THEN 2 WHEN n=4 THEN 3 ELSE 1 END),test_id(100+n),NULL,NULL FROM generate_series(1,11) n;
UPDATE public.persona SET fecha_eliminacion=now() WHERE id=test_id(8);
UPDATE public.persona SET correo='contacto@example.invalid' WHERE id=test_id(9);
UPDATE public.persona SET usuario_id=NULL WHERE id=test_id(10);
INSERT INTO public.casa_de_paz VALUES(test_id(20),test_id(2),true,NULL),(test_id(21),test_id(4),true,NULL),(test_id(22),test_id(2),true,now()),(test_id(23),test_id(2),false,NULL);
INSERT INTO public.casa_de_paz_cargo SELECT test_id(n),test_id(CASE WHEN n=3 THEN 21 WHEN n=7 THEN 22 WHEN n=11 THEN 23 ELSE 20 END),CASE WHEN n=5 THEN CURRENT_DATE ELSE NULL END,CASE WHEN n=6 THEN now() ELSE NULL END FROM generate_series(2,11) n;
-- Dos cargos de una misma persona no deben duplicar el correo.
INSERT INTO public.casa_de_paz_cargo VALUES(test_id(2),test_id(20),NULL,NULL);
