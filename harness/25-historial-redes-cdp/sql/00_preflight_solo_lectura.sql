-- Diagnóstico previo. No modifica datos, funciones ni permisos.
-- 1. Períodos de red superpuestos con convención [inicio, fin).
SELECT a.casa_de_paz_id,a.id periodo_a,b.id periodo_b
FROM public.casa_de_paz_red a JOIN public.casa_de_paz_red b
 ON a.casa_de_paz_id=b.casa_de_paz_id AND a.id<b.id
WHERE a.fecha_eliminacion IS NULL AND b.fecha_eliminacion IS NULL
 AND daterange(a.fecha_inicio,a.fecha_fin,'[)') && daterange(b.fecha_inicio,b.fecha_fin,'[)');

-- 2. Reuniones sin una única red comprobable. No imputar a red actual.
SELECT rp.iglesia_id,rp.casa_de_paz_id,rp.id reporte_id,rp.fecha_reunion,count(cr.id) periodos
FROM public.casa_de_paz_reporte rp LEFT JOIN public.casa_de_paz_red cr
 ON cr.casa_de_paz_id=rp.casa_de_paz_id AND cr.fecha_eliminacion IS NULL
 AND cr.fecha_inicio<=rp.fecha_reunion AND (cr.fecha_fin IS NULL OR rp.fecha_reunion<cr.fecha_fin)
WHERE rp.fecha_eliminacion IS NULL
GROUP BY rp.id,rp.iglesia_id,rp.casa_de_paz_id,rp.fecha_reunion HAVING count(cr.id)<>1;

-- 3. Inconsistencias entre iglesias, que este traslado no debe reparar.
SELECT cr.id,cr.iglesia_id,c.iglesia_id iglesia_casa,r.iglesia_id iglesia_red
FROM public.casa_de_paz_red cr JOIN public.casa_de_paz c ON c.id=cr.casa_de_paz_id
JOIN public.red r ON r.id=cr.red_id
WHERE cr.fecha_eliminacion IS NULL
 AND (cr.iglesia_id<>c.iglesia_id OR cr.iglesia_id<>r.iglesia_id);

-- 4. Una persona no debe tener dos casas principales en la misma fecha.
SELECT a.persona_id,a.id membresia_a,b.id membresia_b
FROM public.casa_de_paz_membresia a JOIN public.casa_de_paz_membresia b
 ON a.persona_id=b.persona_id AND a.id<b.id
WHERE a.es_principal AND b.es_principal
 AND a.fecha_eliminacion IS NULL AND b.fecha_eliminacion IS NULL
 AND daterange(a.fecha_inicio,a.fecha_fin,'[)') && daterange(b.fecha_inicio,b.fecha_fin,'[)');

-- 5. Confirmar localización real de la extensión (producción: public).
SELECT e.extname,n.nspname esquema FROM pg_catalog.pg_extension e
JOIN pg_catalog.pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='btree_gist';
