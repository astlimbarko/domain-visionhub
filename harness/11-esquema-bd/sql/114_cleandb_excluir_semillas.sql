-- Aplicar después de instalar el esquema de CleanDB hasta 20261219480000.
-- Excluye de los listados y de las sugerencias las fichas de conteo Semilla.
-- La regla coincide con fn_buscar_personas(p_excluir_semillas => true).

begin;

create or replace function cleandb_private.es_registro_semilla(p_persona uuid)
returns boolean
language sql stable set search_path = ''
as $$
  select exists (
    select 1
    from public.evangelismo ev
    join public.tipo_evangelismo te on te.id = ev.tipo_evangelismo_id
    where ev.persona_id = p_persona
      and te.codigo = 'SEMILLA'
      and ev.fecha_eliminacion is null
  );
$$;

revoke all on function cleandb_private.es_registro_semilla(uuid)
from public, anon, authenticated;


create or replace function public.cleandb_cleanup_list(
  p_scope uuid, p_query text default '', p_state text default null,
  p_offset integer default 0, p_person uuid default null
)
returns table (person jsonb, total bigint)
language sql stable security definer set search_path = '' as $$
  with filtered as (
    select p as person, public.fn_nombre_completo(p) as name
    from cleandb_private.operational_scopes() s
    join public.persona p on p.iglesia_id = s.iglesia_id and p.fecha_eliminacion is null
    where s.id = p_scope
      and not cleandb_private.es_registro_semilla(p.id)
      and (p_person is null or p.id = p_person)
      and (case when s.casa_de_paz_id is not null then cleandb_private.person_in_house(s.iglesia_id,s.casa_de_paz_id,p.id)
        when s.red_id is not null then cleandb_private.people_in_scope(s.iglesia_id,array[p.id],p_scope) else true end)
      and (coalesce(btrim(p_query), '') = ''
        or public.fn_nombre_completo(p) ilike '%' || btrim(p_query) || '%'
        or p.ci ilike '%' || btrim(p_query) || '%')
      and (p_state is null or exists (
        select 1 from public.persona_estado pe join public.estado e on e.id = pe.estado_id
        where pe.persona_id = p.id and pe.iglesia_id = p.iglesia_id
          and pe.fecha_fin is null and pe.fecha_eliminacion is null and e.sigla = p_state
      ))
  )
  select cleandb_private.cleanup_snapshot(f.person), count(*) over ()
  from filtered f order by f.name, (f.person).id
  limit 25 offset greatest(coalesce(p_offset, 0), 0);
$$;

create or replace function public.cleandb_cleanup_page_v2(
  p_scope uuid, p_query text default '', p_state text default null,
  p_after_surname varchar default null, p_after_name varchar default null, p_after_id uuid default null,
  p_red uuid default null, p_leader uuid default null, p_house uuid default null
)
returns table (person jsonb, has_more boolean)
language sql stable security definer set search_path = '' as $$
  with candidates as materialized (
    select page.*
    from cleandb_private.operational_scopes() s
    cross join lateral (
      select p as person, p.primer_apellido as surname, p.primer_nombre as first_name, p.id
      from public.persona p
      where p.iglesia_id = s.iglesia_id and p.fecha_eliminacion is null
        and not cleandb_private.es_registro_semilla(p.id)
        and (p_after_id is null or (p.primer_apellido, p.primer_nombre, p.id) > (p_after_surname, p_after_name, p_after_id))
        and (case when s.casa_de_paz_id is not null then cleandb_private.person_in_house(s.iglesia_id,s.casa_de_paz_id,p.id)
        when s.red_id is not null then cleandb_private.people_in_scope(s.iglesia_id,array[p.id],p_scope) else true end)
        and (coalesce(btrim(p_query), '') = ''
          or public.fn_nombre_completo(p) ilike '%' || btrim(p_query) || '%'
          or p.ci ilike '%' || btrim(p_query) || '%')
        and (p_state is null or exists (
          select 1 from public.persona_estado pe join public.estado e on e.id = pe.estado_id
          where pe.persona_id = p.id and pe.iglesia_id = p.iglesia_id
            and pe.fecha_fin is null and pe.fecha_eliminacion is null and e.sigla = p_state
        ))
        and (p_house is null or cleandb_private.person_in_house(s.iglesia_id,p_house,p.id))
        and (p_leader is null or exists (
          select 1
          from public.casa_de_paz_membresia m
          join public.casa_de_paz_cargo cdp on cdp.casa_de_paz_id = m.casa_de_paz_id and cdp.iglesia_id = s.iglesia_id
          join public.cargo cg on cg.id = cdp.cargo_id and cg.codigo = 'LIDER_CDP' and cg.activo and cg.fecha_eliminacion is null
          where m.persona_id = p.id and m.iglesia_id = s.iglesia_id
            and m.es_principal and m.fecha_inicio <= current_date and m.fecha_fin is null and m.fecha_eliminacion is null
            and cdp.persona_id = p_leader and cdp.fecha_eliminacion is null and cdp.fecha_inicio <= current_date and cdp.fecha_fin is null
        ))
        and (p_leader is not null or p_red is null or exists (
          select 1
          from public.casa_de_paz_membresia m
          join public.casa_de_paz_red nr on nr.casa_de_paz_id = m.casa_de_paz_id
          join public.casa_de_paz h on h.id = m.casa_de_paz_id
          where m.persona_id = p.id and m.iglesia_id = s.iglesia_id and nr.iglesia_id = s.iglesia_id
            and h.iglesia_id = s.iglesia_id and h.activo and h.fecha_eliminacion is null
            and m.es_principal and m.fecha_inicio <= current_date and m.fecha_fin is null and m.fecha_eliminacion is null
            and nr.red_id = p_red and nr.fecha_inicio <= current_date and nr.fecha_fin is null and nr.fecha_eliminacion is null
        ))
      order by p.primer_apellido, p.primer_nombre, p.id
      limit 26
    ) page
    where s.id = p_scope
    order by page.surname, page.first_name, page.id
    limit 26
  ), batch as (
    select c.* from candidates c order by c.surname, c.first_name, c.id limit 25
  )
  select cleandb_private.cleanup_snapshot(b.person), (select count(*) > 25 from candidates)
  from batch b
  order by b.surname, b.first_name, b.id;
$$;

create or replace function public.cleandb_ssva_da_page(
  p_scope uuid, p_query text default '', p_state text default null,
  p_after_surname varchar default null, p_after_name varchar default null, p_after_id uuid default null
)
returns table (person jsonb, has_more boolean)
language sql stable security definer set search_path = '' as $$
  with candidates as materialized (
    select p as person, p.id, p.primer_apellido as surname, p.primer_nombre as first_name, roles.roles
    from cleandb_private.operational_scopes() s
    cross join lateral cleandb_private.ssva_da_roles(s.iglesia_id) roles
    join public.persona p on p.id = roles.persona_id and p.iglesia_id = s.iglesia_id
    left join public.persona_estado pe on pe.persona_id = p.id and pe.iglesia_id = s.iglesia_id
      and pe.fecha_fin is null and pe.fecha_eliminacion is null
    left join public.estado e on e.id = pe.estado_id
    where s.id = p_scope
      and not cleandb_private.es_registro_semilla(p.id)
      and (case when s.casa_de_paz_id is not null then cleandb_private.person_in_house(s.iglesia_id,s.casa_de_paz_id,p.id)
        when s.red_id is not null then cleandb_private.people_in_scope(s.iglesia_id,array[p.id],p_scope) else true end)
      and e.sigla is distinct from 'DA'
      and (p_after_id is null or (p.primer_apellido, p.primer_nombre, p.id) > (p_after_surname, p_after_name, p_after_id))
      and (p_state is null or e.sigla = p_state)
      and (coalesce(btrim(p_query), '') = '' or public.fn_nombre_completo(p) ilike '%' || btrim(p_query) || '%'
        or p.ci ilike '%' || btrim(p_query) || '%')
    order by p.primer_apellido, p.primer_nombre, p.id
    limit 26
  )
  select cleandb_private.cleanup_snapshot(c.person) || jsonb_build_object('da_roles', c.roles),
    (select count(*) > 25 from candidates)
  from candidates c order by c.surname, c.first_name, c.id limit 25;
$$;

create or replace function cleandb_private.duplicate_exact_groups(p_scope uuid, p_key text)
returns table (name_key text, display_name text, person_ids uuid[])
language sql stable security definer set search_path = '' as $$
  with scope as materialized (
    select s.iglesia_id, s.red_id, s.casa_de_paz_id from cleandb_private.operational_scopes() s where s.id = p_scope
  ), visible_network as materialized (
    select distinct m.persona_id
    from scope s
    join public.casa_de_paz_red nr on nr.red_id = s.red_id and nr.iglesia_id = s.iglesia_id
      and nr.fecha_inicio <= current_date and nr.fecha_fin is null and nr.fecha_eliminacion is null
    join public.casa_de_paz h on h.id = nr.casa_de_paz_id and h.iglesia_id = s.iglesia_id
      and h.activo and h.fecha_eliminacion is null
    join public.casa_de_paz_membresia m on m.casa_de_paz_id = h.id and m.iglesia_id = s.iglesia_id
      and m.es_principal and m.fecha_inicio <= current_date and m.fecha_fin is null and m.fecha_eliminacion is null
    union
    select m.persona_id from scope s join public.casa_de_paz_membresia m
      on m.casa_de_paz_id=s.casa_de_paz_id and m.iglesia_id=s.iglesia_id
    where m.es_principal and m.fecha_inicio<=current_date and m.fecha_fin is null and m.fecha_eliminacion is null
  ), people as (
    select p.id, p.iglesia_id, public.fn_nombre_completo(p) as name,
      public.fn_normalizar_texto_similitud(public.fn_nombre_completo(p)) as name_key,
      nullif(regexp_replace(upper(coalesce(p.ci, '')), '[^A-Z0-9]', '', 'g'), '') as ci_key,
      p.fecha_nacimiento, nullif(lower(btrim(p.correo)), '') as email, p.sexo
    from scope s
    join public.persona p on p.iglesia_id = s.iglesia_id and p.fecha_eliminacion is null
    where ((s.red_id is null and s.casa_de_paz_id is null) or p.id in (select v.persona_id from visible_network v))
      and not cleandb_private.es_registro_semilla(p.id)
  ), groups as (
    select p.iglesia_id, p.name_key, min(p.name) as display_name, array_agg(p.id order by p.id) as person_ids
    from people p
    where p.name_key <> '' and (p_key is null or p.name_key = p_key)
    group by p.iglesia_id, p.name_key
    having count(*) between 2 and 50
      and count(distinct p.ci_key) filter (where p.ci_key !~ '^0+$') <= 1
      and count(distinct p.fecha_nacimiento) <= 1
      and count(distinct p.email) <= 1
      and count(distinct p.sexo) <= 1
  )
  select g.name_key, g.display_name, g.person_ids from groups g
  where not exists (
    select 1 from cleandb_private.duplicate_distinct d
    where d.iglesia_id = g.iglesia_id and d.person_a = any(g.person_ids) and d.person_b = any(g.person_ids)
  );
$$;

create or replace function public.cleandb_duplicate_suggestions(
  p_scope uuid, p_search text default '', p_limit integer default 20
)
returns table (person_a uuid, person_a_name text, person_b uuid, person_b_name text, reason text, score real)
language sql stable security definer
set search_path = ''
as $$
  with scope as materialized (
    select s.iglesia_id, s.red_id, s.casa_de_paz_id
    from cleandb_private.operational_scopes() s
    where s.id = p_scope
  ), visible_network as materialized (
    select distinct m.persona_id
    from scope s
    join public.casa_de_paz_red nr on nr.red_id = s.red_id and nr.iglesia_id = s.iglesia_id
      and nr.fecha_inicio <= current_date and nr.fecha_fin is null and nr.fecha_eliminacion is null
    join public.casa_de_paz h on h.id = nr.casa_de_paz_id and h.iglesia_id = s.iglesia_id
      and h.activo and h.fecha_eliminacion is null
    join public.casa_de_paz_membresia m on m.casa_de_paz_id = h.id and m.iglesia_id = s.iglesia_id
      and m.es_principal and m.fecha_inicio <= current_date and m.fecha_fin is null and m.fecha_eliminacion is null
    union
    select m.persona_id from scope s join public.casa_de_paz_membresia m
      on m.casa_de_paz_id=s.casa_de_paz_id and m.iglesia_id=s.iglesia_id
    where m.es_principal and m.fecha_inicio<=current_date and m.fecha_fin is null and m.fecha_eliminacion is null
  ), search as (
    select nullif(public.fn_normalizar_texto_similitud(p_search), '') as name_term,
           nullif(btrim(p_search), '') as ci_term
  ), anchors as materialized (
    select p.id, p.iglesia_id, p.ci, s.red_id, s.casa_de_paz_id, q.ci_term,
           public.fn_normalizar_texto_similitud(p.primer_nombre) as given_key,
           public.fn_normalizar_texto_similitud(p.primer_apellido) as surname_key,
           public.fn_normalizar_texto_similitud(public.fn_nombre_completo(p)) as name_key
    from scope s
    join public.persona p on p.iglesia_id = s.iglesia_id and p.fecha_eliminacion is null
    cross join search q
    where ((s.red_id is null and s.casa_de_paz_id is null) or p.id in (select v.persona_id from visible_network v))
      and not cleandb_private.es_registro_semilla(p.id)
      and (q.ci_term is null
        or strpos(public.fn_normalizar_texto_similitud(public.fn_nombre_completo(p)), q.name_term) > 0
        or strpos(coalesce(p.ci, ''), q.ci_term) > 0)
  ), exact_groups as materialized (
    select g.person_ids from cleandb_private.duplicate_exact_groups(p_scope, null) g
  ), pairs as (
    select least(a.id, b.id) as first_id, greatest(a.id, b.id) as second_id
    from anchors a
    cross join lateral (
      select p.id
      from public.persona p
      where p.iglesia_id = a.iglesia_id and p.fecha_eliminacion is null
        and not cleandb_private.es_registro_semilla(p.id)
        and p.ci = a.ci and nullif(btrim(a.ci), '') is not null
        and btrim(a.ci) !~ '^[0[:space:].-]+$'
        and p.id <> a.id and (a.ci_term is not null or p.id > a.id)
        and ((a.red_id is null and a.casa_de_paz_id is null) or p.id in (select v.persona_id from visible_network v))
      offset 0
    ) b
    union
    select least(a.id, b.id), greatest(a.id, b.id)
    from anchors a
    cross join lateral (
      (
        select p.id, public.fn_normalizar_texto_similitud(public.fn_nombre_completo(p)) as name_key
        from public.persona p
        where p.iglesia_id = a.iglesia_id and p.fecha_eliminacion is null
        and not cleandb_private.es_registro_semilla(p.id)
          and a.given_key <> '' and a.surname_key <> ''
          and public.fn_normalizar_texto_similitud(p.primer_nombre) = a.given_key
          and left(public.fn_normalizar_texto_similitud(p.primer_apellido), 2) = left(a.surname_key, 2)
          and p.id <> a.id and (a.ci_term is not null or p.id > a.id)
          and ((a.red_id is null and a.casa_de_paz_id is null) or p.id in (select v.persona_id from visible_network v))
        order by p.id
        limit 32
      )
      union
      (
        select p.id, public.fn_normalizar_texto_similitud(public.fn_nombre_completo(p)) as name_key
        from public.persona p
        where p.iglesia_id = a.iglesia_id and p.fecha_eliminacion is null
        and not cleandb_private.es_registro_semilla(p.id)
          and a.given_key <> '' and a.surname_key <> ''
          and public.fn_normalizar_texto_similitud(p.primer_apellido) = a.surname_key
          and left(public.fn_normalizar_texto_similitud(p.primer_nombre), 2) = left(a.given_key, 2)
          and p.id <> a.id and (a.ci_term is not null or p.id > a.id)
          and ((a.red_id is null and a.casa_de_paz_id is null) or p.id in (select v.persona_id from visible_network v))
        order by p.id
        limit 32
      )
    ) b
    where public.similarity(b.name_key, a.name_key)
      >= case when a.ci_term is null then 0.82::real else 0.72::real end
  ), matched as (
    select a.id as a_id, public.fn_nombre_completo(a) as a_name,
           b.id as b_id, public.fn_nombre_completo(b) as b_name,
           nullif(btrim(a.ci), '') is not null and btrim(a.ci) !~ '^[0[:space:].-]+$'
             and (a.ci = b.ci) is true as same_ci,
           a.fecha_nacimiento is not null and (a.fecha_nacimiento = b.fecha_nacimiento) is true as same_birth,
           public.similarity(public.fn_normalizar_texto_similitud(public.fn_nombre_completo(a)),
                             public.fn_normalizar_texto_similitud(public.fn_nombre_completo(b))) as match_score
    from pairs
    join public.persona a on a.id = pairs.first_id
    join public.persona b on b.id = pairs.second_id
    cross join scope s
    where not exists (
      select 1 from exact_groups g where a.id = any(g.person_ids) and b.id = any(g.person_ids)
    )
    and not exists (
      select 1 from cleandb_private.duplicate_distinct d
      where d.iglesia_id = s.iglesia_id and d.person_a = pairs.first_id and d.person_b = pairs.second_id
        and (
          (d.red_id is null and d.casa_de_paz_id is null)
          or d.red_id=s.red_id or d.casa_de_paz_id=s.casa_de_paz_id
        )
    )
  )
  select a_id, a_name, b_id, b_name,
         case when same_ci then 'Mismo CI'
              when same_birth then 'Nombre similar y misma fecha de nacimiento'
              else 'Nombre muy similar' end,
         match_score
  from matched
  order by same_ci desc, match_score desc, a_name nulls last, a_id, b_id
  limit greatest(1, least(coalesce(p_limit, 20), 50));
$$;

create or replace function public.cleandb_person_suggest(p_scope uuid,p_search text default '',p_limit integer default 10)
returns table(id uuid,nombre_completo text,ci text,fecha_nacimiento date)
language sql stable security definer set search_path='' as $$
  select p.id,public.fn_nombre_completo(p),p.ci,p.fecha_nacimiento
  from cleandb_private.operational_scopes() s
  join public.persona p on p.iglesia_id=s.iglesia_id and p.fecha_eliminacion is null
  where s.id=p_scope
    and not cleandb_private.es_registro_semilla(p.id)
    and (case when s.casa_de_paz_id is not null then cleandb_private.person_in_house(s.iglesia_id,s.casa_de_paz_id,p.id)
      when s.red_id is not null then cleandb_private.people_in_scope(s.iglesia_id,array[p.id],p_scope) else true end)
    and (nullif(btrim(p_search),'') is null or public.fn_nombre_completo(p) ilike '%' || btrim(p_search) || '%'
      or p.ci ilike '%' || btrim(p_search) || '%')
  order by case when lower(public.fn_nombre_completo(p))=lower(btrim(p_search)) then 0
    when public.fn_nombre_completo(p) ilike btrim(p_search) || '%' then 1 else 2 end,
    public.fn_nombre_completo(p),p.id
  limit greatest(1,least(coalesce(p_limit,10),20));
$$;

commit;
