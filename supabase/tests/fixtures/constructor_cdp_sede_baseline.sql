-- SOLO base PostgreSQL vacia de pruebas. No ejecutar en produccion.
CREATE SCHEMA auth; CREATE SCHEMA private; CREATE ROLE authenticated;
CREATE TYPE public.sexo_enum AS ENUM ('M','F');
CREATE FUNCTION public.test_id(integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT lpad($1::text,32,'0')::uuid $$;
CREATE TABLE public.iglesia(id uuid PRIMARY KEY,nombre varchar,grupo_id uuid);
CREATE TABLE public.persona(id uuid PRIMARY KEY,iglesia_id uuid,primer_nombre varchar,segundo_nombre varchar,primer_apellido varchar,segundo_apellido varchar,sexo sexo_enum,fecha_nacimiento date,ci varchar,correo varchar,oculto boolean default false,membresia_completada boolean default true,fecha_eliminacion timestamptz);
CREATE TABLE public.casa_de_paz(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),iglesia_id uuid,nombre varchar,activo boolean DEFAULT true,fecha_eliminacion timestamptz,creado_por uuid,actualizado_por uuid);
CREATE TABLE public.casa_de_paz_membresia(id uuid DEFAULT gen_random_uuid(),persona_id uuid,casa_de_paz_id uuid,es_principal boolean default true,fecha_fin date,fecha_eliminacion timestamptz);
CREATE TABLE public.red(id uuid PRIMARY KEY,iglesia_id uuid,nombre varchar,fecha_eliminacion timestamptz);
CREATE TABLE public.casa_de_paz_red(id uuid DEFAULT gen_random_uuid(),iglesia_id uuid,casa_de_paz_id uuid,red_id uuid,fecha_inicio date,fecha_fin date,fecha_eliminacion timestamptz,creado_por uuid,actualizado_por uuid);
CREATE TABLE public.cargo(id uuid PRIMARY KEY,codigo varchar,activo boolean DEFAULT true,fecha_eliminacion timestamptz);
CREATE TABLE public.casa_de_paz_cargo(id uuid DEFAULT gen_random_uuid(),iglesia_id uuid,casa_de_paz_id uuid,persona_id uuid,cargo_id uuid,fecha_inicio date,creado_por uuid,actualizado_por uuid);
CREATE TABLE public.persona_estado(persona_id uuid,estado_id uuid,fecha_fin date,fecha_eliminacion timestamptz);
CREATE TABLE public.estado(id uuid,sigla varchar,nombre varchar);
CREATE TABLE public.telefono(id uuid,numero varchar);
CREATE TABLE public.telefono_asignacion(persona_id uuid,telefono_id uuid,es_principal boolean,activo boolean,fecha_eliminacion timestamptz);
CREATE TABLE public.persona_llegada(persona_id uuid,casa_paz_url_id uuid,motivo_llegada_id uuid,fecha_creacion timestamptz,fecha_eliminacion timestamptz);
CREATE TABLE public.motivo_llegada(id uuid,codigo varchar);
CREATE TABLE public.evangelismo(persona_id uuid,tipo_evangelismo_id uuid,fecha_eliminacion timestamptz);
CREATE TABLE public.tipo_evangelismo(id uuid,codigo varchar);
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT CASE WHEN coalesce(current_setting('test.logged',true),'true')='false' THEN NULL::uuid ELSE public.test_id(900) END $$;
CREATE FUNCTION public.fn_mis_iglesias() RETURNS SETOF uuid LANGUAGE sql STABLE AS $$ SELECT CASE WHEN coalesce(current_setting('test.allowed',true),'true')='false' THEN public.test_id(999) ELSE public.test_id(2) END $$;
CREATE FUNCTION public.fn_es_super_admin() RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT coalesce(current_setting('test.super',true),'false')='true' $$;
CREATE FUNCTION public.fn_nombre_completo(public.persona) RETURNS text LANGUAGE sql STABLE AS $$ SELECT concat_ws(' ',$1.primer_nombre,$1.primer_apellido) $$;
CREATE FUNCTION public.fn_etiqueta_cdp(uuid) RETURNS text LANGUAGE sql STABLE AS $$ SELECT nombre::text FROM public.casa_de_paz WHERE id=$1 $$;
CREATE FUNCTION private.fn_son_del_mismo_grupo(uuid,uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT coalesce((SELECT a.grupo_id=b.grupo_id FROM public.iglesia a CROSS JOIN public.iglesia b WHERE a.id=$1 AND b.id=$2),false) $$;
CREATE FUNCTION private.fn_estructura_puede_administrar_red(uuid,uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT coalesce(current_setting('test.allowed',true),'true')<>'false' $$;
CREATE FUNCTION private.fn_estructura_exigir_otp(uuid,text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF coalesce(current_setting('test.otp',true),'false')='true' AND $2 IS DISTINCT FROM '111111' THEN RAISE EXCEPTION 'OTP_INVALIDO'; END IF; END $$;
CREATE OR REPLACE FUNCTION public.fn_buscar_personas(p_iglesia_id uuid, p_texto text DEFAULT NULL::text, p_incluir_ocultas boolean DEFAULT false, p_limite integer DEFAULT 200, p_excluir_semillas boolean DEFAULT false, p_pagina integer DEFAULT 1, p_por_pagina integer DEFAULT NULL::integer, p_permitir_global boolean DEFAULT true)
 RETURNS TABLE(id uuid, nombre_completo text, sexo sexo_enum, fecha_nacimiento date, edad integer, ci character varying, correo character varying, oculto boolean, estado_sigla character varying, estado_nombre character varying, casa_de_paz_id uuid, casa_de_paz_etiqueta text, red_nombre character varying, telefono_principal character varying, via_registro text, membresia_completada boolean, iglesia_id uuid, iglesia_nombre character varying, total bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_por_pagina INT := COALESCE(p_por_pagina, p_limite);
  v_offset INT := GREATEST(p_pagina - 1, 0) * v_por_pagina;
  v_global BOOLEAN;
BEGIN
  IF p_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'IGLESIA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  v_global := fn_es_super_admin() AND p_permitir_global;

  RETURN QUERY
  SELECT p.id, fn_nombre_completo(p), p.sexo, p.fecha_nacimiento,
         CASE WHEN p.fecha_nacimiento IS NULL THEN NULL
              ELSE EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END,
         p.ci, p.correo, p.oculto,
         e.sigla, e.nombre,
         cdp.id, CASE WHEN cdp.id IS NOT NULL THEN fn_etiqueta_cdp(cdp.id) ELSE NULL END,
         r.nombre,
         tel.numero,
         CASE
           WHEN llegada.motivo_codigo = 'INVITACION_PERSONAL' AND llegada.casa_paz_url_id IS NOT NULL THEN 'URL'
           WHEN llegada.motivo_codigo = 'INVITACION_PERSONAL' AND llegada.casa_paz_url_id IS NULL THEN 'FORMULARIO'
           ELSE NULL
         END,
         p.membresia_completada,
         p.iglesia_id, ig.nombre,
         count(*) OVER()
  FROM persona p
  LEFT JOIN iglesia ig ON ig.id = p.iglesia_id
  LEFT JOIN persona_estado pe ON pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL
  LEFT JOIN estado e ON e.id = pe.estado_id
  LEFT JOIN casa_de_paz_membresia cm ON cm.persona_id = p.id AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
  LEFT JOIN casa_de_paz cdp ON cdp.id = cm.casa_de_paz_id
  LEFT JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = cdp.id AND cdr.fecha_fin IS NULL AND cdr.fecha_eliminacion IS NULL
  LEFT JOIN red r ON r.id = cdr.red_id
  LEFT JOIN telefono_asignacion ta ON ta.persona_id = p.id AND ta.es_principal AND ta.activo AND ta.fecha_eliminacion IS NULL
  LEFT JOIN telefono tel ON tel.id = ta.telefono_id
  LEFT JOIN LATERAL (
    SELECT pl.casa_paz_url_id, ml.codigo AS motivo_codigo
    FROM persona_llegada pl
    JOIN motivo_llegada ml ON ml.id = pl.motivo_llegada_id
    WHERE pl.persona_id = p.id AND pl.fecha_eliminacion IS NULL
    ORDER BY pl.fecha_creacion DESC
    LIMIT 1
  ) llegada ON true
  WHERE (v_global OR p.iglesia_id = p_iglesia_id)
    AND p.fecha_eliminacion IS NULL
    AND (p_incluir_ocultas OR NOT p.oculto)
    AND (
      NOT p_excluir_semillas OR NOT EXISTS (
        SELECT 1 FROM evangelismo ev
        JOIN tipo_evangelismo te ON te.id = ev.tipo_evangelismo_id
        WHERE ev.persona_id = p.id AND te.codigo = 'SEMILLA' AND ev.fecha_eliminacion IS NULL
      )
    )
    AND (
      p_texto IS NULL OR btrim(p_texto) = '' OR
      fn_nombre_completo(p) ILIKE '%' || p_texto || '%' OR
      p.ci ILIKE '%' || p_texto || '%' OR
      p.correo ILIKE '%' || p_texto || '%'
    )
  ORDER BY p.primer_apellido, p.primer_nombre
  LIMIT v_por_pagina OFFSET v_offset;
END;
$function$;
CREATE OR REPLACE FUNCTION public.fn_estructura_crear_cdp(p_red_id uuid, p_lider_persona_id uuid DEFAULT NULL::uuid, p_otp text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_iglesia_id uuid;
  v_cdp_id uuid;
  v_cargo_lider_id uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'NO_AUTENTICADO' using errcode = 'P0001';
  end if;

  select r.iglesia_id
  into v_iglesia_id
  from public.red r
  where r.id = p_red_id and r.fecha_eliminacion is null
  for update;

  if v_iglesia_id is null then
    raise exception 'ESTRUCTURA_RED_NO_ENCONTRADA' using errcode = 'P0001';
  end if;

  if not private.fn_estructura_puede_administrar_red(v_iglesia_id, p_red_id) then
    raise exception 'SIN_PERMISO' using errcode = 'P0001';
  end if;

  perform private.fn_estructura_exigir_otp(v_iglesia_id, p_otp);

  if p_lider_persona_id is not null and not exists (
    select 1
    from public.persona p
    where p.id = p_lider_persona_id
      and p.iglesia_id = v_iglesia_id
      and p.fecha_eliminacion is null
  ) then
    raise exception 'ESTRUCTURA_PERSONA_FUERA_DE_IGLESIA' using errcode = 'P0001';
  end if;

  insert into public.casa_de_paz (iglesia_id, nombre, creado_por, actualizado_por)
  values (v_iglesia_id, null, (select auth.uid()), (select auth.uid()))
  returning id into v_cdp_id;

  insert into public.casa_de_paz_red (
    iglesia_id, casa_de_paz_id, red_id, fecha_inicio, creado_por, actualizado_por
  ) values (
    v_iglesia_id, v_cdp_id, p_red_id, current_date, (select auth.uid()), (select auth.uid())
  );

  if p_lider_persona_id is not null then
    select c.id
    into v_cargo_lider_id
    from public.cargo c
    where c.codigo = 'LIDER_CDP'
      and c.activo
      and c.fecha_eliminacion is null;

    if v_cargo_lider_id is null then
      raise exception 'ESTRUCTURA_CARGO_CDP_NO_DISPONIBLE' using errcode = 'P0001';
    end if;

    insert into public.casa_de_paz_cargo (
      iglesia_id, casa_de_paz_id, persona_id, cargo_id, fecha_inicio,
      creado_por, actualizado_por
    ) values (
      v_iglesia_id, v_cdp_id, p_lider_persona_id, v_cargo_lider_id, current_date,
      (select auth.uid()), (select auth.uid())
    );
  end if;

  return v_cdp_id;
end;
$function$;
GRANT EXECUTE ON FUNCTION public.fn_buscar_personas(uuid,text,boolean,integer,boolean,integer,integer,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_estructura_crear_cdp(uuid,uuid,text) TO authenticated;
CREATE TABLE public.test_before AS SELECT oid,proname,pg_get_functiondef(oid) AS definition,proacl::text acl,proowner,proconfig,prosecdef FROM pg_proc WHERE oid IN ('public.fn_buscar_personas(uuid,text,boolean,integer,boolean,integer,integer,boolean)'::regprocedure,'public.fn_estructura_crear_cdp(uuid,uuid,text)'::regprocedure);
INSERT INTO iglesia VALUES (test_id(1),'Origen',test_id(1)),(test_id(2),'Sede actual',test_id(1)),(test_id(3),'Ajena',test_id(3)),(test_id(4),'Otra sede grupo',test_id(1));
INSERT INTO red VALUES(test_id(201),test_id(2),'Red prueba',NULL);
INSERT INTO cargo VALUES(test_id(301),'LIDER_CDP',true,NULL);
INSERT INTO casa_de_paz(id,iglesia_id,nombre,activo,fecha_eliminacion) VALUES
(test_id(101),test_id(2),'Actual',true,NULL),(test_id(102),test_id(2),'Inactiva',false,NULL),(test_id(103),test_id(2),'Eliminada',true,now()),(test_id(104),test_id(4),'Otra sede',true,NULL);
INSERT INTO persona(id,iglesia_id,primer_nombre,primer_apellido) VALUES
(test_id(11),test_id(1),'Test','Miembro sede'),(test_id(12),test_id(2),'Test','Nativo'),
(test_id(13),test_id(3),'Test','Ajeno con vinculo'),(test_id(14),test_id(1),'Test','Sin pertenencia'),
(test_id(15),test_id(1),'Test','Pertenencia cerrada'),(test_id(16),test_id(1),'Test','Secundaria'),
(test_id(17),test_id(1),'Test','Pertenencia eliminada'),(test_id(18),test_id(1),'Test','Casa inactiva'),
(test_id(19),test_id(1),'Test','Otra sede'),(test_id(20),test_id(1),'Test','Persona eliminada'),
(test_id(21),test_id(1),'Test','Casa eliminada');
UPDATE persona SET fecha_eliminacion=now() WHERE id=test_id(20);
INSERT INTO casa_de_paz_membresia(persona_id,casa_de_paz_id,es_principal,fecha_fin,fecha_eliminacion) VALUES
(test_id(11),test_id(101),true,NULL,NULL),(test_id(13),test_id(101),true,NULL,NULL),
(test_id(15),test_id(101),true,current_date,NULL),(test_id(16),test_id(101),false,NULL,NULL),
(test_id(17),test_id(101),true,NULL,now()),(test_id(18),test_id(102),true,NULL,NULL),
(test_id(19),test_id(104),true,NULL,NULL),(test_id(20),test_id(101),true,NULL,NULL),
(test_id(21),test_id(103),true,NULL,NULL);
DO $baseline$
DECLARE msg text;
BEGIN
 IF EXISTS(SELECT 1 FROM fn_buscar_personas(test_id(2),'Test',false,200,false,1,NULL,false) WHERE id=test_id(11)) THEN RAISE EXCEPTION 'No se reprodujo exclusion'; END IF;
 BEGIN
  PERFORM fn_estructura_crear_cdp(test_id(201),test_id(11),NULL);
  RAISE EXCEPTION 'No se reprodujo rechazo';
 EXCEPTION WHEN raise_exception THEN GET STACKED DIAGNOSTICS msg=MESSAGE_TEXT;
  IF msg<>'ESTRUCTURA_PERSONA_FUERA_DE_IGLESIA' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS baseline: miembro actual excluido y creacion rechazada antes del fix';
END;
$baseline$;
