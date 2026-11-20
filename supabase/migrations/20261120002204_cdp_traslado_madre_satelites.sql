-- KAN-516. Paquete preparado y ensayado; no ejecuta la mudanza de ninguna casa.
SET lock_timeout = '5s';
SET statement_timeout = '60s';
-- Fuente: 00_precondiciones_grupo.sql
-- Precondiciones de funciones leídas el 19/11/2026. No sobrescribir trabajo concurrente.
DO $guard$
DECLARE v record;v_count integer;v_hash text;
BEGIN
 FOR v IN SELECT * FROM (VALUES ('fn_buscar_personas_reporte','9bf538ddc6191068c49d92d19c9a9a76'),
('fn_dashboard_supervisor','d6b6a28a9df0056ee90ba580d7e9450a'),
('fn_megafiesta_obtener_o_crear','c7de0607d13adc29ba23a726868b8dc0'),
('fn_previsualizar_traslado_cdp','4b31cf2dbd62c6c9c1505cbb5b247c0f'),
('fn_trasladar_cdp_red','2239d9b7b00bff53e87cf4bb5a5e17cc'),
('fn_validar_asignacion_rol','eb023c711a09ff260356568c3c21fb91'),
('fn_validar_asistencia','b6cd7d859c838e16e1d96279eb414a57'),
('fn_validar_casa_de_paz_membresia','96c6bbbaf8595050e1be413997dc3933'),
('fn_validar_cdp_cargo','2e0ab5d27a6ce9c8a2728a18dae76ec1')) q(nombre,huella) LOOP
  SELECT count(*),min(md5(pg_get_functiondef(p.oid))) INTO v_count,v_hash
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.proname=v.nombre;
  IF v_count<>1 OR v_hash IS DISTINCT FROM v.huella THEN
   RAISE EXCEPTION 'MIGRACION_GRUPO_FUNCION_CAMBIO: %',v.nombre;
  END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM pg_attribute WHERE attrelid='public.casa_de_paz_traslado'::regclass
  AND attname='iglesia_origen_id' AND NOT attisdropped) THEN RAISE EXCEPTION 'MIGRACION_GRUPO_YA_PREPARADA'; END IF;
END $guard$;
-- Fuente: 10_grupo_administrativo.propuesta.sql
-- Preparación local. No fusiona iglesias ni amplía fn_mis_iglesias.
-- La identidad de cada sede se conserva; una HIJA corta la cadena administrativa.
CREATE OR REPLACE FUNCTION private.fn_grupo_administrativo_vigente(p_iglesia uuid)
RETURNS uuid LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_actual uuid:=p_iglesia;v_visitadas uuid[]:='{}';v_fila public.iglesia%ROWTYPE;
BEGIN
  LOOP
    IF v_actual IS NULL OR v_actual=ANY(v_visitadas) OR cardinality(v_visitadas)>=64 THEN RETURN NULL; END IF;
    v_visitadas:=array_append(v_visitadas,v_actual);
    SELECT * INTO v_fila FROM public.iglesia WHERE id=v_actual AND activo AND fecha_eliminacion IS NULL;
    IF NOT FOUND THEN RETURN NULL; END IF;
    IF v_fila.tipo::text<>'SATELITE' THEN RETURN v_fila.id; END IF;
    v_actual:=v_fila.iglesia_padre_id;
  END LOOP;
END $$;
REVOKE ALL ON FUNCTION private.fn_grupo_administrativo_vigente(uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_son_del_mismo_grupo(p_a uuid,p_b uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT coalesce(a IS NOT NULL AND a=b,false)
  FROM (SELECT private.fn_grupo_administrativo_vigente(p_a) a,
    private.fn_grupo_administrativo_vigente(p_b) b) g;
$$;
REVOKE ALL ON FUNCTION private.fn_son_del_mismo_grupo(uuid,uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.fn_puede_administrar_sede_grupo(p_sede uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT coalesce(auth.uid() IS NOT NULL AND raiz IS NOT NULL AND (
    public.fn_es_super_admin() OR public.fn_es_pastor_en(p_sede) OR public.fn_es_operativo_en(p_sede)
    OR public.fn_es_pastor_en(raiz) OR public.fn_es_operativo_en(raiz)),false)
  FROM (SELECT private.fn_grupo_administrativo_vigente(p_sede) raiz) g;
$$;
REVOKE ALL ON FUNCTION private.fn_puede_administrar_sede_grupo(uuid) FROM PUBLIC,anon,authenticated;
-- Fuente: 11_traslado_entre_sedes.propuesta.sql
-- PROPUESTA LOCAL: depende de 01/09/10. No ejecutar sin ensayo integral.
ALTER TABLE public.casa_de_paz_traslado
  ADD COLUMN iglesia_origen_id uuid REFERENCES public.iglesia(id),
  ADD COLUMN iglesia_destino_id uuid REFERENCES public.iglesia(id),
  ADD COLUMN grupo_administrativo_id uuid REFERENCES public.iglesia(id);
UPDATE public.casa_de_paz_traslado t SET iglesia_origen_id=o.iglesia_id,
  iglesia_destino_id=d.iglesia_id,
  grupo_administrativo_id=private.fn_grupo_administrativo_vigente(o.iglesia_id)
FROM public.casa_de_paz_red o,public.casa_de_paz_red d
WHERE o.id=t.relacion_origen_id AND d.id=t.relacion_destino_id;
ALTER TABLE public.casa_de_paz_traslado ALTER iglesia_origen_id SET NOT NULL,
  ALTER iglesia_destino_id SET NOT NULL,ALTER grupo_administrativo_id SET NOT NULL;

CREATE OR REPLACE FUNCTION public.fn_puede_administrar_sede_grupo(p_sede uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT private.fn_puede_administrar_sede_grupo(p_sede);
$$;
REVOKE ALL ON FUNCTION public.fn_puede_administrar_sede_grupo(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_puede_administrar_sede_grupo(uuid) TO authenticated;
DROP POLICY pol_traslado_lectura_administrativa ON public.casa_de_paz_traslado;
CREATE POLICY pol_traslado_lectura_administrativa ON public.casa_de_paz_traslado
FOR SELECT TO authenticated USING (
  public.fn_puede_administrar_sede_grupo(iglesia_origen_id)
  OR public.fn_puede_administrar_sede_grupo(iglesia_destino_id));

CREATE OR REPLACE FUNCTION private.fn_contexto_otp_traslado(p_origen uuid,p_destino uuid)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT coalesce((SELECT eo.iglesia_id FROM public.estructura_organigrama eo
    WHERE eo.otp_requerido AND eo.iglesia_id IN(p_origen,p_destino,
      CASE WHEN p_origen<>p_destino THEN private.fn_grupo_administrativo_vigente(p_origen) END)
    ORDER BY eo.iglesia_id LIMIT 1),
    CASE WHEN private.fn_puede_administrar_sede_grupo(private.fn_grupo_administrativo_vigente(p_origen))
      THEN private.fn_grupo_administrativo_vigente(p_origen) ELSE p_origen END);
$$;
REVOKE ALL ON FUNCTION private.fn_contexto_otp_traslado(uuid,uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.fn_destinos_traslado_cdp(p_cdp_id uuid)
RETURNS TABLE(id uuid,nombre character varying,iglesia_id uuid,iglesia_nombre character varying)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_sede uuid;v_red uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT c.iglesia_id,cr.red_id INTO v_sede,v_red FROM public.casa_de_paz c
    JOIN public.casa_de_paz_red cr ON cr.casa_de_paz_id=c.id AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
    WHERE c.id=p_cdp_id AND c.activo AND c.fecha_eliminacion IS NULL;
  IF v_sede IS NULL THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_sede) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  RETURN QUERY SELECT r.id,r.nombre,r.iglesia_id,i.nombre
    FROM public.red r JOIN public.iglesia i ON i.id=r.iglesia_id
    WHERE r.activo AND r.fecha_eliminacion IS NULL AND r.id<>v_red
      AND private.fn_son_del_mismo_grupo(v_sede,i.id)
      AND private.fn_puede_administrar_sede_grupo(i.id)
    ORDER BY i.nombre,r.nombre,r.id;
END $$;
REVOKE ALL ON FUNCTION public.fn_destinos_traslado_cdp(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_destinos_traslado_cdp(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.fn_previsualizar_traslado_cdp(
  p_cdp_id uuid,p_red_destino_id uuid,p_fecha_efectiva date
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_casa public.casa_de_paz%ROWTYPE;v_actual public.casa_de_paz_red%ROWTYPE;
  v_destino public.red%ROWTYPE;v_grupo uuid;v_contexto uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  SELECT * INTO v_casa FROM public.casa_de_paz WHERE id=p_cdp_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_casa.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  IF p_fecha_efectiva IS NULL OR NOT isfinite(p_fecha_efectiva)
    OR p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
    OR extract(isodow FROM p_fecha_efectiva)<>1 THEN RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO'; END IF;
  SELECT * INTO v_actual FROM public.casa_de_paz_red WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL;
  IF NOT FOUND OR v_actual.iglesia_id<>v_casa.iglesia_id THEN RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO'; END IF;
  IF v_actual.red_id=p_red_destino_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS'; END IF;
  SELECT * INTO v_destino FROM public.red WHERE id=p_red_destino_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_DESTINO_INVALIDO'; END IF;
  IF NOT private.fn_son_del_mismo_grupo(v_casa.iglesia_id,v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_GRUPO_DISTINTO'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO_DESTINO'; END IF;
  IF v_casa.iglesia_membresia_id=v_destino.iglesia_id THEN RAISE EXCEPTION 'TRASLADO_MEMBRESIA_ESPECIAL_REQUIERE_REVISION'; END IF;
  PERFORM private.fn_validar_historia_cdp_traslado(p_cdp_id);
  v_grupo:=private.fn_grupo_administrativo_vigente(v_casa.iglesia_id);
  v_contexto:=private.fn_contexto_otp_traslado(v_casa.iglesia_id,v_destino.iglesia_id);
  RETURN jsonb_build_object('casa_de_paz_id',p_cdp_id,'casa_nombre',public.fn_etiqueta_cdp(p_cdp_id),
    'red_origen_id',v_actual.red_id,'red_origen_nombre',(SELECT nombre FROM public.red WHERE id=v_actual.red_id),
    'red_destino_id',v_destino.id,'red_destino_nombre',v_destino.nombre,'fecha_efectiva',p_fecha_efectiva,
    'iglesia_origen_id',v_casa.iglesia_id,'iglesia_origen_nombre',(SELECT nombre FROM public.iglesia WHERE id=v_casa.iglesia_id),
    'iglesia_destino_id',v_destino.iglesia_id,'iglesia_destino_nombre',(SELECT nombre FROM public.iglesia WHERE id=v_destino.iglesia_id),
    'grupo_administrativo_id',v_grupo,'misma_iglesia',v_casa.iglesia_id=v_destino.iglesia_id,
    'integrantes',(SELECT count(DISTINCT persona_id) FROM public.casa_de_paz_membresia WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL),
    'reportes_origen',(SELECT count(*) FROM public.casa_de_paz_reporte WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion<p_fecha_efectiva),
    'reportes_destino',(SELECT count(*) FROM public.casa_de_paz_reporte WHERE casa_de_paz_id=p_cdp_id AND fecha_eliminacion IS NULL AND fecha_reunion>=p_fecha_efectiva),
    'otp_requerido',coalesce((SELECT otp_requerido FROM public.estructura_organigrama WHERE iglesia_id=v_contexto),false));
END $$;
REVOKE ALL ON FUNCTION public.fn_previsualizar_traslado_cdp(uuid,uuid,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_previsualizar_traslado_cdp(uuid,uuid,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.fn_trasladar_cdp_red(
  p_cdp_id uuid,p_red_origen_id uuid,p_red_destino_id uuid,p_fecha_efectiva date,p_motivo text,p_otp text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_casa public.casa_de_paz%ROWTYPE;v_actual public.casa_de_paz_red%ROWTYPE;
  v_origen public.red%ROWTYPE;v_destino public.red%ROWTYPE;v_auditoria public.casa_de_paz_traslado%ROWTYPE;
  v_nuevo uuid;v_grupo uuid;v_cargo record;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  IF p_red_origen_id IS NULL OR p_red_destino_id IS NULL OR p_red_origen_id=p_red_destino_id
    OR nullif(btrim(p_motivo),'') IS NULL THEN RAISE EXCEPTION 'TRASLADO_DATOS_INVALIDOS'; END IF;
  IF p_fecha_efectiva IS NULL OR NOT isfinite(p_fecha_efectiva)
    OR p_fecha_efectiva>(now() AT TIME ZONE 'America/La_Paz')::date
    OR extract(isodow FROM p_fecha_efectiva)<>1 THEN RAISE EXCEPTION 'TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO'; END IF;
  SELECT * INTO v_casa FROM public.casa_de_paz WHERE id=p_cdp_id AND activo AND fecha_eliminacion IS NULL FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'CDP_INEXISTENTE'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_casa.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO'; END IF;
  PERFORM 1 FROM public.red WHERE id IN(p_red_origen_id,p_red_destino_id) ORDER BY id FOR UPDATE;
  SELECT * INTO v_origen FROM public.red WHERE id=p_red_origen_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_ORIGEN_INVALIDO'; END IF;
  SELECT * INTO v_destino FROM public.red WHERE id=p_red_destino_id AND activo AND fecha_eliminacion IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'TRASLADO_DESTINO_INVALIDO'; END IF;
  IF NOT private.fn_son_del_mismo_grupo(v_origen.iglesia_id,v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_GRUPO_DISTINTO'; END IF;
  IF NOT private.fn_puede_administrar_sede_grupo(v_origen.iglesia_id)
    OR NOT private.fn_puede_administrar_sede_grupo(v_destino.iglesia_id) THEN RAISE EXCEPTION 'TRASLADO_SIN_PERMISO_DESTINO'; END IF;
  SELECT * INTO STRICT v_actual FROM public.casa_de_paz_red WHERE casa_de_paz_id=p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL FOR UPDATE;
  IF v_actual.red_id=p_red_destino_id THEN
    SELECT t.* INTO v_auditoria FROM public.casa_de_paz_traslado t
    JOIN public.casa_de_paz_red o ON o.id=t.relacion_origen_id
    WHERE t.relacion_destino_id=v_actual.id AND o.red_id=p_red_origen_id AND t.fecha_efectiva=p_fecha_efectiva;
    IF FOUND THEN RETURN jsonb_build_object('traslado_id',v_auditoria.id,'relacion_destino_id',v_actual.id,'ya_aplicado',true); END IF;
    RAISE EXCEPTION 'TRASLADO_ESTADO_CAMBIO';
  END IF;
  IF v_actual.red_id<>p_red_origen_id OR v_actual.iglesia_id<>v_casa.iglesia_id
    OR v_origen.iglesia_id<>v_casa.iglesia_id OR v_actual.fecha_inicio>=p_fecha_efectiva THEN RAISE EXCEPTION 'TRASLADO_ESTADO_O_FECHA_INVALIDOS'; END IF;
  PERFORM public.fn_previsualizar_traslado_cdp(p_cdp_id,p_red_destino_id,p_fecha_efectiva);
  PERFORM private.fn_estructura_exigir_otp(private.fn_contexto_otp_traslado(v_origen.iglesia_id,v_destino.iglesia_id),p_otp);
  v_grupo:=private.fn_grupo_administrativo_vigente(v_origen.iglesia_id);
  UPDATE public.casa_de_paz_red SET fecha_fin=p_fecha_efectiva WHERE id=v_actual.id;
  INSERT INTO public.casa_de_paz_red(iglesia_id,casa_de_paz_id,red_id,fecha_inicio)
    VALUES(v_destino.iglesia_id,p_cdp_id,p_red_destino_id,p_fecha_efectiva) RETURNING id INTO v_nuevo;
  IF v_origen.iglesia_id<>v_destino.iglesia_id THEN
    UPDATE public.casa_de_paz SET iglesia_id=v_destino.iglesia_id WHERE id=p_cdp_id;
    FOR v_cargo IN SELECT cc.persona_id,ca.codigo FROM public.casa_de_paz_cargo cc
      JOIN public.cargo ca ON ca.id=cc.cargo_id WHERE cc.casa_de_paz_id=p_cdp_id
      AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL AND ca.codigo IN('LIDER_CDP','SUBLIDER_CDP') LOOP
      PERFORM private.fn_asegurar_usuario_rol_por_cargo(v_cargo.persona_id,v_destino.iglesia_id,v_cargo.codigo::public.rol_sistema_enum);
    END LOOP;
  END IF;
  INSERT INTO public.casa_de_paz_traslado(iglesia_id,casa_de_paz_id,relacion_origen_id,relacion_destino_id,
    fecha_efectiva,motivo,solicitado_por,iglesia_origen_id,iglesia_destino_id,grupo_administrativo_id)
    VALUES(v_origen.iglesia_id,p_cdp_id,v_actual.id,v_nuevo,p_fecha_efectiva,btrim(p_motivo),auth.uid(),
      v_origen.iglesia_id,v_destino.iglesia_id,v_grupo) RETURNING * INTO v_auditoria;
  RETURN jsonb_build_object('traslado_id',v_auditoria.id,'relacion_destino_id',v_nuevo,'ya_aplicado',false);
END $$;
REVOKE ALL ON FUNCTION public.fn_trasladar_cdp_red(uuid,uuid,uuid,date,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_trasladar_cdp_red(uuid,uuid,uuid,date,text,text) TO authenticated;
-- Fuente: 12_constructor_cargos_sede.propuesta.sql
-- Cargos conservados se resuelven por la casa actual, no por el sello de sede original.
CREATE OR REPLACE FUNCTION public.fn_cargos_cdp_sede_grupo(p_iglesia_id uuid)
RETURNS TABLE(casa_de_paz_id uuid,persona_id uuid,cargo_id uuid,persona jsonb)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'NO_AUTENTICADO'; END IF;
  RETURN QUERY SELECT cc.casa_de_paz_id,cc.persona_id,cc.cargo_id,
    jsonb_build_object('id',p.id,'primer_nombre',p.primer_nombre,'segundo_nombre',p.segundo_nombre,
      'primer_apellido',p.primer_apellido,'segundo_apellido',p.segundo_apellido,
      'correo',p.correo,'usuario_id',p.usuario_id,'membresia_completada',p.membresia_completada)
  FROM public.casa_de_paz c JOIN public.casa_de_paz_cargo cc ON cc.casa_de_paz_id=c.id
    JOIN public.persona p ON p.id=cc.persona_id
  WHERE c.iglesia_id=p_iglesia_id AND c.fecha_eliminacion IS NULL
    AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL AND p.fecha_eliminacion IS NULL
    AND (private.fn_puede_administrar_sede_grupo(c.iglesia_id) OR public.fn_puede_ver_cdp(c.id));
END $$;
REVOKE ALL ON FUNCTION public.fn_cargos_cdp_sede_grupo(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_cargos_cdp_sede_grupo(uuid) TO authenticated;

-- p_sede_registro conserva el comportamiento anterior en casas no trasladadas.
CREATE OR REPLACE FUNCTION private.fn_iglesia_cdp_para_lectura(p_cdp uuid,p_fecha date,p_sede_registro uuid)
RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
  SELECT CASE WHEN EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=p_cdp)
    THEN (SELECT r.iglesia_id FROM public.casa_de_paz_red cr JOIN public.red r ON r.id=cr.red_id
      WHERE cr.id=private.fn_relacion_cdp_para_lectura(p_cdp,p_fecha))
    ELSE p_sede_registro END;
$$;
REVOKE ALL ON FUNCTION private.fn_iglesia_cdp_para_lectura(uuid,date,uuid) FROM PUBLIC,anon,authenticated;
-- Fuente: 13_lecturas_sede_historica.propuesta.sql
-- PROPUESTA LOCAL: corrige atribución de indicadores existentes; no crea estadísticas nuevas.
CREATE OR REPLACE FUNCTION public.fn_dashboard_supervisor(p_iglesia_id uuid, p_fecha date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_mes_desde DATE := date_trunc('month', p_fecha)::date;
  v_mes_hasta DATE := (date_trunc('month', p_fecha) + interval '1 month - 1 day')::date;
  v_resultado JSONB;
BEGIN
  IF NOT (fn_es_operativo_en(p_iglesia_id) OR fn_es_pastor_en(p_iglesia_id)) THEN
    RAISE EXCEPTION 'DASHBOARD_FUERA_DE_ALCANCE: se requiere ser Pastor o Supervisor en la iglesia %', p_iglesia_id
      USING ERRCODE = 'P0001';
  END IF;

  SELECT jsonb_build_object(
    'kpi', jsonb_build_object(
      'redes', (SELECT count(*) FROM red r WHERE r.iglesia_id = p_iglesia_id AND r.activo AND r.fecha_eliminacion IS NULL),
      'cdp', (SELECT count(*) FROM casa_de_paz c WHERE private.fn_iglesia_cdp_para_lectura(c.id,p_fecha,c.iglesia_id) = p_iglesia_id AND c.activo AND c.fecha_eliminacion IS NULL),
      'miembros_totales', (
        SELECT count(DISTINCT m.persona_id) FROM casa_de_paz_membresia m
        WHERE private.fn_iglesia_cdp_para_lectura(m.casa_de_paz_id,p_fecha,m.iglesia_id) = p_iglesia_id AND private.fn_membresia_cdp_para_lectura(m.casa_de_paz_id,m.fecha_inicio,m.fecha_fin,m.es_principal,p_fecha) AND m.fecha_eliminacion IS NULL
      ),
      'asistencia_promedio', (
        SELECT round(avg(vt.total_asistentes), 1) FROM v_reporte_totales vt
        JOIN casa_de_paz c ON c.id = vt.casa_de_paz_id
        WHERE private.fn_iglesia_cdp_para_lectura(c.id,vt.fecha_reunion,c.iglesia_id) = p_iglesia_id AND vt.fecha_reunion BETWEEN v_mes_desde AND v_mes_hasta
      ),
      'ingresos_mes', (
        SELECT jsonb_agg(jsonb_build_object('moneda', x.moneda_codigo, 'total', x.total))
        FROM (
          SELECT m.codigo AS moneda_codigo, sum(fi.monto) AS total
          FROM finanzas_ingreso fi JOIN moneda m ON m.id = fi.moneda_id
          WHERE private.fn_iglesia_cdp_para_lectura(fi.casa_de_paz_id,fi.fecha,fi.iglesia_id) = p_iglesia_id AND fi.fecha BETWEEN v_mes_desde AND v_mes_hasta AND fi.fecha_eliminacion IS NULL
          GROUP BY m.codigo
        ) x
      )
    ),
    'redes_detalle', (
      WITH asistencia_por_red AS (
        SELECT cdr.red_id, round(avg(vt.total_asistentes), 1) AS asistencia_promedio
        FROM v_reporte_totales vt
        JOIN casa_de_paz c ON c.id = vt.casa_de_paz_id
        JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = vt.casa_de_paz_id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,vt.fecha_reunion) AND cdr.fecha_eliminacion IS NULL
        WHERE private.fn_iglesia_cdp_para_lectura(c.id,vt.fecha_reunion,c.iglesia_id) = p_iglesia_id AND vt.fecha_reunion BETWEEN v_mes_desde AND v_mes_hasta
        GROUP BY cdr.red_id
      )
      SELECT jsonb_agg(jsonb_build_object(
        'id', r.id, 'nombre', r.nombre,
        'cdp', (SELECT count(*) FROM casa_de_paz c JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = c.id
                WHERE cdr.red_id = r.id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,p_fecha) AND cdr.fecha_eliminacion IS NULL
                  AND c.activo AND c.fecha_eliminacion IS NULL),
        'miembros', (
          SELECT count(DISTINCT m.persona_id) FROM casa_de_paz_membresia m
          JOIN casa_de_paz_red cdr ON cdr.casa_de_paz_id = m.casa_de_paz_id
          WHERE cdr.red_id = r.id AND cdr.id = private.fn_relacion_cdp_para_lectura(cdr.casa_de_paz_id,p_fecha) AND cdr.fecha_eliminacion IS NULL
            AND private.fn_membresia_cdp_para_lectura(m.casa_de_paz_id,m.fecha_inicio,m.fecha_fin,m.es_principal,p_fecha) AND m.fecha_eliminacion IS NULL
        ),
        'asistencia_promedio', apr.asistencia_promedio,
        'incompleta', COALESCE(fi.falta_departamentos OR fi.falta_ministerio, false)
      ) ORDER BY r.nombre)
      FROM red r
      LEFT JOIN asistencia_por_red apr ON apr.red_id = r.id
      LEFT JOIN fn_redes_incompletas(p_iglesia_id) fi ON fi.red_id = r.id
      WHERE r.iglesia_id = p_iglesia_id AND r.activo AND r.fecha_eliminacion IS NULL
    ),
    'departamentos_activos', (
      SELECT jsonb_agg(jsonb_build_object('id', d.id, 'nombre', d.nombre) ORDER BY d.nombre)
      FROM departamento d WHERE d.iglesia_id = p_iglesia_id AND d.activo AND d.fecha_eliminacion IS NULL
    ),
    'estados', (SELECT jsonb_agg(to_jsonb(x)) FROM fn_conteo_estados(p_iglesia_id) x),
    'alertas', fn_alertas_supervisor(p_iglesia_id)
  ) INTO v_resultado;

  RETURN v_resultado;
END;
$function$;

-- PROPUESTA LOCAL, NO APLICADA. Conservar tipo, fecha exacta y demás validaciones.

CREATE OR REPLACE FUNCTION public.fn_megafiesta_obtener_o_crear(p_casa_de_paz_id uuid, p_fecha date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_id uuid;
  v_red_id uuid;
  v_evento_id uuid;
  v_tipo_megafiesta_id CONSTANT uuid := '58640324-aa09-4fb2-b581-ddf634c57c12';
BEGIN
  IF NOT fn_puede_reportar_cdp(p_casa_de_paz_id) THEN
    RAISE EXCEPTION 'MEGAFIESTA_SIN_PERMISO: no tenes permiso para reportar en esta Casa de Paz' USING ERRCODE = 'P0001';
  END IF;

  SELECT iglesia_id INTO v_iglesia_id FROM casa_de_paz WHERE id = p_casa_de_paz_id;
  IF v_iglesia_id IS NULL THEN
    RAISE EXCEPTION 'MEGAFIESTA_CDP_INEXISTENTE: la Casa de Paz no existe' USING ERRCODE = 'P0001';
  END IF;

  SELECT private.fn_red_cdp_para_lectura(p_casa_de_paz_id,p_fecha) INTO v_red_id;
  IF v_red_id IS NULL THEN
    RAISE EXCEPTION 'MEGAFIESTA_SIN_RED: esta Casa de Paz no pertenece a ninguna Red activa' USING ERRCODE = 'P0001';
  END IF;

  v_iglesia_id:=private.fn_iglesia_cdp_para_lectura(p_casa_de_paz_id,p_fecha,v_iglesia_id);
  SELECT id INTO v_evento_id FROM evento
    WHERE red_id = v_red_id AND fecha_inicio = p_fecha
      AND tipo_evento_id = v_tipo_megafiesta_id AND fecha_eliminacion IS NULL;
  IF v_evento_id IS NOT NULL THEN
    RETURN v_evento_id;
  END IF;

  BEGIN
    INSERT INTO evento (iglesia_id, red_id, tipo_evento_id, titulo, fecha_inicio, creado_por)
    VALUES (v_iglesia_id, v_red_id, v_tipo_megafiesta_id, 'Megafiesta de Casas de Paz', p_fecha, auth.uid())
    RETURNING id INTO v_evento_id;
  EXCEPTION WHEN unique_violation THEN
    v_iglesia_id:=private.fn_iglesia_cdp_para_lectura(p_casa_de_paz_id,p_fecha,v_iglesia_id);
  SELECT id INTO v_evento_id FROM evento
      WHERE red_id = v_red_id AND fecha_inicio = p_fecha
        AND tipo_evento_id = v_tipo_megafiesta_id AND fecha_eliminacion IS NULL;
  END;

  RETURN v_evento_id;
END;
$function$;
-- Fuente: 14_roles_derivados_cdp.propuesta.sql
-- PROPUESTA LOCAL: conserva controles existentes; excepción acotada a cargo real y administrador autorizado.
CREATE OR REPLACE FUNCTION public.fn_validar_asignacion_rol()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.fecha_eliminacion IS NULL AND NEW.fecha_eliminacion IS NOT NULL
     AND NEW.usuario_id = OLD.usuario_id AND NEW.rol = OLD.rol
     AND NEW.iglesia_id IS NOT DISTINCT FROM OLD.iglesia_id THEN
    RETURN NEW;
  END IF;

  -- Acceso derivado de un cargo real ya vigente; nunca de una marca enviada por el cliente.
  -- El traslado asegura estos roles después de cambiar la sede actual de la casa.
  IF TG_OP = 'INSERT' AND NEW.fecha_eliminacion IS NULL
     AND NEW.rol IN ('LIDER_CDP', 'SUBLIDER_CDP')
     AND private.fn_puede_administrar_sede_grupo(NEW.iglesia_id)
     AND EXISTS (
       SELECT 1 FROM public.casa_de_paz_cargo cc
       JOIN public.casa_de_paz c ON c.id = cc.casa_de_paz_id
       JOIN public.persona p ON p.id = cc.persona_id
       JOIN public.cargo ca ON ca.id = cc.cargo_id
       WHERE p.usuario_id = NEW.usuario_id AND p.fecha_eliminacion IS NULL
         AND c.iglesia_id = NEW.iglesia_id AND c.activo AND c.fecha_eliminacion IS NULL
         AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
         AND ca.codigo = NEW.rol::text
     ) THEN
    RETURN NEW;
  END IF;

  IF NEW.usuario_id = auth.uid() THEN
    RAISE EXCEPTION 'ROL_AUTOASIGNACION: un usuario no puede asignarse un rol a si mismo'
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'SUPER_ADMIN' AND NOT fn_es_super_admin_principal() THEN
    RAISE EXCEPTION 'SUPER_ADMIN_SOLO_PRINCIPAL: solo el Super Admin principal puede crear, editar o quitar otro Super Admin'
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'PASTOR' AND NOT fn_es_super_admin() THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: solo un SUPER_ADMIN puede asignar el rol PASTOR'
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'SUPERVISOR_VISION_ACCION' AND NOT (
    fn_es_super_admin() OR fn_es_pastor_en(NEW.iglesia_id)
    OR EXISTS (SELECT 1 FROM iglesia x WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id) AND fn_es_pastor_en(x.id))
  ) THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: se requiere ser PASTOR de la iglesia % para asignar SUPERVISOR_VISION_ACCION', NEW.iglesia_id
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol = 'LIDER_RED' AND NOT (
    fn_es_super_admin() OR fn_es_operativo_en(NEW.iglesia_id) OR fn_es_pastor_en(NEW.iglesia_id)
    OR EXISTS (SELECT 1 FROM iglesia x WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id)
                 AND (fn_es_operativo_en(x.id) OR fn_es_pastor_en(x.id)))
  ) THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: se requiere ser Pastor o Supervisor en la iglesia % para asignar %', NEW.iglesia_id, NEW.rol
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.rol IN ('LIDER_CDP', 'SUBLIDER_CDP') AND NOT (
    fn_es_super_admin() OR fn_es_operativo_en(NEW.iglesia_id) OR fn_es_pastor_en(NEW.iglesia_id) OR fn_es_lider_de_red_en_iglesia(NEW.iglesia_id)
    OR EXISTS (SELECT 1 FROM iglesia x WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id)
                 AND (fn_es_operativo_en(x.id) OR fn_es_pastor_en(x.id) OR fn_es_lider_de_red_en_iglesia(x.id)))
  ) THEN
    RAISE EXCEPTION 'ROL_NIVEL_SUPERIOR: se requiere ser Pastor, Supervisor o Lider de Red en la iglesia % para asignar %', NEW.iglesia_id, NEW.rol
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.iglesia_id IS NOT NULL AND NEW.iglesia_id NOT IN (SELECT fn_mis_iglesias())
     AND NOT EXISTS (
       SELECT 1 FROM iglesia x
       WHERE fn_son_madre_satelite_vigente(NEW.iglesia_id, x.id) AND x.id IN (SELECT fn_mis_iglesias())
     ) THEN
    RAISE EXCEPTION 'ROL_FUERA_DE_ALCANCE: la iglesia % no esta entre sus iglesias accesibles', NEW.iglesia_id
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$
;
-- Fuente: 15_personas_grupo.propuesta.sql
-- PROPUESTA LOCAL: elegibilidad por grupo; no amplía autoridad del actor ni crea membresías.
CREATE OR REPLACE FUNCTION public.fn_validar_asistencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_tiene_fecha BOOLEAN;
  v_iglesia_persona UUID;
BEGIN
  SELECT fecha_nacimiento IS NOT NULL, iglesia_id INTO v_tiene_fecha, v_iglesia_persona
  FROM persona WHERE id = NEW.persona_id;

  IF v_iglesia_persona IS DISTINCT FROM NEW.iglesia_id
     AND NOT private.fn_son_del_mismo_grupo(v_iglesia_persona, NEW.iglesia_id) THEN
    RAISE EXCEPTION 'ASISTENCIA_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia %',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  IF NOT v_tiene_fecha AND NEW.es_menor IS NULL THEN
    RAISE EXCEPTION 'ASISTENCIA_EDAD_INDEFINIDA: la persona % no tiene fecha de nacimiento; indique es_menor',
      NEW.persona_id USING ERRCODE = 'P0001';
  END IF;

  IF NOT NEW.confirmado_manualmente THEN
    NEW.es_visita := NOT EXISTS (
      SELECT 1 FROM casa_de_paz_membresia m
      JOIN casa_de_paz_reporte r ON r.id = NEW.reporte_id
      WHERE m.persona_id = NEW.persona_id AND m.casa_de_paz_id = r.casa_de_paz_id
        AND m.fecha_fin IS NULL AND m.fecha_eliminacion IS NULL
    );
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fn_validar_cdp_cargo()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_codigo VARCHAR;
  v_iglesia_persona UUID;
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.fecha_eliminacion IS NULL AND NEW.fecha_eliminacion IS NOT NULL
     AND NEW.casa_de_paz_id = OLD.casa_de_paz_id AND NEW.cargo_id = OLD.cargo_id
     AND NEW.persona_id = OLD.persona_id AND NEW.iglesia_id = OLD.iglesia_id THEN
    RETURN NEW;
  END IF;

  SELECT codigo INTO v_codigo FROM cargo WHERE id = NEW.cargo_id;

  SELECT iglesia_id INTO v_iglesia_persona FROM persona WHERE id = NEW.persona_id;
  IF v_iglesia_persona IS DISTINCT FROM NEW.iglesia_id
     AND NOT private.fn_son_del_mismo_grupo(v_iglesia_persona, NEW.iglesia_id) THEN
    RAISE EXCEPTION 'CDP_CARGO_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia % de esta casa de paz',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  IF v_codigo IN ('LIDER_CDP', 'ANFITRION') AND NEW.fecha_fin IS NULL THEN
    IF EXISTS (
      SELECT 1 FROM casa_de_paz_cargo cc
      WHERE cc.casa_de_paz_id = NEW.casa_de_paz_id AND cc.cargo_id = NEW.cargo_id
        AND cc.fecha_fin IS NULL AND cc.fecha_eliminacion IS NULL
        AND cc.id <> COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::uuid)
    ) THEN
      RAISE EXCEPTION 'CDP_CARGO_DUPLICADO: la casa de paz % ya tiene un % vigente', NEW.casa_de_paz_id, v_codigo
        USING ERRCODE = 'P0001';
    END IF;
  END IF;
  -- SUBLIDER_CDP no tiene limite: de 0 a infinito
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fn_validar_casa_de_paz_membresia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_iglesia_persona UUID;
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.fecha_eliminacion IS NULL AND NEW.fecha_eliminacion IS NOT NULL
     AND NEW.casa_de_paz_id = OLD.casa_de_paz_id AND NEW.persona_id = OLD.persona_id
     AND NEW.iglesia_id = OLD.iglesia_id THEN
    RETURN NEW;
  END IF;

  SELECT iglesia_id INTO v_iglesia_persona FROM persona WHERE id = NEW.persona_id;
  IF v_iglesia_persona IS DISTINCT FROM NEW.iglesia_id
     AND NOT private.fn_son_del_mismo_grupo(v_iglesia_persona, NEW.iglesia_id) THEN
    RAISE EXCEPTION 'MEMBRESIA_IGLESIA_DISTINTA: la persona % no pertenece a la iglesia %',
      NEW.persona_id, NEW.iglesia_id USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fn_buscar_personas_reporte(p_iglesia_id uuid, p_texto text, p_edad_minima integer DEFAULT NULL::integer, p_cdp_id uuid DEFAULT NULL::uuid, p_limite integer DEFAULT 10)
 RETURNS TABLE(id uuid, nombre_completo text, edad integer, estado_sigla text, telefono text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_tokens TEXT[];
  v_red_id UUID;
  v_count INT;
BEGIN
  IF auth.uid() IS NULL OR p_iglesia_id IS NULL OR p_iglesia_id NOT IN (SELECT fn_mis_iglesias()) THEN
    RAISE EXCEPTION 'IGLESIA_FUERA_DE_ALCANCE' USING ERRCODE = 'P0001';
  END IF;

  IF p_cdp_id IS NOT NULL AND NOT EXISTS(
    SELECT 1 FROM public.casa_de_paz c
    WHERE c.id=p_cdp_id AND c.activo AND c.fecha_eliminacion IS NULL
      AND private.fn_son_del_mismo_grupo(c.iglesia_id,p_iglesia_id)
      AND (public.fn_puede_reportar_cdp(c.id) OR public.fn_puede_ver_cdp(c.id))
  ) THEN RAISE EXCEPTION 'CDP_FUERA_DE_ALCANCE'; END IF;
  p_limite:=least(greatest(coalesce(p_limite,10),1),50);

  v_tokens := regexp_split_to_array(btrim(coalesce(p_texto, '')), '\s+');
  IF v_tokens IS NULL OR array_length(v_tokens, 1) IS NULL OR v_tokens[1] = '' THEN
    RETURN;
  END IF;

  -- Nivel 1: dentro de la Casa de Paz activa.
  IF p_cdp_id IS NOT NULL THEN
    RETURN QUERY
    SELECT p.id, fn_nombre_completo(p),
           COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
           (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
             WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
           (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
             WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
    FROM persona p
    JOIN casa_de_paz_membresia cm
      ON cm.persona_id = p.id AND cm.casa_de_paz_id = p_cdp_id
      AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
    WHERE private.fn_son_del_mismo_grupo(p.iglesia_id,p_iglesia_id) AND p.fecha_eliminacion IS NULL
      AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
           OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
      AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
    ORDER BY p.primer_apellido, p.primer_nombre
    LIMIT p_limite;

    GET DIAGNOSTICS v_count = ROW_COUNT;
    IF v_count > 0 THEN RETURN; END IF;

    -- Nivel 2: toda la Red de esa Casa de Paz.
    SELECT red_id INTO v_red_id FROM casa_de_paz_red
      WHERE casa_de_paz_id = p_cdp_id AND fecha_fin IS NULL AND fecha_eliminacion IS NULL
      LIMIT 1;

    IF v_red_id IS NOT NULL THEN
      RETURN QUERY
      SELECT p.id, fn_nombre_completo(p),
             COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
             (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
               WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
             (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
               WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
      FROM persona p
      JOIN casa_de_paz_membresia cm
        ON cm.persona_id = p.id
        AND cm.es_principal AND cm.fecha_fin IS NULL AND cm.fecha_eliminacion IS NULL
      JOIN casa_de_paz_red cr
        ON cr.casa_de_paz_id = cm.casa_de_paz_id
        AND cr.red_id = v_red_id AND cr.fecha_fin IS NULL AND cr.fecha_eliminacion IS NULL
      WHERE private.fn_son_del_mismo_grupo(p.iglesia_id,p_iglesia_id) AND p.fecha_eliminacion IS NULL
        AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
             OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
        AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
      ORDER BY p.primer_apellido, p.primer_nombre
      LIMIT p_limite;

      GET DIAGNOSTICS v_count = ROW_COUNT;
      IF v_count > 0 THEN RETURN; END IF;
    END IF;
  END IF;

  -- Nivel 3: toda la iglesia.
  RETURN QUERY
  SELECT p.id, fn_nombre_completo(p),
         COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
         (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
           WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
         (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
           WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
  FROM persona p
  WHERE p.iglesia_id = p_iglesia_id AND p.fecha_eliminacion IS NULL
    AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
         OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
    AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
  ORDER BY p.primer_apellido, p.primer_nombre
  LIMIT p_limite;

  GET DIAGNOSTICS v_count = ROW_COUNT;
  IF v_count > 0 THEN RETURN; END IF;

  -- Nivel 4: todas las demás sedes del grupo, sin elegir una única pareja.
  IF EXISTS(SELECT 1 FROM iglesia i WHERE i.id<>p_iglesia_id
    AND private.fn_son_del_mismo_grupo(i.id,p_iglesia_id)) THEN
    RETURN QUERY
    SELECT p.id, fn_nombre_completo(p),
           COALESCE(CASE WHEN p.fecha_nacimiento IS NOT NULL THEN EXTRACT(YEAR FROM age(p.fecha_nacimiento))::INT END, p.edad_aproximada),
           (SELECT e.sigla::TEXT FROM persona_estado pe JOIN estado e ON e.id = pe.estado_id
             WHERE pe.persona_id = p.id AND pe.fecha_fin IS NULL AND pe.fecha_eliminacion IS NULL LIMIT 1),
           (SELECT t.numero::TEXT FROM telefono_asignacion ta JOIN telefono t ON t.id = ta.telefono_id
             WHERE ta.persona_id = p.id AND ta.es_principal AND ta.fecha_eliminacion IS NULL LIMIT 1)
    FROM persona p
    WHERE p.iglesia_id<>p_iglesia_id AND private.fn_son_del_mismo_grupo(p.iglesia_id,p_iglesia_id) AND p.fecha_eliminacion IS NULL
      AND (p_edad_minima IS NULL OR p.fecha_nacimiento IS NULL
           OR EXTRACT(YEAR FROM age(p.fecha_nacimiento)) >= p_edad_minima)
      AND (SELECT bool_and(fn_nombre_completo(p) ILIKE '%' || t || '%') FROM unnest(v_tokens) AS t)
    ORDER BY p.primer_apellido, p.primer_nombre
    LIMIT p_limite;
  END IF;
END;
$function$;
-- Fuente: 16_contexto_reporte.propuesta.sql
-- PROPUESTA LOCAL: contexto de nuevas cargas; nunca reescribe reportes existentes.
CREATE OR REPLACE FUNCTION public.fn_sede_reporte_cdp(p_cdp_id uuid,p_fecha date)
RETURNS uuid LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_sede uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT public.fn_puede_reportar_cdp(p_cdp_id) THEN RAISE EXCEPTION 'REPORTE_SIN_PERMISO';END IF;
  IF p_fecha IS NULL OR NOT isfinite(p_fecha) THEN RAISE EXCEPTION 'REPORTE_FECHA_INVALIDA';END IF;
  SELECT private.fn_iglesia_cdp_para_lectura(c.id,p_fecha,c.iglesia_id) INTO v_sede
  FROM public.casa_de_paz c WHERE c.id=p_cdp_id AND c.activo AND c.fecha_eliminacion IS NULL;
  IF v_sede IS NULL THEN RAISE EXCEPTION 'REPORTE_SIN_PERIODO_HISTORICO';END IF;
  IF v_sede NOT IN(SELECT public.fn_mis_iglesias()) THEN RAISE EXCEPTION 'REPORTE_SEDE_FUERA_DE_ALCANCE';END IF;
  RETURN v_sede;
END $$;
REVOKE ALL ON FUNCTION public.fn_sede_reporte_cdp(uuid,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.fn_sede_reporte_cdp(uuid,date) TO authenticated;

CREATE OR REPLACE FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF EXISTS(SELECT 1 FROM public.casa_de_paz_traslado t WHERE t.casa_de_paz_id=NEW.casa_de_paz_id)
    AND NEW.iglesia_id IS DISTINCT FROM private.fn_iglesia_cdp_para_lectura(NEW.casa_de_paz_id,NEW.fecha_reunion,NEW.iglesia_id)
  THEN RAISE EXCEPTION 'REPORTE_SEDE_NO_CORRESPONDE_A_FECHA';END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER trg_sede_nuevo_reporte_trasladado BEFORE INSERT ON public.casa_de_paz_reporte
FOR EACH ROW EXECUTE FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado();
NOTIFY pgrst, 'reload schema';
