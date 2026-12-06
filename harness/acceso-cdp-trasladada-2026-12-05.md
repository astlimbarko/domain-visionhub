# Acceso a una Casa de Paz trasladada

## Problema reproducido en V1

Después del traslado de una Casa de Paz de Cuarto Anillo a Montero, una cuenta
de sublíder conservaba la iglesia anterior por identidad y roles históricos.
Su cargo vigente se resolvía en Montero. La sesión elegía Cuarto Anillo y
mostraba que no tenía rol asignado, aunque la cuenta y el cargo seguían activos.

Había además un error independiente al construir el panel de sublíder:
`fn_dashboard_lider_cdp` consultaba `fn_ingresos_cdp` antes de que el wrapper
de sublíder quitara el campo de ofrendas. Cuando no tenía permiso financiero,
esa consulta lanzaba `CDP_FUERA_DE_ALCANCE` y fallaba el panel completo.

## Corrección aplicada solamente en Supabase

- `fn_mis_iglesias_detalle` devuelve destinos operativos reales cuando existe
  alguno. Para los cargos de CdP y red usa la sede actual de la entidad,
  conservando el inventario completo de Super Admin y el comportamiento de
  cuentas sin ningún panel. No cambia `fn_mis_iglesias`, RLS, cargos, identidad
  ni membresías: no concede ni elimina permisos de datos.
- `fn_dashboard_lider_cdp` consulta ingresos únicamente si
  `fn_puede_ver_ingresos_cdp` lo permite. El wrapper de sublíder mantiene sus
  restricciones y no se habilitan permisos financieros.
- Frontend V1 y V2 sin cambios.

## Validación

- Se reprodujo visualmente en V1 publicado el mensaje sin rol en Cuarto Anillo.
- Se restableció a petición del usuario la contraseña temporal de la cuenta
  afectada, usando Auth Admin y el mismo indicador de contraseña temporal de
  la función existente. No se invocó el endpoint de notificación por correo.
  El correo, contraseña y claves no se guardan en el repositorio.
- Antes de aplicar la migración se probaron 19 cuentas representativas en una
  transacción revertida. Se conservaron todos los alcances de autorización;
  los contextos devueltos coincidieron con los cargos vigentes esperados.
- Como `authenticated`, la cuenta afectada recibe Montero, su panel retorna
  correctamente, el permiso financiero sigue en falso y no aparecen ingresos.
- Se repitió el ingreso real en V1 publicado: apareció el perfil de sublíder
  de la Casa de Paz correcta en la red Daniel, Montero, con su menú operativo.
  Se pospuso el cambio de contraseña para dejarlo al titular y se cerró la
  sesión de prueba. No se enviaron reportes ni se alteraron datos del grupo.

## Recuperación y seguimiento

`supabase/rollback_acceso_cdp_trasladada.sql` conserva las definiciones anteriores;
no se ejecutó. `supabase/test_contextos_traslado.sql` documenta la regresión.
La fecha del nombre del documento es la fecha local de Bolivia; el historial
de migraciones utiliza UTC.

La consulta de Jira ya había fallado con 403 por aplicación no instalada.
No se registró ni actualizó un ticket mediante ese conector.
