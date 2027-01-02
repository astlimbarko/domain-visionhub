-- Avances (KAN-388) -- correcciones de Depuración: tarjeta del selector de rol
-- y visibilidad de asignaciones en Accesos. Se agrega junto con el deploy.
INSERT INTO avance (tipo, area, titulo, descripcion, alcance_codigo, fecha_publicacion) VALUES
(
  'CORRECCION',
  'Depuración',
  'La tarjeta de Depuración ya no muestra un listado de iglesias',
  'En la pantalla donde elegís tu rol, la tarjeta "Depuración" ahora muestra solo ese nombre (y "Administrador de Depuración" si tu cuenta administra el área). Antes debajo aparecía una lista de iglesias que no hacía falta. Tocá la tarjeta para entrar.',
  'GLOBAL',
  now()
),
(
  'CORRECCION',
  'Depuración',
  'En Depuración, cada administrador delegado ve solo las asignaciones que creó',
  'En Depuración › Accesos, si administrás las asignaciones de acceso, ahora ves únicamente las que asignaste vos: las que hizo un Super Admin quedan ocultas y no se pueden revocar desde tu cuenta. El Super Admin sigue viendo todas, incluidas las que crean los administradores delegados.',
  'GLOBAL',
  now()
);
