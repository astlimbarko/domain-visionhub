BEGIN;

CREATE OR REPLACE FUNCTION public.cleandb_roles_fichas(p_scope uuid, p_people uuid[])
RETURNS TABLE(persona_id uuid, roles jsonb)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT ids.id, detalle.data->'roles'
  FROM (SELECT DISTINCT id FROM unnest(p_people) AS ficha(id)) ids
  CROSS JOIN LATERAL (SELECT public.cleandb_detalle_ficha(p_scope, ids.id) AS data) detalle
  WHERE auth.uid() IS NOT NULL AND cardinality(p_people) BETWEEN 1 AND 50
    AND detalle.data IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.cleandb_roles_fichas(uuid,uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_roles_fichas(uuid,uuid[]) TO authenticated;

COMMIT;
