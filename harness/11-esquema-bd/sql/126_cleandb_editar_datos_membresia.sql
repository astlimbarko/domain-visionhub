BEGIN;

CREATE OR REPLACE FUNCTION public.cleandb_detalle_ficha(p_scope uuid, p_person uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT jsonb_build_object(
    'membresia_completada', coalesce(p.membresia_completada, false),
    'bautizado', d.bautizado,
    'lugar_nacimiento', d.nacimiento_ciudad,
    'estado_civil', d.estado_civil,
    'ocupacion', d.ocupacion,
    'grado_instruccion', d.grado_instruccion,
    'version_detalle', coalesce(d.fecha_actualizacion,d.fecha_creacion)::text,
    'celular', (
      SELECT t.numero
      FROM public.telefono_asignacion a
      JOIN public.telefono t ON t.id=a.telefono_id AND t.iglesia_id=s.iglesia_id
        AND t.fecha_eliminacion IS NULL
      WHERE a.persona_id=p.id AND a.iglesia_id=s.iglesia_id
        AND a.activo AND a.fecha_eliminacion IS NULL AND btrim(t.numero)<>''
      ORDER BY a.es_principal DESC, a.fecha_creacion DESC, a.id
      LIMIT 1
    ),
    'roles', coalesce((
      SELECT jsonb_agg(roles.codigo ORDER BY roles.codigo)
      FROM (
        SELECT ur.rol::text AS codigo
        FROM public.usuario_rol ur
        WHERE ur.usuario_id=p.usuario_id AND ur.iglesia_id=s.iglesia_id
          AND ur.fecha_eliminacion IS NULL
        UNION
        SELECT c.codigo::text
        FROM public.red_cargo rc
        JOIN public.cargo c ON c.id=rc.cargo_id AND c.activo AND c.fecha_eliminacion IS NULL
        WHERE rc.persona_id=p.id AND rc.iglesia_id=s.iglesia_id
          AND s.casa_de_paz_id IS NULL AND (s.red_id IS NULL OR s.red_id=rc.red_id)
          AND rc.fecha_inicio<=current_date AND rc.fecha_fin IS NULL AND rc.fecha_eliminacion IS NULL
        UNION
        SELECT c.codigo::text
        FROM public.casa_de_paz_cargo cc
        JOIN public.cargo c ON c.id=cc.cargo_id AND c.activo AND c.fecha_eliminacion IS NULL
        WHERE cc.persona_id=p.id AND cc.iglesia_id=s.iglesia_id
          AND (s.casa_de_paz_id IS NULL OR s.casa_de_paz_id=cc.casa_de_paz_id)
          AND (s.red_id IS NULL OR EXISTS (
            SELECT FROM public.casa_de_paz_red cr
            WHERE cr.iglesia_id=s.iglesia_id AND cr.casa_de_paz_id=cc.casa_de_paz_id
              AND cr.red_id=s.red_id AND cr.fecha_inicio<=current_date
              AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
          ))
          AND cc.fecha_inicio<=current_date AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
      ) roles
    ), '[]'::jsonb)
  )
  FROM cleandb_private.operational_scopes() s
  JOIN public.persona p ON p.id=p_person AND p.iglesia_id=s.iglesia_id
    AND p.fecha_eliminacion IS NULL
  LEFT JOIN public.persona_detalle d ON d.persona_id=p.id AND d.fecha_eliminacion IS NULL
  WHERE auth.uid() IS NOT NULL AND s.id=p_scope
    AND cleandb_private.people_in_operational_scope(s.iglesia_id, ARRAY[p.id], p_scope)
    AND NOT EXISTS (
      SELECT FROM public.evangelismo e
      JOIN public.tipo_evangelismo t ON t.id=e.tipo_evangelismo_id
      WHERE e.persona_id=p.id AND e.fecha_eliminacion IS NULL AND t.codigo='SEMILLA'
    );
$$;

REVOKE ALL ON FUNCTION public.cleandb_detalle_ficha(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_detalle_ficha(uuid,uuid) TO authenticated;


CREATE OR REPLACE FUNCTION public.cleandb_cleanup_apply(p_scope uuid, p_action text, p_targets jsonb, p_changes jsonb, p_reason text, p_evidence text DEFAULT NULL::text)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  scope_row record;
  item record;
  person_row public.persona%rowtype;
  destination public.persona%rowtype;
  before_data jsonb;
  destination_before jsonb;
  after_data jsonb;
  target_count integer;
  person_ids uuid[];
  destination_id uuid;
  ci_value text;
  destination_ci text;
  birth_value date;
  celular text;
  detalle public.persona_detalle%rowtype;
  cambia_membresia boolean := p_changes ?| array['lugar_nacimiento','estado_civil','grado_instruccion','ocupacion'];
  state_code text := p_changes->>'state';
  reason text := btrim(coalesce(p_reason, ''));
  evidence text := nullif(btrim(p_evidence), '');
  blocking_link text;
begin
  if p_action is null or p_action not in ('edit', 'state', 'archive', 'merge')
    or jsonb_typeof(p_targets) is distinct from 'array' or jsonb_typeof(p_changes) is distinct from 'object'
    or length(reason) not between 1 and 200 or coalesce(length(evidence), 0) > 200 then
    raise exception using errcode = '22023', message = 'Indica una acción válida y un motivo de hasta 200 caracteres.';
  end if;
  target_count := jsonb_array_length(p_targets);
  if target_count not between 1 and 50 or (p_action in ('edit', 'merge') and target_count <> 1) then
    raise exception using errcode = '22023', message = 'La selección no es válida para esta acción.';
  end if;

  select * into scope_row from cleandb_private.operational_scopes() s where s.id = p_scope;
  if not found or ((scope_row.red_id is not null or scope_row.casa_de_paz_id is not null) and p_action in ('archive', 'merge')) then
    raise exception using errcode = '42501', message = 'La acción requiere un alcance autorizado.';
  end if;

  select array_agg(distinct t.id) into person_ids from jsonb_to_recordset(p_targets) as t(id uuid);
  if cardinality(person_ids) <> target_count or array_position(person_ids, null) is not null then
    raise exception using errcode = '22023', message = 'Selecciona fichas distintas.';
  end if;
  if p_action = 'merge' then
    destination_id := (p_changes->>'destination')::uuid;
    if destination_id is null or destination_id = any(person_ids) then
      raise exception using errcode = '22023', message = 'Elige una ficha distinta para conservar.';
    end if;
    person_ids := array_append(person_ids, destination_id);
  end if;

  if not cleandb_private.people_in_operational_scope(scope_row.iglesia_id, person_ids, p_scope) then
    raise exception using errcode = '42501', message = 'Una ficha está fuera del alcance vigente.';
  end if;

  -- Use the same CI serialization as the existing identity correction workflow.
  if p_action = 'merge' or (p_action = 'edit' and p_changes ? 'ci') then
    lock table public.persona in share row exclusive mode;
  end if;
  perform 1 from public.persona p where p.id = any(person_ids) order by p.id for update;
  perform 1 from public.persona_estado pe where pe.persona_id = any(person_ids)
    and pe.fecha_fin is null and pe.fecha_eliminacion is null order by pe.persona_id for update;
  if not cleandb_private.people_in_operational_scope(scope_row.iglesia_id, person_ids, p_scope) then
    raise exception using errcode = '42501', message = 'Una ficha está fuera del alcance vigente.';
  end if;

  if p_action = 'state' and not exists (
    select 1 from public.estado e where e.sigla = state_code and e.activo and e.fecha_eliminacion is null
  ) then raise exception using errcode = '22023', message = 'Selecciona un estado SSVA activo.'; end if;

  for item in select * from jsonb_to_recordset(p_targets) as t(id uuid, version text, state_version uuid)
  loop
    select * into strict person_row from public.persona where id = item.id;
    before_data := cleandb_private.cleanup_snapshot(person_row);
    if (before_data->>'version') is distinct from item.version
      or (before_data->>'state_version')::uuid is distinct from item.state_version then
      raise exception using errcode = 'PT409', message = 'Una ficha cambió mientras la revisabas. Actualiza y vuelve a comparar.';
    end if;

    if p_action = 'edit' then
      if p_changes - array['first_name','middle_name','surname','second_surname','ci','birth','email','phone','lugar_nacimiento','estado_civil','grado_instruccion','ocupacion','version_detalle'] <> '{}'::jsonb
        or p_changes = '{}'::jsonb then
        raise exception using errcode = '22023', message = 'Selecciona campos de identidad válidos.';
      end if;
      if p_changes ?| array['ci', 'birth'] and ((scope_row.red_id is not null or scope_row.casa_de_paz_id is not null) or evidence is null) then
        raise exception using errcode = '42501', message = 'Editar CI o nacimiento requiere alcance de iglesia y una referencia de respaldo.';
      end if;
      if p_changes ? 'ci' then
        ci_value := cleandb_private.identity_input('ci', nullif(btrim(p_changes->>'ci'), ''));
        if ci_value is not null and exists (
          select 1 from public.persona p where p.id <> item.id and p.iglesia_id = scope_row.iglesia_id
            and p.fecha_eliminacion is null
            and regexp_replace(upper(p.ci), '[^A-Z0-9]', '', 'g') = regexp_replace(upper(ci_value), '[^A-Z0-9]', '', 'g')
        ) then raise exception using errcode = 'PT409', message = 'El documento ya coincide con otra ficha activa.'; end if;
      end if;
      if p_changes ? 'birth' then
        birth_value := cleandb_private.identity_input('fecha_nacimiento', nullif(btrim(p_changes->>'birth'), ''))::date;
      end if;
      if (p_changes ? 'first_name' and nullif(btrim(p_changes->>'first_name'), '') is null)
        or (p_changes ? 'surname' and nullif(btrim(p_changes->>'surname'), '') is null)
        or (p_changes ? 'email' and nullif(btrim(p_changes->>'email'), '') is not null
          and btrim(p_changes->>'email') !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$') then
        raise exception using errcode = '22023', message = 'Verifica el nombre, apellido y formato del correo.';
      end if;
      if cambia_membresia then
        select * into detalle from public.persona_detalle d where d.persona_id=item.id for update;
        if detalle.fecha_eliminacion is not null
          or not (p_changes ? 'version_detalle')
          or coalesce(detalle.fecha_actualizacion, detalle.fecha_creacion)::text is distinct from p_changes->>'version_detalle' then
          raise exception using errcode='PT409', message='Los datos de membresía cambiaron. Vuelve a abrir la ficha.';
        end if;
        if length(btrim(p_changes->>'lugar_nacimiento'))>100 or length(btrim(p_changes->>'ocupacion'))>150 then
          raise exception using errcode='22023', message='Revisa el largo del lugar de nacimiento y la ocupación.';
        end if;
        before_data := before_data || jsonb_build_object('membresia', jsonb_build_object(
          'lugar_nacimiento',detalle.nacimiento_ciudad,'estado_civil',detalle.estado_civil,
          'grado_instruccion',detalle.grado_instruccion,'ocupacion',detalle.ocupacion));
        insert into public.persona_detalle(persona_id,nacimiento_ciudad,estado_civil,grado_instruccion,ocupacion)
        values(item.id,
          case when p_changes ? 'lugar_nacimiento' then nullif(btrim(p_changes->>'lugar_nacimiento'),'') else detalle.nacimiento_ciudad end,
          case when p_changes ? 'estado_civil' then nullif(btrim(p_changes->>'estado_civil'),'')::public.estado_civil_enum else detalle.estado_civil end,
          case when p_changes ? 'grado_instruccion' then nullif(btrim(p_changes->>'grado_instruccion'),'')::public.grado_instruccion_enum else detalle.grado_instruccion end,
          case when p_changes ? 'ocupacion' then nullif(btrim(p_changes->>'ocupacion'),'') else detalle.ocupacion end)
        on conflict(persona_id) do update set nacimiento_ciudad=excluded.nacimiento_ciudad,
          estado_civil=excluded.estado_civil, grado_instruccion=excluded.grado_instruccion, ocupacion=excluded.ocupacion
        returning * into detalle;
      elsif p_changes ? 'version_detalle' then
        raise exception using errcode='22023', message='Indica al menos un dato de membresía para actualizar.';
      end if;
      if p_changes ? 'phone' then
        celular := btrim(p_changes->>'phone');
        if celular is null or length(celular)>25 or celular !~ '^\+?[0-9][0-9 ().-]*$' then
          raise exception using errcode = '22023', message = 'Ingresa un celular válido.';
        end if;
        celular := regexp_replace(celular, '[^0-9]', '', 'g');
        if celular ~ '^[67][0-9]{7}$' then
          celular := '591' || celular;
        else
          celular := regexp_replace(celular, '^00', '');
        end if;
        if celular !~ '^[1-9][0-9]{8,14}$' then
          raise exception using errcode = '22023', message = 'Ingresa un celular válido con su código de país.';
        end if;
        if exists (
          select from public.telefono_asignacion a
          join public.telefono t on t.id=a.telefono_id and t.fecha_eliminacion is null
          where a.persona_id=item.id and a.activo and a.fecha_eliminacion is null
            and btrim(t.numero)<>''
        ) then
          raise exception using errcode = 'PT409', message = 'La ficha ya tiene un teléfono registrado.';
        end if;
        perform public.fn_guardar_telefono_membresia(item.id, scope_row.iglesia_id, '+' || celular);
      end if;
      update public.persona p set
        primer_nombre = case when p_changes ? 'first_name' then btrim(p_changes->>'first_name') else p.primer_nombre end,
        segundo_nombre = case when p_changes ? 'middle_name' then nullif(btrim(p_changes->>'middle_name'), '') else p.segundo_nombre end,
        primer_apellido = case when p_changes ? 'surname' then btrim(p_changes->>'surname') else p.primer_apellido end,
        segundo_apellido = case when p_changes ? 'second_surname' then nullif(btrim(p_changes->>'second_surname'), '') else p.segundo_apellido end,
        ci = case when p_changes ? 'ci' then ci_value else p.ci end,
        ci_no_recuerda = case when p_changes ? 'ci' and ci_value is not null then false else p.ci_no_recuerda end,
        fecha_nacimiento = case when p_changes ? 'birth' then birth_value else p.fecha_nacimiento end,
        correo = case when p_changes ? 'email' then nullif(lower(btrim(p_changes->>'email')), '') else p.correo end
      where p.id = item.id returning * into person_row;
    elsif p_action = 'state' then
      if (before_data->>'state') is not distinct from state_code then
        raise exception using errcode = '22023', message = 'Una ficha seleccionada ya tiene ese estado.';
      end if;
      perform public.fn_transicionar_estado(item.id, state_code::varchar,
        (now() at time zone 'America/La_Paz')::date, reason::varchar, false);
    else
      if p_action = 'merge' then
        -- Conciliar cuenta/formulario por defecto: prevalece la ficha seleccionada.
        select * into strict destination from public.persona where id = destination_id;
        if person_row.usuario_id is not null and destination.usuario_id is not null and person_row.usuario_id <> destination.usuario_id then
          raise exception using errcode = 'PT409', message = 'Ambas fichas tienen cuenta de acceso. Conserva la ficha con la cuenta correcta.';
        end if;
      else
        if person_row.usuario_id is not null or person_row.membresia_completada
          or coalesce(person_row.membresia_paso_actual, 0) > 1
          or coalesce(person_row.membresia_borrador, '{}'::jsonb) <> '{}'::jsonb
          or person_row.foto_perfil_path is not null then
          raise exception using errcode = 'PT409', message = 'La ficha tiene una cuenta, un formulario o relaciones que necesitan conciliación antes de retirarla.';
        end if;
      end if;

      if p_action = 'merge' then
        select * into strict destination from public.persona where id = destination_id;
        destination_before := cleandb_private.cleanup_snapshot(destination);
        if (destination_before->>'version') is distinct from (p_changes->>'destination_version')
          or (destination_before->>'state_version') is distinct from (p_changes->>'destination_state_version') then
          raise exception using errcode = 'PT409', message = 'La ficha que quieres conservar cambió. Vuelve a comparar.';
        end if;
        ci_value := nullif(btrim(person_row.ci), '');
        if ci_value ~ '^[0[:space:].-]+$' then ci_value := null; end if;
        destination_ci := nullif(btrim(destination.ci), '');
        if destination_ci ~ '^[0[:space:].-]+$' then destination_ci := null; end if;
        if (ci_value is not null and destination_ci is not null
              and regexp_replace(upper(ci_value), '[^A-Z0-9]', '', 'g') <> regexp_replace(upper(destination_ci), '[^A-Z0-9]', '', 'g'))
          or (person_row.fecha_nacimiento is not null and destination.fecha_nacimiento is not null and person_row.fecha_nacimiento <> destination.fecha_nacimiento)
          or (person_row.correo is not null and destination.correo is not null and lower(person_row.correo) <> lower(destination.correo))
          or person_row.sexo is distinct from destination.sexo
          or (person_row.apellido_casada is not null and person_row.apellido_casada is distinct from destination.apellido_casada) then
          raise exception using errcode = 'PT409', message = 'Las fichas tienen datos de identidad incompatibles. Corrige las diferencias antes de unir.';
        end if;
        if destination_ci is null and ci_value is not null and exists (
          select 1 from public.persona p where p.id <> all(person_ids) and p.iglesia_id = scope_row.iglesia_id
            and p.fecha_eliminacion is null and regexp_replace(upper(p.ci), '[^A-Z0-9]', '', 'g') = regexp_replace(upper(ci_value), '[^A-Z0-9]', '', 'g')
        ) then raise exception using errcode = 'PT409', message = 'Hay una tercera ficha activa con el mismo documento.'; end if;
        update public.persona_detalle set persona_id = destination_id where persona_id = item.id;
        update public.telefono_asignacion set persona_id = destination_id where persona_id = item.id;
        update public.direccion_asignacion set persona_id = destination_id where persona_id = item.id;
        perform cleandb_private.merge_person_references(item.id, destination_id);
      end if;

      blocking_link := cleandb_private.cleanup_blocking_link(item.id, p_action = 'merge');
      if blocking_link is not null then
        raise exception using errcode = 'PT409', message = format('La ficha tiene relaciones que no se pudieron conciliar automáticamente (%s).', blocking_link);
      end if;

      update public.persona_estado set fecha_fin = greatest(fecha_inicio, (now() at time zone 'America/La_Paz')::date)
      where persona_id = item.id and iglesia_id = scope_row.iglesia_id and fecha_fin is null and fecha_eliminacion is null;

      update public.persona set fecha_eliminacion = now(), eliminado_por = auth.uid()
      where id = item.id returning * into person_row;

      if p_action = 'merge' then
        -- Evitar conflicto de unicidad al mover cuenta a la ficha seleccionada.
        if person_row.usuario_id is not null and destination.usuario_id is null then
          update public.persona set usuario_id = null where id = item.id;
        end if;
        update public.persona p set
          ci = coalesce(destination_ci, ci_value, p.ci),
          ci_no_recuerda = case when coalesce(destination_ci, ci_value) is not null then false else p.ci_no_recuerda end,
          fecha_nacimiento = coalesce(p.fecha_nacimiento, person_row.fecha_nacimiento),
          correo = coalesce(p.correo, person_row.correo),
          usuario_id = coalesce(p.usuario_id, person_row.usuario_id),
          membresia_completada = p.membresia_completada,
          membresia_paso_actual = case when coalesce(p.membresia_paso_actual,0) >= coalesce(person_row.membresia_paso_actual,0) then p.membresia_paso_actual else person_row.membresia_paso_actual end,
          membresia_borrador = case when coalesce(p.membresia_borrador,'{}'::jsonb) <> '{}'::jsonb then p.membresia_borrador else person_row.membresia_borrador end,
          foto_perfil_path = coalesce(p.foto_perfil_path, person_row.foto_perfil_path)
        where p.id = destination_id returning * into destination;
        perform cleandb_private.merge_memberships(item.id, destination_id);
        perform cleandb_private.merge_attendance(item.id, destination_id);
        perform cleandb_private.merge_evangelism(item.id, destination_id);
        before_data := jsonb_build_object('source', before_data, 'destination', destination_before);
      end if;
    end if;

    after_data := cleandb_private.cleanup_snapshot(person_row);
    if p_action = 'edit' and cambia_membresia then
      after_data := after_data || jsonb_build_object('membresia', jsonb_build_object(
        'lugar_nacimiento',detalle.nacimiento_ciudad,'estado_civil',detalle.estado_civil,
        'grado_instruccion',detalle.grado_instruccion,'ocupacion',detalle.ocupacion));
    end if;
    if p_action = 'edit' and p_changes ? 'phone' then
      after_data := after_data || jsonb_build_object('telefono_agregado', true);
    end if;
    if p_action = 'merge' then
      after_data := jsonb_build_object('source', after_data, 'destination', cleandb_private.cleanup_snapshot(destination));
    end if;
    insert into cleandb_private.cleanup_history(iglesia_id, scope_id, actor_id, action, persona_id, destination_id, reason, evidence, before_data, after_data)
    values(scope_row.iglesia_id, p_scope, auth.uid(), p_action, item.id, destination_id, reason, evidence, before_data, after_data);
  end loop;
  return target_count;
exception when unique_violation then
  raise exception using errcode = 'PT409', message = 'Hay un conflicto de datos o relaciones únicas. Ningún cambio de esta operación fue guardado.';
end;
$function$;

COMMIT;
