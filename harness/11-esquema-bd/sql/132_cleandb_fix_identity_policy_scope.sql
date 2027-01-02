BEGIN;

-- Corrige regresión de la migración 131: la policy de lectura de solicitudes
-- de identidad consultaba cleandb_access_assignments directo y quedaba sujeta
-- a la RLS nueva (que solo deja ver filas asignadas por el propio admin).
-- Un usuario con acceso delegado no podía leer su propia asignación y la
-- policy rechazaba la fila. Se reemplaza por verificación de alcance vía
-- effective_scopes() (SECURITY DEFINER), que ya representa el acceso real.

DROP POLICY IF EXISTS cleandb_identity_church_read ON public.cleandb_identity_requests;
CREATE POLICY cleandb_identity_church_read ON public.cleandb_identity_requests
FOR SELECT TO authenticated USING (
  EXISTS (
    SELECT 1
    FROM cleandb_private.effective_scopes() s
    WHERE s.iglesia_id = cleandb_identity_requests.iglesia_id
      AND s.red_id IS NULL
  )
);

NOTIFY pgrst, 'reload schema';

COMMIT;
