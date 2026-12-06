INSERT INTO avance (tipo, area, titulo, descripcion, alcance_codigo, fecha_publicacion) VALUES
(
  'TERMINADO', 'Membresía',
  'Nuevos estados para Casa de Paz y reglas automáticas de altar/asistencia',
  'Se agregaron estados para Casa de Paz (Nuevo Convertido CdP y Reconciliado CdP). Cuando una persona pasa por altar en Afirmación o por reporte de Casa de Paz, el estado se actualiza según corresponda. Si vuelve a asistir, avanza hasta Creyente; si falta 2 reuniones seguidas, pasa a Simpatizante.',
  'GLOBAL', now()
);
