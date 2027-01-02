BEGIN;

CREATE OR REPLACE FUNCTION cleandb_private.merge_review_references(p_source uuid, p_destination uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  f record;
  has_row boolean;
begin
  for f in
    select ns.nspname, cl.relname, at.attname
    from pg_catalog.pg_constraint c
    join pg_catalog.pg_class cl on cl.oid = c.conrelid
    join pg_catalog.pg_namespace ns on ns.oid = cl.relnamespace
    join pg_catalog.pg_attribute at on at.attrelid = c.conrelid and at.attnum = c.conkey[1]
    where c.contype = 'f'
      and c.confrelid = 'public.persona'::regclass
      and (ns.nspname, cl.relname) <> ('public', 'persona_estado')
      and not (
        ns.nspname = 'public' and at.attname = 'persona_id' and cl.relname in (
          'persona_detalle','telefono_asignacion','direccion_asignacion','casa_de_paz_membresia',
          'casa_de_paz_asistencia','evangelismo','evangelismo_red'
        )
      )
    order by ns.nspname, cl.relname, at.attname
  loop
    execute format('select exists (select 1 from %I.%I where %I = $1)', f.nspname, f.relname, f.attname)
      into has_row using p_source;
    if not has_row then
      continue;
    end if;

    BEGIN
      EXECUTE format('update %I.%I set %I = $2 where %I = $1', f.nspname, f.relname, f.attname, f.attname)
        USING p_source,p_destination;
    EXCEPTION WHEN unique_violation OR foreign_key_violation OR check_violation THEN
      RAISE EXCEPTION USING ERRCODE='PT409', MESSAGE=format('Revisa el vínculo protegido %I.%I. No se guardó la unión.',f.nspname,f.relname);
    END;
  end loop;
end;
$function$;
REVOKE ALL ON FUNCTION cleandb_private.merge_review_references(uuid,uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.cleandb_revisar_union(
  p_scope uuid, p_people jsonb, p_destination uuid, p_choices jsonb DEFAULT '{}'::jsonb,
  p_group text DEFAULT NULL, p_token text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
DECLARE
  iglesia uuid;
  ids uuid[];
  source uuid;
  item record;
  campo text;
  opciones jsonb;
  elegido jsonb;
  valores jsonb := '{}'::jsonb;
  fields jsonb := '[]'::jsonb;
  records jsonb;
  bloqueos text[] := '{}';
  token text;
  faltantes text[] := '{}';
  completas boolean;
  completa boolean;
  cuenta uuid;
  cuenta_persona public.persona%rowtype;
  cuentas integer;
  estado text;
  link text;
  base_before jsonb;
  base_after jsonb;
  entrada jsonb;
  detalle public.persona_detalle%rowtype;
  campos_persona constant text[] := array['primer_nombre','segundo_nombre','primer_apellido','segundo_apellido',
    'sexo','ci','fecha_nacimiento','correo','apellido_casada'];
  campos_membresia constant text[] := array['nacimiento_ciudad','estado_civil','grado_instruccion','ocupacion',
    'bautizado','bautizado_en_nuestra_iglesia','fecha_bautizo','bautismo_anio','bautismo_mes','bautismo_dia',
    'bautismo_precision_fecha','fecha_retiro','discipulado_nivel'];
BEGIN
  SELECT s.iglesia_id INTO iglesia FROM cleandb_private.operational_scopes() s
  WHERE s.id=p_scope AND s.red_id IS NULL AND s.casa_de_paz_id IS NULL;
  IF auth.uid() IS NULL OR iglesia IS NULL THEN
    RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='La unión requiere acceso a toda la iglesia.';
  END IF;
  IF jsonb_typeof(p_people) IS DISTINCT FROM 'array' OR jsonb_typeof(p_choices) IS DISTINCT FROM 'object'
     OR jsonb_array_length(p_people) NOT BETWEEN 2 AND 50 THEN
    RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='Selecciona entre 2 y 50 fichas para revisar.';
  END IF;
  SELECT array_agg(DISTINCT x.id ORDER BY x.id) INTO ids FROM jsonb_to_recordset(p_people) x(id uuid);
  IF cardinality(ids)<>jsonb_array_length(p_people) OR array_position(ids,NULL) IS NOT NULL
    OR p_destination IS NULL OR NOT (p_destination=ANY(ids))
    OR NOT cleandb_private.people_in_operational_scope(iglesia,ids,p_scope) THEN
    RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Una ficha está fuera del alcance vigente.';
  END IF;

  IF p_token IS NOT NULL THEN
    LOCK TABLE public.persona IN SHARE ROW EXCLUSIVE MODE;
    PERFORM FROM public.persona p WHERE p.id=ANY(ids) ORDER BY p.id FOR UPDATE;
    PERFORM FROM public.persona_estado pe WHERE pe.persona_id=ANY(ids) AND pe.fecha_fin IS NULL
      AND pe.fecha_eliminacion IS NULL ORDER BY pe.persona_id FOR UPDATE;
    PERFORM FROM public.persona_detalle d WHERE d.persona_id=ANY(ids) ORDER BY d.persona_id FOR UPDATE;
    IF NOT cleandb_private.people_in_operational_scope(iglesia,ids,p_scope) THEN
      RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='Una ficha está fuera del alcance vigente.';
    END IF;
  END IF;

  IF p_group IS NOT NULL AND ids IS DISTINCT FROM
     (SELECT g.person_ids FROM cleandb_private.duplicate_exact_groups(p_scope,p_group) g) THEN
    RAISE EXCEPTION USING ERRCODE='PT409', MESSAGE='El grupo cambió. Vuelve a abrirlo antes de unir.';
  END IF;

  FOR item IN SELECT * FROM jsonb_to_recordset(p_people) x(id uuid,version text,state_version uuid) LOOP
    SELECT cleandb_private.cleanup_snapshot(p) INTO STRICT entrada FROM public.persona p WHERE p.id=item.id;
    IF entrada->>'version' IS DISTINCT FROM item.version OR (entrada->>'state_version')::uuid IS DISTINCT FROM item.state_version THEN
      RAISE EXCEPTION USING ERRCODE='PT409', MESSAGE='Una ficha cambió. Vuelve a abrir la comparación.';
    END IF;
  END LOOP;

  SELECT jsonb_agg(jsonb_build_object('id',p.id,'nombre',public.fn_nombre_completo(p),
         'persona',to_jsonb(p),'detalle',to_jsonb(d),'snapshot',cleandb_private.cleanup_snapshot(p),'estado',cleandb_private.cleanup_snapshot(p)->'state')
         ORDER BY p.id), bool_or(p.membresia_completada), count(DISTINCT p.usuario_id)
  INTO records,completas,cuentas
  FROM public.persona p LEFT JOIN public.persona_detalle d ON d.persona_id=p.id AND d.fecha_eliminacion IS NULL
  WHERE p.id=ANY(ids);
  IF cuentas>1 THEN
    bloqueos:=array_append(bloqueos,'Las fichas tienen cuentas de acceso diferentes.');
  END IF;
  IF EXISTS(SELECT FROM public.persona_detalle d WHERE d.persona_id=p_destination AND d.fecha_eliminacion IS NOT NULL) THEN
    bloqueos:=array_append(bloqueos,'La ficha base contiene un detalle de membresía archivado. Revisa ese registro antes de unir.');
  END IF;
  IF NOT EXISTS(SELECT FROM public.casa_de_paz_membresia m WHERE m.persona_id=p_destination AND m.es_principal
      AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL)
    AND (SELECT count(DISTINCT m.casa_de_paz_id) FROM public.casa_de_paz_membresia m
      WHERE m.persona_id=ANY(ids) AND m.es_principal AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL)>1 THEN
    bloqueos:=array_append(bloqueos,'Hay más de una Casa de Paz principal. Elige una ficha base con la Casa de Paz que deseas conservar.');
  END IF;

  FOREACH campo IN ARRAY campos_persona || campos_membresia || array['estado'] LOOP
    WITH opciones_fichas AS (
      SELECT r->>'id' AS ficha,r->>'nombre' AS nombre,
        CASE WHEN campo='estado' THEN r->'estado'
             WHEN campo=ANY(campos_persona) THEN r->'persona'->campo
             ELSE r->'detalle'->campo END AS valor
      FROM jsonb_array_elements(records) r
    ), normalizadas AS (
      SELECT ficha,nombre,CASE WHEN campo='correo' THEN to_jsonb(lower(btrim(valor#>>'{}')))
        WHEN campo='ci' THEN to_jsonb(btrim(valor#>>'{}')) ELSE valor END AS valor
      FROM opciones_fichas WHERE valor IS NOT NULL AND valor<>'null'::jsonb AND btrim(valor#>>'{}')<>''
        AND (campo<>'ci' OR btrim(valor#>>'{}') !~ '^[0[:space:].-]+$')
    ), unicas AS (
      SELECT DISTINCT ON (valor) ficha,nombre,valor FROM normalizadas
      ORDER BY valor,(ficha=p_destination::text) DESC,ficha
    )
    SELECT coalesce(jsonb_agg(jsonb_build_object('ficha',ficha,'nombre',nombre,'valor',valor) ORDER BY ficha),'[]'::jsonb)
    INTO opciones FROM unicas;

    IF campo='estado' AND opciones @> '[{"valor":"SIM"}]'::jsonb
       AND EXISTS (SELECT FROM jsonb_array_elements(opciones) o WHERE o->>'valor' IN ('DA','NC','RE')) THEN
      SELECT coalesce(jsonb_agg(o),'[]'::jsonb) INTO opciones FROM jsonb_array_elements(opciones) o
      WHERE o->>'valor'<>'SIM' OR jsonb_array_length(opciones)=1;
    END IF;
    elegido := NULL;
    IF jsonb_array_length(opciones)=1 THEN
      elegido := opciones->0->'valor';
    ELSIF jsonb_array_length(opciones)>1 THEN
      SELECT o->'valor' INTO elegido FROM jsonb_array_elements(opciones) o WHERE o->>'ficha'=p_choices->>campo;
    END IF;
    IF elegido IS NOT NULL THEN
      valores:=valores||jsonb_build_object(campo,elegido);
    END IF;
    IF jsonb_array_length(opciones)>0 THEN
      fields:=fields||jsonb_build_array(jsonb_build_object('campo',campo,'opciones',opciones,
        'conflicto',jsonb_array_length(opciones)>1,'valor',elegido));
    END IF;
  END LOOP;

  IF valores->>'ci' IS NOT NULL AND EXISTS (
    SELECT FROM public.persona p WHERE p.iglesia_id=iglesia AND p.id<>ALL(ids) AND p.fecha_eliminacion IS NULL
     AND regexp_replace(upper(p.ci),'[^A-Z0-9]','','g')=regexp_replace(upper(valores->>'ci'),'[^A-Z0-9]','','g')
  ) THEN
    bloqueos:=array_append(bloqueos,'El CI seleccionado figura en otra ficha activa.');
  END IF;

  IF valores->'bautizado' IS DISTINCT FROM 'true'::jsonb THEN
    faltantes:=array_append(faltantes,'Bautismo confirmado');
  END IF;
  IF public.fn_config_bool(iglesia,'MEMBRESIA_CI_OBLIGATORIO') AND valores->>'ci' IS NULL THEN
    faltantes:=array_append(faltantes,'CI');
  END IF;
  IF public.fn_config_bool(iglesia,'MEMBRESIA_FECHA_NACIMIENTO_OBLIGATORIO') AND valores->>'fecha_nacimiento' IS NULL THEN
    faltantes:=array_append(faltantes,'Fecha de nacimiento');
  END IF;
  IF NOT completas THEN
    faltantes:=array_append(faltantes,'Completar la membresía en Afirmación');
  END IF;
  completa:=cardinality(faltantes)=0;

  token:=md5(records::text || p_destination::text || p_choices::text || fields::text || to_jsonb(bloqueos)::text || to_jsonb(faltantes)::text);
  IF p_token IS NULL THEN
    RETURN jsonb_build_object('campos',fields,'bloqueos',to_jsonb(bloqueos),'token',token,
      'membresia_completa',completa,'faltantes',to_jsonb(faltantes));
  END IF;
  IF token IS DISTINCT FROM p_token THEN
    RAISE EXCEPTION USING ERRCODE='PT409', MESSAGE='Los datos cambiaron. Revisa la vista previa antes de guardar.';
  END IF;
  IF cardinality(bloqueos)>0 OR EXISTS(SELECT FROM jsonb_array_elements(fields) f
    WHERE (f->>'conflicto')::boolean AND f->'valor'='null'::jsonb) THEN
    RAISE EXCEPTION USING ERRCODE='PT409', MESSAGE='Resuelve los conflictos de la vista previa antes de unir.';
  END IF;

  SELECT p.* INTO cuenta_persona FROM public.persona p
  WHERE p.id=ANY(ids) AND p.usuario_id IS NOT NULL ORDER BY (p.id=p_destination) DESC,p.id LIMIT 1;
  cuenta:=cuenta_persona.usuario_id;
  SELECT cleandb_private.cleanup_snapshot(p) INTO STRICT base_before FROM public.persona p WHERE p.id=p_destination;

  FOREACH source IN ARRAY ids LOOP
    CONTINUE WHEN source=p_destination;
    PERFORM cleandb_private.merge_review_references(source,p_destination);
    link:=cleandb_private.cleanup_blocking_link(source,true);
    IF link IS NOT NULL THEN
      RAISE EXCEPTION USING ERRCODE='PT409', MESSAGE=format('Hay un vínculo que requiere revisión (%s).',link);
    END IF;
    UPDATE public.telefono_asignacion a SET persona_id=p_destination,
      es_principal=a.es_principal AND NOT EXISTS(SELECT FROM public.telefono_asignacion b
        WHERE b.persona_id=p_destination AND b.activo AND b.es_principal AND b.fecha_eliminacion IS NULL)
    WHERE a.persona_id=source;
    UPDATE public.direccion_asignacion a SET persona_id=p_destination,
      es_principal=a.es_principal AND NOT EXISTS(SELECT FROM public.direccion_asignacion b
        WHERE b.persona_id=p_destination AND b.activo AND b.es_principal AND b.fecha_eliminacion IS NULL)
    WHERE a.persona_id=source;
    UPDATE public.persona_estado SET fecha_fin=greatest(fecha_inicio,(now() AT TIME ZONE 'America/La_Paz')::date)
    WHERE persona_id=source AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
    UPDATE public.persona SET fecha_eliminacion=now(),eliminado_por=auth.uid(),usuario_id=NULL WHERE id=source;
    PERFORM cleandb_private.merge_memberships(source,p_destination);
    PERFORM cleandb_private.merge_attendance(source,p_destination);
    PERFORM cleandb_private.merge_evangelism(source,p_destination);
  END LOOP;

  IF valores ?| campos_membresia OR EXISTS(SELECT FROM public.persona_detalle WHERE persona_id=p_destination) THEN
    detalle:=jsonb_populate_record(NULL::public.persona_detalle,valores);
    INSERT INTO public.persona_detalle(persona_id,nacimiento_ciudad,estado_civil,grado_instruccion,ocupacion,
      bautizado,bautizado_en_nuestra_iglesia,fecha_bautizo,bautismo_anio,bautismo_mes,bautismo_dia,
      bautismo_precision_fecha,fecha_retiro,discipulado_nivel)
    VALUES(p_destination,detalle.nacimiento_ciudad,detalle.estado_civil,detalle.grado_instruccion,detalle.ocupacion,
      detalle.bautizado,detalle.bautizado_en_nuestra_iglesia,detalle.fecha_bautizo,detalle.bautismo_anio,
      detalle.bautismo_mes,detalle.bautismo_dia,detalle.bautismo_precision_fecha,detalle.fecha_retiro,detalle.discipulado_nivel)
    ON CONFLICT(persona_id) DO UPDATE SET nacimiento_ciudad=excluded.nacimiento_ciudad,
      estado_civil=excluded.estado_civil,grado_instruccion=excluded.grado_instruccion,ocupacion=excluded.ocupacion,
      bautizado=excluded.bautizado,bautizado_en_nuestra_iglesia=excluded.bautizado_en_nuestra_iglesia,
      fecha_bautizo=excluded.fecha_bautizo,bautismo_anio=excluded.bautismo_anio,bautismo_mes=excluded.bautismo_mes,
      bautismo_dia=excluded.bautismo_dia,bautismo_precision_fecha=excluded.bautismo_precision_fecha,
      fecha_retiro=excluded.fecha_retiro,discipulado_nivel=excluded.discipulado_nivel;
  END IF;

  UPDATE public.persona p SET primer_nombre=valores->>'primer_nombre',segundo_nombre=valores->>'segundo_nombre',
    primer_apellido=valores->>'primer_apellido',segundo_apellido=valores->>'segundo_apellido',
    sexo=(valores->>'sexo')::public.sexo_enum,ci=valores->>'ci',
    ci_no_recuerda=CASE WHEN valores->>'ci' IS NOT NULL THEN false ELSE p.ci_no_recuerda END,
    fecha_nacimiento=(valores->>'fecha_nacimiento')::date,correo=valores->>'correo',
    apellido_casada=valores->>'apellido_casada',usuario_id=cuenta,membresia_completada=completa,
    foto_perfil_path=coalesce(p.foto_perfil_path,cuenta_persona.foto_perfil_path),
    membresia_paso_actual=greatest(p.membresia_paso_actual,cuenta_persona.membresia_paso_actual),
    membresia_borrador=CASE WHEN coalesce(p.membresia_borrador,'{}'::jsonb)='{}'::jsonb
      THEN coalesce(cuenta_persona.membresia_borrador,p.membresia_borrador) ELSE p.membresia_borrador END
  WHERE p.id=p_destination;
  estado:=valores->>'estado';
  IF estado IS NOT NULL THEN
    PERFORM public.fn_transicionar_estado(p_destination,estado::varchar,(now() AT TIME ZONE 'America/La_Paz')::date,
      'Conciliación de fichas en Depuración',false);
  END IF;
  SELECT cleandb_private.cleanup_snapshot(p) INTO STRICT base_after FROM public.persona p WHERE p.id=p_destination;
  FOREACH source IN ARRAY ids LOOP
    CONTINUE WHEN source=p_destination;
    INSERT INTO cleandb_private.cleanup_history(iglesia_id,scope_id,actor_id,action,persona_id,destination_id,reason,before_data,after_data)
    VALUES(iglesia,p_scope,auth.uid(),'merge',source,p_destination,'Unión revisada en Depuración',
      jsonb_build_object('source',(SELECT r->'snapshot' FROM jsonb_array_elements(records) r WHERE r->>'id'=source::text),
        'destination',base_before),
      jsonb_build_object('destination',base_after,'conciliacion',valores));
  END LOOP;
  RETURN jsonb_build_object('unificadas',cardinality(ids)-1);
EXCEPTION WHEN unique_violation OR foreign_key_violation OR check_violation THEN
  RAISE EXCEPTION USING ERRCODE='PT409', MESSAGE='Hay vínculos incompatibles. No se guardó ningún cambio.';
END;
$$;

REVOKE ALL ON FUNCTION public.cleandb_revisar_union(uuid,jsonb,uuid,jsonb,text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_revisar_union(uuid,jsonb,uuid,jsonb,text,text) TO authenticated;

COMMIT;
