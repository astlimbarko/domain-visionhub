BEGIN;

CREATE OR REPLACE FUNCTION cleandb_private.duplicate_filter_people_by_leader(p_scope uuid, p_red uuid, p_leader uuid)
RETURNS SETOF uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT DISTINCT m.persona_id
  FROM cleandb_private.operational_scopes() s
  JOIN public.casa_de_paz h ON h.iglesia_id=s.iglesia_id AND h.activo AND h.fecha_eliminacion IS NULL
  JOIN public.casa_de_paz_membresia m ON m.casa_de_paz_id=h.id AND m.iglesia_id=s.iglesia_id
    AND m.es_principal AND m.fecha_inicio<=current_date AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
  WHERE s.id=p_scope AND s.red_id IS NULL AND s.casa_de_paz_id IS NULL
    AND (p_leader IS NULL OR EXISTS (
      SELECT FROM public.cleandb_scope_leaders(p_scope,p_red) l
      WHERE l.persona_id=p_leader AND l.casa_de_paz_id=h.id
    ))
    AND (p_red IS NULL OR EXISTS (
      SELECT FROM public.casa_de_paz_red cr
      JOIN public.red r ON r.id=cr.red_id AND r.iglesia_id=s.iglesia_id AND r.activo AND r.fecha_eliminacion IS NULL
      WHERE cr.iglesia_id=s.iglesia_id AND cr.casa_de_paz_id=h.id AND cr.red_id=p_red
        AND cr.fecha_inicio<=current_date AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
    ));
$$;
REVOKE ALL ON FUNCTION cleandb_private.duplicate_filter_people_by_leader(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.cleandb_duplicate_suggestions_by_leader(p_scope uuid, p_search text, p_limit integer, p_red uuid, p_leader uuid)
 RETURNS TABLE(person_a uuid, person_a_name text, person_b uuid, person_b_name text, reason text, score real)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with eligible as materialized (
    select cleandb_private.duplicate_filter_people_by_leader(p_scope,p_red,p_leader) as id
  ), scope as materialized (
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
    where (a.id in (select id from eligible) or b.id in (select id from eligible))
    and not exists (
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
$function$;

CREATE OR REPLACE FUNCTION public.cleandb_duplicate_groups_by_leader(p_scope uuid, p_search text, p_red uuid, p_leader uuid)
 RETURNS TABLE(name_key text, display_name text, size integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select g.name_key, g.display_name, cardinality(g.person_ids)
  from cleandb_private.duplicate_exact_groups(p_scope, null) g
  where exists (
    select 1 from cleandb_private.duplicate_filter_people_by_leader(p_scope,p_red,p_leader) f(id)
    where f.id=any(g.person_ids)
  ) and (nullif(btrim(p_search), '') is null
    or strpos(g.name_key, public.fn_normalizar_texto_similitud(p_search)) > 0
    or exists (
      select 1 from public.persona p where p.id = any(g.person_ids) and strpos(p.ci, btrim(p_search)) > 0
    ))
  order by cardinality(g.person_ids) desc, g.name_key
  limit 30;
$function$;

REVOKE ALL ON FUNCTION public.cleandb_duplicate_suggestions_by_leader(uuid,text,integer,uuid,uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.cleandb_duplicate_groups_by_leader(uuid,text,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_duplicate_suggestions_by_leader(uuid,text,integer,uuid,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_duplicate_groups_by_leader(uuid,text,uuid,uuid) TO authenticated;
COMMIT;
