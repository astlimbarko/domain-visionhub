BEGIN;

-- Visibilidad de Accesos en Depuración:
--   * Superadmin ve todas las asignaciones (propias y de administradores delegados).
--   * Un administrador delegado solo ve las asignaciones que él mismo creó;
--     las creadas por un superadmin le quedan ocultas.

DROP POLICY IF EXISTS cleandb_read_assignments ON public.cleandb_access_assignments;
CREATE POLICY cleandb_read_assignments ON public.cleandb_access_assignments
FOR SELECT TO authenticated USING (
  cleandb_private.is_admin()
  OR (assigned_by = auth.uid() AND iglesia_id IN (SELECT cleandb_private.manageable_church_ids()))
);

DROP POLICY IF EXISTS cleandb_house_assignments_read ON public.cleandb_house_access_assignments;
CREATE POLICY cleandb_house_assignments_read ON public.cleandb_house_access_assignments
FOR SELECT TO authenticated USING (
  cleandb_private.is_admin()
  OR (assigned_by = auth.uid() AND cleandb_private.can_manage_access(iglesia_id))
);

CREATE OR REPLACE FUNCTION public.cleandb_access_revoke(p_assignment_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
declare
  church_id uuid;
  created_by uuid;
begin
  select a.iglesia_id, a.assigned_by into church_id, created_by
  from public.cleandb_access_assignments a where a.id = p_assignment_id;
  if church_id is null or not cleandb_private.can_manage_access(church_id)
     or (not cleandb_private.is_admin() and created_by is distinct from auth.uid()) then
    raise exception using errcode = '42501', message = 'Acceso administrativo requerido';
  end if;

  update public.cleandb_access_assignments
  set revoked_by = auth.uid(), revoked_at = now()
  where id = p_assignment_id and revoked_at is null;
end;
$$;

CREATE OR REPLACE FUNCTION public.cleandb_house_access_revoke(p_assignment_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
declare
  church uuid;
  created_by uuid;
begin
  select a.iglesia_id, a.assigned_by into church, created_by
  from public.cleandb_house_access_assignments a where a.id = p_assignment_id;
  if church is null or not cleandb_private.can_manage_access(church)
     or (not cleandb_private.is_admin() and created_by is distinct from auth.uid()) then
    raise exception using errcode = '42501', message = 'Acceso administrativo requerido para esta iglesia.';
  end if;

  update public.cleandb_house_access_assignments
  set revoked_by = auth.uid(), revoked_at = now()
  where id = p_assignment_id and revoked_at is null;
end;
$$;

CREATE OR REPLACE FUNCTION public.cleandb_access_grant(p_usuario_id uuid, p_iglesia_id uuid, p_red_id uuid DEFAULT NULL::uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
declare
  assignment_id uuid;
  created_by uuid;
begin
  if p_usuario_id=auth.uid() and not cleandb_private.is_admin() then
    raise exception using errcode='42501', message='Un administrador delegado solo puede asignar acceso a otras cuentas.';
  end if;
  if not cleandb_private.can_manage_access(p_iglesia_id) then
    raise exception using errcode = '42501', message = 'Acceso administrativo requerido';
  end if;

  if not exists (select 1 from auth.users u where u.id = p_usuario_id and u.email is not null
                    and (u.banned_until is null or u.banned_until <= now()))
     or not exists (select 1 from public.iglesia i where i.id = p_iglesia_id and i.activo and i.fecha_eliminacion is null) then
    raise exception using errcode = '22023', message = 'Cuenta o iglesia no disponible';
  end if;

  if p_red_id is not null and (
    not exists (select 1 from public.red r where r.id = p_red_id and r.iglesia_id = p_iglesia_id
                and r.activo and r.fecha_eliminacion is null)
    or not cleandb_private.network_cargo(p_usuario_id, p_iglesia_id, p_red_id)
  ) then
    raise exception using errcode = '22023', message = 'La cuenta necesita un cargo vigente de supervisor en esa red';
  end if;

  insert into public.cleandb_access_assignments as a (usuario_id, iglesia_id, red_id, assigned_by)
  values (p_usuario_id, p_iglesia_id, p_red_id, auth.uid())
  on conflict (usuario_id, iglesia_id, red_id) where revoked_at is null
  do nothing returning a.id into assignment_id;

  if assignment_id is null then
    select a.id, a.assigned_by into assignment_id, created_by from public.cleandb_access_assignments a
    where a.usuario_id = p_usuario_id and a.iglesia_id = p_iglesia_id
      and a.red_id is not distinct from p_red_id and a.revoked_at is null;
    if not cleandb_private.is_admin() and created_by is distinct from auth.uid() then
      raise exception using errcode = '42501', message = 'No se pudo guardar la asignación en este alcance.';
    end if;
  end if;
  return assignment_id;
end;
$$;

CREATE OR REPLACE FUNCTION public.cleandb_house_access_grant(p_usuario_id uuid, p_iglesia_id uuid, p_casa_de_paz_id uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
declare
  assigned uuid;
  created_by uuid;
begin
  if p_usuario_id=auth.uid() and not cleandb_private.is_admin() then
    raise exception using errcode='42501', message='Un administrador delegado solo puede asignar acceso a otras cuentas.';
  end if;
  if p_iglesia_id is null or not cleandb_private.can_manage_access(p_iglesia_id) then
    raise exception using errcode='42501', message='Acceso administrativo requerido para esta iglesia.';
  end if;
  if not exists (select from auth.users u where u.id=p_usuario_id and u.email is not null and (u.banned_until is null or u.banned_until<=now()))
    or not exists (
      select from public.casa_de_paz h join public.iglesia i on i.id=h.iglesia_id and i.activo and i.fecha_eliminacion is null
      where h.id=p_casa_de_paz_id and h.iglesia_id=p_iglesia_id and h.activo and h.fecha_eliminacion is null
    ) then raise exception using errcode='22023', message='La cuenta o la Casa de Paz no está disponible en la iglesia seleccionada.'; end if;
  insert into public.cleandb_house_access_assignments (usuario_id,iglesia_id,casa_de_paz_id,assigned_by)
  values(p_usuario_id,p_iglesia_id,p_casa_de_paz_id,auth.uid())
  on conflict (usuario_id,casa_de_paz_id) where revoked_at is null do nothing returning id into assigned;
  if assigned is null then
    select a.id, a.assigned_by into assigned, created_by from public.cleandb_house_access_assignments a
    where a.usuario_id=p_usuario_id and a.casa_de_paz_id=p_casa_de_paz_id and a.revoked_at is null;
    if not cleandb_private.is_admin() and created_by is distinct from auth.uid() then
      raise exception using errcode='42501', message='No se pudo guardar la asignación en este alcance.';
    end if;
  end if;
  return assigned;
end;
$$;

CREATE OR REPLACE FUNCTION public.cleandb_access_directory_v2(
  p_query text DEFAULT NULL::text,
  p_church uuid DEFAULT NULL::uuid,
  p_level text DEFAULT NULL::text,
  p_before_date timestamptz DEFAULT NULL::timestamptz,
  p_before_id uuid DEFAULT NULL::uuid
)
RETURNS TABLE(id uuid, email text, person_name text, iglesia_id uuid, iglesia_nombre text, red_id uuid, red_nombre text, casa_de_paz_id uuid, casa_de_paz_nombre text, assigned_at timestamptz, access_state text, has_more boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  with assignments as (
    select a.id,a.usuario_id,a.iglesia_id,a.red_id,null::uuid as casa_de_paz_id,a.assigned_at,a.assigned_by
    from public.cleandb_access_assignments a where a.revoked_at is null
    union all
    select a.id,a.usuario_id,a.iglesia_id,null::uuid,a.casa_de_paz_id,a.assigned_at,a.assigned_by
    from public.cleandb_house_access_assignments a where a.revoked_at is null
  ), candidates as materialized (
    select a.id, u.id as user_id, u.email::text as email, person.name as person_name,
      a.iglesia_id, coalesce(nullif(i.nombre, ''), i.sufijo)::text as iglesia_nombre,
      a.red_id, r.nombre::text as red_nombre, a.casa_de_paz_id,
      coalesce(nullif(h.nombre,''),'Casa de Paz ' || upper(right(h.id::text,5)))::text as casa_de_paz_nombre,
      (h.activo and h.fecha_eliminacion is null) is true as house_active, a.assigned_at,
      (u.banned_until > now()) is true as banned,
      i.activo and i.fecha_eliminacion is null as church_active,
      (r.activo and r.fecha_eliminacion is null) is true as network_active
    from assignments a
    join auth.users u on u.id = a.usuario_id
    join public.iglesia i on i.id = a.iglesia_id
    left join public.red r on r.id = a.red_id and r.iglesia_id = a.iglesia_id
    left join public.casa_de_paz h on h.id=a.casa_de_paz_id and h.iglesia_id=a.iglesia_id
    left join lateral (
      select public.fn_nombre_completo(p) as name from public.persona p
      where p.usuario_id = a.usuario_id and p.iglesia_id = a.iglesia_id and p.fecha_eliminacion is null
      order by p.id limit 1
    ) person on true
    where (cleandb_private.is_admin() or a.assigned_by = auth.uid())
      and cleandb_private.can_manage_access(a.iglesia_id)
      and (p_church is null or p_church = a.iglesia_id)
      and (p_level is null or (p_level = 'church' and a.red_id is null and a.casa_de_paz_id is null) or (p_level = 'network' and a.red_id is not null) or (p_level = 'house' and a.casa_de_paz_id is not null))
      and (p_before_id is null or (a.assigned_at, a.id) < (p_before_date, p_before_id))
      and (nullif(btrim(p_query), '') is null
        or strpos(lower(coalesce(u.email, '')), lower(btrim(p_query))) > 0
        or strpos(public.fn_normalizar_texto_similitud(person.name), public.fn_normalizar_texto_similitud(p_query)) > 0)
    order by a.assigned_at desc, a.id desc limit 26
  ), batch as (
    select * from candidates c order by c.assigned_at desc, c.id desc limit 25
  )
  select b.id, b.email, b.person_name, b.iglesia_id, b.iglesia_nombre, b.red_id, b.red_nombre, b.casa_de_paz_id, b.casa_de_paz_nombre, b.assigned_at,
    case
      when b.banned then 'blocked'
      when exists (select from public.usuario_rol r where r.usuario_id = b.user_id and r.rol::text = 'SUPER_ADMIN'
        and r.fecha_eliminacion is null) then 'global'
      when not b.church_active then 'church_inactive'
      when (b.red_id is not null or b.casa_de_paz_id is not null) and exists (
        select 1 from public.cleandb_access_assignments wide
        where wide.usuario_id = b.user_id and wide.iglesia_id = b.iglesia_id
          and wide.red_id is null and wide.revoked_at is null
      ) then 'church_via_assignment'
      when b.casa_de_paz_id is not null and not b.house_active then 'house_inactive'
      when b.red_id is not null and not b.network_active then 'network_inactive'
      when b.red_id is not null and not cleandb_private.network_cargo(b.user_id, b.iglesia_id, b.red_id) then 'role_inactive'
      else 'active'
    end,
    (select count(*) > 25 from candidates)
  from batch b order by b.assigned_at desc, b.id desc;
$$;

REVOKE ALL ON FUNCTION public.cleandb_access_directory_v2(text,uuid,text,timestamptz,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_access_directory_v2(text,uuid,text,timestamptz,uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.cleandb_access_revoke(uuid), public.cleandb_house_access_revoke(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_access_revoke(uuid), public.cleandb_house_access_revoke(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.cleandb_access_grant(uuid,uuid,uuid), public.cleandb_house_access_grant(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_access_grant(uuid,uuid,uuid), public.cleandb_house_access_grant(uuid,uuid,uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
