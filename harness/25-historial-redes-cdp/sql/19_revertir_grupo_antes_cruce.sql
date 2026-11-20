-- SOLO psql y antes de cualquier traslado entre sedes. Revisión humana requerida.
-- No revierte mudanzas, personas, cargos, reportes ni asistencias.
\set ON_ERROR_STOP on
BEGIN;
DO $$BEGIN
 IF EXISTS(SELECT 1 FROM public.casa_de_paz_traslado WHERE iglesia_origen_id<>iglesia_destino_id)
 THEN RAISE EXCEPTION 'REVERSION_BLOQUEADA_HAY_TRASLADO_ENTRE_SEDES';END IF;
END$$;
\ir 18_originales_antes_grupo.sql
DROP TRIGGER trg_sede_nuevo_reporte_trasladado ON public.casa_de_paz_reporte;
DROP FUNCTION private.fn_validar_sede_nuevo_reporte_trasladado();
DROP FUNCTION public.fn_sede_reporte_cdp(uuid,date);
DROP FUNCTION public.fn_cargos_cdp_sede_grupo(uuid);
DROP FUNCTION private.fn_iglesia_cdp_para_lectura(uuid,date,uuid);
DROP FUNCTION public.fn_destinos_traslado_cdp(uuid);
DROP FUNCTION private.fn_contexto_otp_traslado(uuid,uuid);
DROP POLICY pol_traslado_lectura_administrativa ON public.casa_de_paz_traslado;
CREATE POLICY pol_traslado_lectura_administrativa ON public.casa_de_paz_traslado
FOR SELECT TO authenticated USING(public.fn_es_super_admin() OR public.fn_es_pastor_en(iglesia_id) OR public.fn_es_operativo_en(iglesia_id));
DROP FUNCTION public.fn_puede_administrar_sede_grupo(uuid);
DROP FUNCTION private.fn_puede_administrar_sede_grupo(uuid);
DROP FUNCTION private.fn_son_del_mismo_grupo(uuid,uuid);
DROP FUNCTION private.fn_grupo_administrativo_vigente(uuid);
ALTER TABLE public.casa_de_paz_traslado DROP COLUMN iglesia_origen_id,DROP COLUMN iglesia_destino_id,DROP COLUMN grupo_administrativo_id;
NOTIFY pgrst,'reload schema';
COMMIT;
