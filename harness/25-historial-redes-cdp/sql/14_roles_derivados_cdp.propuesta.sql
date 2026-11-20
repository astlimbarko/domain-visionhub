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

