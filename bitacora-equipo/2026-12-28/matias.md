# Matías — 2026-12-28

- [x] Acomodé los filtros de Auditoría (Depuración): el buscador y sus sugerencias tienen espacio propio y los filtros Red/Líder ya no lo aplastan; historial ordenado en computadora y móvil (verificado a 1280, 768 y 360 px).
- [x] Deploy a producción (app.somoscdv.com) con release segura: bundle `index-B5I9orXd.js` y chunk de Depuración actualizados, rutas SPA 200 y hash de `index.html` verificado.
- [x] En Depuración, header, menú hamburguesa y sidebar quedaron blancos también para Super Admin (antes heredaban el tema oscuro y el título no se diferenciaba); deployado (`index-DEJZU_vg.js`) y `index.html` con `Cache-Control: no-cache`.
- [x] En el selector de rol, la tarjeta Depuración muestra solo "Depuración" (y "Administrador de Depuración" cuando corresponde), sin listar iglesias.
- [x] En Depuración › Accesos, un administrador delegado ve solo las asignaciones que creó y no puede ver ni revocar las del Super Admin; el Super Admin sigue viendo todas. Regla aplicada en RLS, directorio y RPC de asignar/revocar (`harness/11-esquema-bd/sql/131_cleandb_visibilidad_accesos.sql`).
- [x] Migración 131 aplicada en Supabase producción y verificada en transacción: delegada y delegado ven 0 asignaciones del Super Admin, Super Admin ve las 3 reales, las ocultas no se pueden revocar ni pisar, y las propias sí.
- [x] Frontend compilado con las variables reales y deployado a producción (`app.somoscdv.com`): bundle `index-BhTgpXTz.js`, `index.html` con hash verificado, assets y rutas SPA 200.
- [x] Tarjeta de Depuración verificada en producción con Playwright (delegado, Super Admin y usuario con alcance): sin listado de iglesias y subtítulo correcto.
- [x] Entradas en `/avances` agregadas y aplicadas (`20261228160000_avances_depuracion_accesos.sql`): tarjeta de Depuración y visibilidad de asignaciones.
- [ ] Falta: registrar/actualizar Jira (sin acceso a Atlassian desde esta sesión).
- [x] Diagnostiqué la regresión reportada tras la visibilidad de Accesos: en producción Jaqueline y Mattias (admins delegados) siguen con `admin=true` y alcances correctos; un usuario delegado no-admin también recibe alcance y puede consultar Auditoría/Personas por RPC.
- [x] Encontré y corregí una regresión real de la 131: la policy `cleandb_identity_church_read` leía `cleandb_access_assignments` directo y quedaba bloqueada por la nueva RLS para el asignado. Migración `132_cleandb_fix_identity_policy_scope.sql` aplicada en prod (policy pasa a validar alcance por `effective_scopes()` SECURITY DEFINER).
- [x] Entrada de corrección en `/avances` aplicada (`20261228170000_cleandb_fix_identity_policy_scope.sql` no; avance insertado por SQL) para el acceso a Depuración de usuarios delegados.
- [ ] Falta: confirmar con el usuario el caso exacto donde "desapareció" Accesos/Auditoría (no se reprodujo con contextos reales de Jaqueline/Mattias ni con simulación de asignación delegado→no-admin). Registrar Jira cuando haya acceso.
- [x] Menú hamburguesa (Depuración): quité la línea divisoria sobre la sección Depuración y ajusté el espaciado para que las secciones se vean más naturales.
