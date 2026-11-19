// Genera la adaptación acotada a casas con traslado auditado.
// No abre conexiones ni aplica migraciones.
import { readFile, writeFile } from 'node:fs/promises';
const source = await readFile(new URL('./sql/03_consumidores.propuesta.sql', import.meta.url), 'utf8');
const trigger = await readFile(new URL('./sql/05_validacion_megafiesta.propuesta.sql', import.meta.url), 'utf8');
const functions = [...source.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)[\s\S]*?AS \$function\$[\s\S]*?\$function\$;/g)]
  .filter(m => m[1] !== 'fn_cdp_sin_reporte').map(m => m[0]);
if (functions.length !== 5) throw new Error('Cambió el inventario de consumidores; revisar antes de generar');
let sql = functions.join('\n\n') + '\n\n' + trigger;
let joins = 0;
sql = sql.replace(/cdr\.fecha_inicio <= (.*?) AND \(cdr\.fecha_fin IS NULL OR \1 < cdr\.fecha_fin\)/g, (_, date) => {
  joins++;
  return `cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,${date})`;
});
if (joins !== 10) throw new Error(`Se esperaban 10 joins acotados; encontrados ${joins}`);
sql = sql.replaceAll('private.fn_red_cdp_en_fecha(', 'private.fn_red_cdp_para_lectura(');
sql = sql.replaceAll('m.es_principal AND m.fecha_inicio <= p_fecha AND (m.fecha_fin IS NULL OR p_fecha < m.fecha_fin)',
  'private.fn_membresia_cdp_para_lectura(m.casa_de_paz_id,m.fecha_inicio,m.fecha_fin,m.es_principal,p_fecha)');
sql = sql.replaceAll('vt.fecha_reunion<=p_fecha AND private.fn_red_cdp_para_lectura(c.id,vt.fecha_reunion)=p_red_id',
  '(NOT EXISTS (SELECT 1 FROM public.casa_de_paz_traslado tr WHERE tr.casa_de_paz_id=c.id) OR (vt.fecha_reunion<=p_fecha AND private.fn_red_cdp_para_lectura(c.id,vt.fecha_reunion)=p_red_id))');
// El total global de iglesia no cambia al mover una casa entre redes de la misma iglesia.
sql = sql.replace('WHERE m.iglesia_id = p_iglesia_id AND private.fn_membresia_cdp_para_lectura(m.casa_de_paz_id,m.fecha_inicio,m.fecha_fin,m.es_principal,p_fecha)',
  'WHERE m.iglesia_id = p_iglesia_id AND m.fecha_fin IS NULL');
const helpers = `-- Compatibilidad: casas sin traslado auditado conservan el comportamiento anterior.
-- Casas trasladadas resuelven relación y membresía por fecha. No repara datos antiguos.
-- fn_cdp_sin_reporte no se reemplaza: la lectura histórica usa la RPC acotada 06/07.
CREATE OR REPLACE FUNCTION private.fn_relacion_cdp_para_lectura(p_cdp uuid,p_fecha date)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT cr.id FROM public.casa_de_paz_red cr
  WHERE cr.casa_de_paz_id=p_cdp AND cr.fecha_eliminacion IS NULL
    AND CASE WHEN EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=p_cdp)
      THEN cr.fecha_inicio<=p_fecha AND (cr.fecha_fin IS NULL OR p_fecha<cr.fecha_fin)
      ELSE cr.fecha_fin IS NULL END;
$$;
REVOKE ALL ON FUNCTION private.fn_relacion_cdp_para_lectura(uuid,date) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_red_cdp_para_lectura(p_cdp uuid,p_fecha date)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT cr.red_id FROM public.casa_de_paz_red cr
  WHERE cr.id=private.fn_relacion_cdp_para_lectura(p_cdp,p_fecha);
$$;
REVOKE ALL ON FUNCTION private.fn_red_cdp_para_lectura(uuid,date) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_membresia_cdp_para_lectura(
  p_cdp uuid,p_inicio date,p_fin date,p_principal boolean,p_fecha date)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT CASE WHEN EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=p_cdp)
    THEN p_principal AND p_inicio<=p_fecha AND (p_fin IS NULL OR p_fecha<p_fin)
    ELSE p_fin IS NULL END;
$$;
REVOKE ALL ON FUNCTION private.fn_membresia_cdp_para_lectura(uuid,date,date,boolean,date) FROM PUBLIC,anon,authenticated;
`;
await writeFile(new URL('./sql/08_consumidores_compat.propuesta.sql',import.meta.url),helpers+'\n'+sql);
