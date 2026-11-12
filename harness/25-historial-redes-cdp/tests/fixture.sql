-- Esquema mínimo de prueba: datos sintéticos, jamás ejecutar contra Supabase.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE SCHEMA private;
-- Coincide con la ubicación comprobada en producción.
CREATE EXTENSION btree_gist WITH SCHEMA public;
CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE TABLE public.iglesia(id uuid PRIMARY KEY,nombre text);
CREATE TABLE public.red(id uuid PRIMARY KEY,iglesia_id uuid REFERENCES iglesia,nombre text,activo boolean DEFAULT true,fecha_eliminacion timestamptz);
CREATE TABLE public.casa_de_paz(id uuid PRIMARY KEY,iglesia_id uuid REFERENCES iglesia,nombre text,activo boolean DEFAULT true,fecha_eliminacion timestamptz);
ALTER TABLE public.red ADD COLUMN color text DEFAULT '#000000';
CREATE TABLE public.persona(id uuid PRIMARY KEY,nombre varchar);
CREATE TABLE public.cargo(id uuid PRIMARY KEY,codigo text);
CREATE TABLE public.casa_de_paz_cargo(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),persona_id uuid REFERENCES persona,casa_de_paz_id uuid REFERENCES casa_de_paz,cargo_id uuid REFERENCES cargo,fecha_fin date,fecha_eliminacion timestamptz);
CREATE TABLE public.departamento(id uuid PRIMARY KEY,iglesia_id uuid REFERENCES iglesia,nombre text,activo boolean,fecha_eliminacion timestamptz);
CREATE TABLE public.moneda(id uuid PRIMARY KEY,codigo char(3),simbolo varchar,orden integer);
CREATE TABLE public.finanzas_tipo_ingreso(id uuid PRIMARY KEY,codigo varchar,orden integer);
CREATE TABLE public.finanzas_ingreso(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),casa_de_paz_id uuid REFERENCES casa_de_paz,
 iglesia_id uuid REFERENCES iglesia,tipo_ingreso_id uuid REFERENCES finanzas_tipo_ingreso,moneda_id uuid REFERENCES moneda,monto numeric,fecha date,fecha_eliminacion timestamptz);
CREATE TABLE public.tipo_evangelismo(id uuid PRIMARY KEY,nombre varchar,color char(7),codigo varchar);
CREATE TABLE public.evangelismo(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),casa_de_paz_id uuid REFERENCES casa_de_paz,
 persona_id uuid REFERENCES persona,tipo_evangelismo_id uuid REFERENCES tipo_evangelismo,fecha date,domicilio text,fecha_eliminacion timestamptz);
CREATE TABLE public.evento(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),iglesia_id uuid REFERENCES iglesia,red_id uuid REFERENCES red,
 tipo_evento_id uuid,titulo text,fecha_inicio date,creado_por uuid,fecha_eliminacion timestamptz);
CREATE TABLE public.tipo_evento(id uuid PRIMARY KEY,codigo varchar);
CREATE UNIQUE INDEX test_evento_unico ON evento(red_id,tipo_evento_id,fecha_inicio) WHERE fecha_eliminacion IS NULL;
CREATE TABLE public.casa_de_paz_red(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),iglesia_id uuid REFERENCES iglesia,
 casa_de_paz_id uuid REFERENCES casa_de_paz,red_id uuid REFERENCES red,
 fecha_inicio date NOT NULL,fecha_fin date,fecha_eliminacion timestamptz,
 creado_por uuid,fecha_creacion timestamptz DEFAULT now(),actualizado_por uuid,fecha_actualizacion timestamptz,
 CHECK(fecha_fin IS NULL OR fecha_fin>=fecha_inicio)
);
CREATE UNIQUE INDEX uq_cdp_red_vigente ON casa_de_paz_red(casa_de_paz_id)
 WHERE fecha_fin IS NULL AND fecha_eliminacion IS NULL;
CREATE TABLE public.casa_de_paz_membresia(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),persona_id uuid,casa_de_paz_id uuid REFERENCES casa_de_paz,
 iglesia_id uuid,es_principal boolean DEFAULT true,fecha_inicio date,fecha_fin date,fecha_eliminacion timestamptz
);
CREATE TABLE public.casa_de_paz_reporte(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),casa_de_paz_id uuid REFERENCES casa_de_paz,
 iglesia_id uuid,fecha_reunion date,fecha_creacion timestamptz DEFAULT now(),
 reunion_no_realizada boolean DEFAULT false,fecha_eliminacion timestamptz,evento_megafiesta_id uuid
);
CREATE TABLE public.casa_de_paz_asistencia(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),reporte_id uuid REFERENCES casa_de_paz_reporte,
 persona_id uuid,fecha_eliminacion timestamptz
);
CREATE VIEW public.v_reporte_totales AS
 SELECT r.id reporte_id,r.casa_de_paz_id,r.fecha_reunion,count(a.id) total_asistentes
 FROM casa_de_paz_reporte r LEFT JOIN casa_de_paz_asistencia a
 ON a.reporte_id=r.id AND a.fecha_eliminacion IS NULL
 WHERE r.fecha_eliminacion IS NULL AND NOT r.reunion_no_realizada
 GROUP BY r.id,r.casa_de_paz_id,r.fecha_reunion;
CREATE TABLE public.estructura_organigrama(iglesia_id uuid PRIMARY KEY,otp_requerido boolean);
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
 SELECT nullif(current_setting('test.actor',true),'')::uuid;
$$;
CREATE OR REPLACE FUNCTION public.fn_es_super_admin() RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce(current_setting('test.rol',true)='admin',false);
$$;
CREATE OR REPLACE FUNCTION public.fn_es_pastor_en(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT false $$;
CREATE OR REPLACE FUNCTION public.fn_es_lider_evangelismo_en(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT false $$;
CREATE OR REPLACE FUNCTION public.fn_es_operativo_en(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce(current_setting('test.rol',true)='operativo',false);
$$;
CREATE OR REPLACE FUNCTION public.fn_es_lider_de_red(p_id uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce(current_setting('test.rol',true)='lider',false)
 AND p_id=nullif(current_setting('test.red',true),'')::uuid;
$$;
CREATE OR REPLACE FUNCTION public.fn_verificar_otp(text) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT coalesce($1='otp-ficticio-valido',false);
$$;
CREATE OR REPLACE FUNCTION public.fn_mis_iglesias() RETURNS SETOF uuid LANGUAGE sql STABLE AS $$
 SELECT id FROM iglesia WHERE auth.uid() IS NOT NULL;
$$;
CREATE OR REPLACE FUNCTION public.fn_nombre_completo(p public.persona) RETURNS text LANGUAGE sql STABLE AS $$ SELECT p.nombre::text $$;
CREATE OR REPLACE FUNCTION public.fn_etiqueta_cdp(uuid) RETURNS text LANGUAGE sql STABLE AS $$ SELECT nombre FROM casa_de_paz WHERE id=$1 $$;
CREATE OR REPLACE FUNCTION public.fn_puede_reportar_cdp(uuid) RETURNS boolean LANGUAGE sql STABLE AS $$ SELECT public.fn_es_super_admin() $$;
CREATE OR REPLACE FUNCTION public.fn_redes_incompletas(uuid)
 RETURNS TABLE(red_id uuid,falta_departamentos boolean,falta_ministerio boolean) LANGUAGE sql STABLE AS $$
 SELECT id,false,false FROM red WHERE iglesia_id=$1;
$$;
CREATE OR REPLACE FUNCTION public.fn_conteo_estados(uuid) RETURNS TABLE(sigla text,total bigint)
 LANGUAGE sql STABLE AS $$ SELECT 'SINTETICO'::text,0::bigint $$;
CREATE OR REPLACE FUNCTION public.fn_alertas_supervisor(uuid) RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT '[]'::jsonb $$;
-- La siguiente función de auditoría es un sustituto mínimo del trigger de producción.
CREATE OR REPLACE FUNCTION public.test_auditoria_relacion() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='INSERT' THEN NEW.creado_por:=auth.uid();
 ELSE NEW.actualizado_por:=auth.uid(); NEW.fecha_actualizacion:=now(); END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER test_auditoria BEFORE INSERT OR UPDATE ON casa_de_paz_red
 FOR EACH ROW EXECUTE FUNCTION test_auditoria_relacion();
GRANT USAGE ON SCHEMA public,auth TO authenticated,anon;
