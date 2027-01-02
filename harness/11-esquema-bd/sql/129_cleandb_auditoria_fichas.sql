BEGIN;

CREATE INDEX IF NOT EXISTS cleandb_cleanup_history_iglesia_fecha
ON cleandb_private.cleanup_history (iglesia_id, occurred_at DESC, id DESC);

CREATE OR REPLACE FUNCTION cleandb_private.cleanup_audit_phone()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
DECLARE numero text;
BEGIN
  IF NEW.action='edit' AND NEW.after_data->'telefono_agregado'='true'::jsonb THEN
    SELECT t.numero INTO numero
    FROM public.telefono_asignacion a
    JOIN public.telefono t ON t.id=a.telefono_id AND t.iglesia_id=NEW.iglesia_id AND t.fecha_eliminacion IS NULL
    WHERE a.persona_id=NEW.persona_id AND a.iglesia_id=NEW.iglesia_id AND a.activo AND a.fecha_eliminacion IS NULL
     AND nullif(btrim(t.numero),'') IS NOT NULL
    ORDER BY a.es_principal DESC,a.fecha_creacion DESC,a.id LIMIT 1;
    IF numero IS NOT NULL THEN
      NEW.before_data:=NEW.before_data||jsonb_build_object('telefono',NULL::text);
      NEW.after_data:=NEW.after_data||jsonb_build_object('telefono',numero);
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION cleandb_private.cleanup_audit_phone() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS cleanup_audit_phone ON cleandb_private.cleanup_history;
CREATE TRIGGER cleanup_audit_phone BEFORE INSERT ON cleandb_private.cleanup_history
FOR EACH ROW EXECUTE FUNCTION cleandb_private.cleanup_audit_phone();

CREATE OR REPLACE FUNCTION public.cleandb_auditoria_fichas(
  p_scope uuid, p_search text DEFAULT NULL, p_before_at timestamptz DEFAULT NULL, p_before_id uuid DEFAULT NULL
) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=''
AS $$
  WITH page AS MATERIALIZED (
    SELECT h.*, p.nombre AS nombre_ficha, d.nombre AS nombre_destino,
      coalesce(a.nombre,u.email,'Cuenta '||left(h.actor_id::text,8)) AS autor
    FROM cleandb_private.operational_scopes() s
    JOIN cleandb_private.cleanup_history h ON h.iglesia_id=s.iglesia_id
    LEFT JOIN LATERAL (SELECT public.fn_nombre_completo(x) AS nombre FROM public.persona x
      WHERE x.id=h.persona_id AND x.iglesia_id=s.iglesia_id) p ON true
    LEFT JOIN LATERAL (SELECT public.fn_nombre_completo(x) AS nombre FROM public.persona x
      WHERE x.id=h.destination_id AND x.iglesia_id=s.iglesia_id) d ON true
    LEFT JOIN auth.users u ON u.id=h.actor_id
    LEFT JOIN LATERAL (
      SELECT public.fn_nombre_completo(x) AS nombre FROM public.persona x
      WHERE x.usuario_id=h.actor_id AND x.iglesia_id=s.iglesia_id AND x.fecha_eliminacion IS NULL
      LIMIT 1
    ) a ON true
    WHERE auth.uid() IS NOT NULL AND s.id=p_scope
      AND ((s.red_id IS NULL AND s.casa_de_paz_id IS NULL)
        OR (h.destination_id IS NULL AND cleandb_private.people_in_operational_scope(s.iglesia_id,ARRAY[h.persona_id],p_scope)))
      AND ((p_before_at IS NULL AND p_before_id IS NULL) OR (h.occurred_at,h.id)<(p_before_at,p_before_id))
      AND (nullif(btrim(p_search),'') IS NULL OR strpos(
        public.fn_normalizar_texto_similitud(concat_ws(' ',p.nombre,d.nombre,coalesce(a.nombre,u.email,'Cuenta '||left(h.actor_id::text,8)),h.persona_id::text,h.destination_id::text)),
        public.fn_normalizar_texto_similitud(left(btrim(p_search),160))
      )>0)
    ORDER BY h.occurred_at DESC,h.id DESC LIMIT 26
  ), snapshots AS (
    SELECT h.*, CASE WHEN h.action='merge' THEN h.before_data->'destination' ELSE h.before_data END AS anterior,
                CASE WHEN h.action='merge' THEN h.after_data->'destination' ELSE h.after_data END AS posterior
    FROM page h ORDER BY h.occurred_at DESC,h.id DESC LIMIT 25
  ), mapped AS (
    SELECT h.id,h.occurred_at,h.action,h.autor,h.persona_id,h.destination_id,h.nombre_ficha,h.nombre_destino,
      coalesce((SELECT jsonb_agg(jsonb_build_object('campo',k.campo,'anterior',k.antes,'nuevo',k.despues) ORDER BY k.campo)
        FROM (
          SELECT key AS campo,h.anterior->key AS antes,h.posterior->key AS despues
          FROM unnest(ARRAY['first_name','middle_name','surname','second_surname','ci','birth','email','telefono',
            'membership','primary_house','state','archived_at']) AS f(key)
          WHERE h.anterior ? key AND h.posterior ? key
          UNION ALL
          SELECT key,h.anterior->'membresia'->key,h.posterior->'membresia'->key
          FROM unnest(ARRAY['lugar_nacimiento','estado_civil','grado_instruccion','ocupacion','bautizado',
            'bautizado_en_nuestra_iglesia','fecha_bautizo','bautismo_anio','bautismo_mes','bautismo_dia',
            'bautismo_precision_fecha','fecha_retiro','discipulado_nivel']) AS f(key)
          WHERE h.anterior->'membresia' ? key AND h.posterior->'membresia' ? key
        ) k WHERE k.antes IS DISTINCT FROM k.despues
      ), '[]'::jsonb) AS cambios,
      coalesce(h.after_data->'telefono_agregado'='true'::jsonb AND NOT h.after_data ? 'telefono',false) AS telefono_historico
    FROM snapshots h
  )
  SELECT jsonb_build_object('eventos',coalesce((SELECT jsonb_agg(m ORDER BY m.occurred_at DESC,m.id DESC) FROM mapped m),'[]'::jsonb),
    'hay_mas',(SELECT count(*)>25 FROM page));
$$;

REVOKE ALL ON FUNCTION public.cleandb_auditoria_fichas(uuid,text,timestamptz,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleandb_auditoria_fichas(uuid,text,timestamptz,uuid) TO authenticated;

COMMIT;
