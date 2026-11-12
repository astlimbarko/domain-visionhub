-- Copia de solo lectura del helper actual para las pruebas aisladas.
CREATE OR REPLACE FUNCTION private.fn_estructura_exigir_otp(p_iglesia_id uuid, p_codigo text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_otp_requerido boolean;
  v_obligatorio boolean;
begin
  select eo.otp_requerido
  into v_otp_requerido
  from public.estructura_organigrama eo
  where eo.iglesia_id = p_iglesia_id;

  -- KAN-182: Lider/Supervisor de Red (ni Pastor, ni Supervisor, ni Super
  -- Admin) siempre necesitan OTP, sin importar el switch de la iglesia --
  -- ese switch solo lo pueden ver/tocar los roles de nivel superior.
  v_obligatorio := coalesce(v_otp_requerido, false)
    or not (
      public.fn_es_super_admin()
      or public.fn_es_pastor_en(p_iglesia_id)
      or public.fn_es_operativo_en(p_iglesia_id)
    );

  if v_obligatorio
     and not public.fn_verificar_otp(p_codigo) then
    raise exception 'OTP_ESTRUCTURA_INVALIDO'
      using errcode = 'P0001';
  end if;
end;
$function$
;
