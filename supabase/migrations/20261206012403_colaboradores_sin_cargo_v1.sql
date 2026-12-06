-- Permanent identity without granting an operational role or CdP membership.
CREATE TABLE private.cuenta_apoyo (
 persona_id uuid PRIMARY KEY REFERENCES public.persona(id),
 fecha_creacion timestamptz NOT NULL DEFAULT now(),
 origen text NOT NULL DEFAULT 'alta_apoyo'
);
ALTER TABLE private.cuenta_apoyo ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.cuenta_apoyo FROM PUBLIC, anon, authenticated;
GRANT ALL ON private.cuenta_apoyo TO service_role;
CREATE FUNCTION private.fn_cuenta_apoyo_sin_cargo()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
 SELECT (select auth.uid()) IS NOT NULL
 AND EXISTS (
   SELECT 1 FROM private.cuenta_apoyo a
   JOIN public.persona p ON p.id=a.persona_id
   WHERE p.usuario_id=(select auth.uid()) AND p.fecha_eliminacion IS NULL
 )
 AND NOT EXISTS (SELECT 1 FROM public.usuario_rol u
   WHERE u.usuario_id=(select auth.uid()) AND u.fecha_eliminacion IS NULL)
 AND NOT EXISTS (
   SELECT 1 FROM public.persona p
   WHERE p.usuario_id=(select auth.uid()) AND p.fecha_eliminacion IS NULL
   AND (
     EXISTS (SELECT 1 FROM public.iglesia i WHERE i.fecha_eliminacion IS NULL
       AND (i.pastor_id=p.id OR i.supervisor_id=p.id))
     OR EXISTS (SELECT 1 FROM public.persona_cargo x WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL)
     OR EXISTS (SELECT 1 FROM public.departamento_cargo x JOIN public.cargo c ON c.id=x.cargo_id
       WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL AND c.codigo='LIDER_DEPARTAMENTO')
     OR EXISTS (SELECT 1 FROM public.red_cargo x JOIN public.cargo c ON c.id=x.cargo_id
       WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL AND c.codigo IN ('LIDER_RED','SUBLIDER_RED'))
     OR EXISTS (SELECT 1 FROM public.casa_de_paz_cargo x JOIN public.cargo c ON c.id=x.cargo_id
       WHERE x.persona_id=p.id AND x.fecha_fin IS NULL AND x.fecha_eliminacion IS NULL AND c.codigo IN ('LIDER_CDP','SUBLIDER_CDP'))
   )
 );
$$;
REVOKE ALL ON FUNCTION private.fn_cuenta_apoyo_sin_cargo() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.fn_cuenta_apoyo_sin_cargo() TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.fn_mi_actualizacion_membresia_pendiente()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_persona persona;
BEGIN
  IF private.fn_cuenta_apoyo_sin_cargo() THEN RETURN NULL; END IF;
  -- Super Admin: cuenta de plataforma, nunca se le pide Teléfono/Ministerio.
  IF fn_es_super_admin() THEN
    RETURN NULL;
  END IF;

  SELECT * INTO v_persona FROM persona
  WHERE usuario_id = auth.uid() AND membresia_completada = true AND fecha_eliminacion IS NULL
    AND btrim(primer_nombre) <> '' AND btrim(primer_apellido) <> '';

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  IF v_persona.telefono_declarado AND v_persona.ministerio_declarado THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'iglesia_id', v_persona.iglesia_id,
    'falta_telefono', NOT v_persona.telefono_declarado,
    'falta_ministerio', NOT v_persona.ministerio_declarado
  );
END;
$function$;


CREATE OR REPLACE FUNCTION public.fn_mi_membresia_incompleta(p_iglesia_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_invitacion jsonb;
  v_iglesia_id uuid;
  v_iglesia_nombre text;
  v_rol text;
  v_borrador record;
BEGIN
  IF private.fn_cuenta_apoyo_sin_cargo() THEN RETURN NULL; END IF;
  IF EXISTS (
    SELECT 1 FROM public.persona
    WHERE usuario_id = auth.uid() AND membresia_completada = true AND fecha_eliminacion IS NULL
      AND btrim(primer_nombre) <> '' AND btrim(primer_apellido) <> ''
  ) THEN
    RETURN NULL;
  END IF;

  v_invitacion := public.fn_mi_invitacion_pendiente();
  IF v_invitacion IS NOT NULL THEN
    RETURN v_invitacion;
  END IF;

  IF p_iglesia_id IS NOT NULL THEN
    SELECT ur.iglesia_id INTO v_iglesia_id
    FROM public.usuario_rol ur
    WHERE ur.usuario_id = auth.uid() AND ur.iglesia_id = p_iglesia_id
      AND ur.rol <> 'SUPER_ADMIN' AND ur.fecha_eliminacion IS NULL
    LIMIT 1;

    IF v_iglesia_id IS NULL THEN
      RETURN NULL;
    END IF;
  ELSE
    v_iglesia_id := public.fn_mi_iglesia_membresia_general();
    IF v_iglesia_id IS NULL THEN
      RETURN NULL;
    END IF;
  END IF;

  SELECT nombre INTO v_iglesia_nombre FROM public.iglesia WHERE id = v_iglesia_id;

  SELECT ur.rol::text INTO v_rol
  FROM public.usuario_rol ur
  WHERE ur.usuario_id = auth.uid() AND ur.iglesia_id = v_iglesia_id
    AND ur.rol <> 'SUPER_ADMIN' AND ur.fecha_eliminacion IS NULL
  ORDER BY ur.fecha_creacion ASC
  LIMIT 1;

  SELECT primer_nombre, segundo_nombre, primer_apellido, segundo_apellido, sexo, fecha_nacimiento, ci, correo,
         membresia_borrador, membresia_paso_actual
  INTO v_borrador
  FROM public.persona
  WHERE usuario_id = auth.uid() AND iglesia_id = v_iglesia_id
    AND fecha_eliminacion IS NULL
    AND (membresia_completada = false OR btrim(primer_nombre) = '' OR btrim(primer_apellido) = '');

  RETURN jsonb_build_object(
    'id', NULL,
    'rol', v_rol,
    'iglesia_id', v_iglesia_id,
    'iglesia_nombre', v_iglesia_nombre,
    'destino', NULL,
    'campos_obligatorios', jsonb_build_object(
      'ci', public.fn_config_bool(v_iglesia_id, 'MEMBRESIA_CI_OBLIGATORIO'),
      'fecha_nacimiento', public.fn_config_bool(v_iglesia_id, 'MEMBRESIA_FECHA_NACIMIENTO_OBLIGATORIO'),
      'ocupacion', public.fn_config_bool(v_iglesia_id, 'MEMBRESIA_OCUPACION_OBLIGATORIO'),
      'grado_instruccion', public.fn_config_bool(v_iglesia_id, 'MEMBRESIA_GRADO_INSTRUCCION_OBLIGATORIO'),
      'estado_civil', public.fn_config_bool(v_iglesia_id, 'MEMBRESIA_ESTADO_CIVIL_OBLIGATORIO'),
      'telefono', public.fn_config_bool(v_iglesia_id, 'MEMBRESIA_TELEFONO_OBLIGATORIO')
    ),
    'paso_actual', COALESCE(v_borrador.membresia_paso_actual, 1),
    'datos_guardados', CASE WHEN v_borrador.primer_nombre IS NULL OR btrim(v_borrador.primer_nombre) = '' THEN NULL ELSE
      jsonb_build_object(
        'primer_nombre', v_borrador.primer_nombre, 'segundo_nombre', v_borrador.segundo_nombre,
        'primer_apellido', v_borrador.primer_apellido, 'segundo_apellido', v_borrador.segundo_apellido,
        'sexo', v_borrador.sexo, 'fecha_nacimiento', v_borrador.fecha_nacimiento,
        'ci', v_borrador.ci, 'correo', v_borrador.correo
      ) || COALESCE(v_borrador.membresia_borrador, '{}'::jsonb)
    END
  );
END;
$function$;


CREATE OR REPLACE FUNCTION public.fn_mis_iglesias()
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT i.id FROM iglesia i WHERE fn_es_super_admin()
  UNION
  SELECT i.id FROM iglesia i WHERE i.pastor_id = fn_mi_persona_id() AND i.fecha_eliminacion IS NULL
  UNION
  SELECT i.id FROM iglesia i WHERE i.supervisor_id = fn_mi_persona_id() AND i.fecha_eliminacion IS NULL
  UNION
  SELECT p.iglesia_id FROM persona p WHERE p.usuario_id = auth.uid() AND p.fecha_eliminacion IS NULL AND NOT private.fn_cuenta_apoyo_sin_cargo()
  UNION
  SELECT ur.iglesia_id FROM usuario_rol ur
  WHERE ur.usuario_id = auth.uid() AND ur.iglesia_id IS NOT NULL AND ur.fecha_eliminacion IS NULL;
$function$;


CREATE POLICY pol_persona_apoyo_propia_select ON public.persona FOR SELECT TO authenticated
USING ((select private.fn_cuenta_apoyo_sin_cargo()) AND usuario_id=(select auth.uid()) AND fecha_eliminacion IS NULL);
ALTER TABLE public.casa_de_paz_reporte_historial ENABLE ROW LEVEL SECURITY;
CREATE POLICY pol_historial_compatibilidad ON public.casa_de_paz_reporte_historial
FOR ALL TO authenticated
USING (NOT (select private.fn_cuenta_apoyo_sin_cargo()))
WITH CHECK (NOT (select private.fn_cuenta_apoyo_sin_cargo()));

-- Keep report totals hidden from support-only accounts, including direct API reads.
CREATE OR REPLACE VIEW public.v_reporte_totales AS
 SELECT reporte_id,
    casa_de_paz_id,
    fecha_reunion,
    count(asistencia_id) FILTER (WHERE es_menor) AS total_menores,
    count(asistencia_id) FILTER (WHERE NOT es_menor) AS total_mayores,
    count(asistencia_id) AS total_asistentes,
    count(asistencia_id) FILTER (WHERE es_visita) AS total_visitas,
    fecha_creacion,
    estado_carga
   FROM ( SELECT r.id AS reporte_id,
            r.casa_de_paz_id,
            r.fecha_reunion,
            r.fecha_creacion,
            a.id AS asistencia_id,
            a.es_visita,
                CASE
                    WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(year FROM age(r.fecha_reunion::timestamp with time zone, p.fecha_nacimiento::timestamp with time zone)) < fn_criterio(r.iglesia_id, 'EDAD_MINIMA_CREYENTE'::character varying)
                    ELSE a.es_menor
                END AS es_menor,
                CASE
                    WHEN ((r.fecha_creacion AT TIME ZONE 'America/La_Paz'::text)::date - r.fecha_reunion)::numeric <= fn_criterio(r.iglesia_id, 'DIAS_PLAZO_REPORTE'::character varying) THEN 'VERDE'::text
                    ELSE 'NARANJA'::text
                END AS estado_carga
           FROM casa_de_paz_reporte r
             LEFT JOIN casa_de_paz_asistencia a ON a.reporte_id = r.id AND a.fecha_eliminacion IS NULL
             LEFT JOIN persona p ON p.id = a.persona_id
          WHERE r.fecha_eliminacion IS NULL AND NOT r.reunion_no_realizada) base
  WHERE NOT private.fn_cuenta_apoyo_sin_cargo()
  GROUP BY reporte_id, casa_de_paz_id, fecha_reunion, fecha_creacion, estado_carga;


