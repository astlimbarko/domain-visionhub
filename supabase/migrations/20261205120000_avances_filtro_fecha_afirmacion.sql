-- Avances (KAN-388) -- filtro por fecha en las planillas de Registro de
-- Afirmación (Altar, RSIL, Bautismo y Membresía Nuevos). Se agrega junto con
-- el merge/deploy de la funcionalidad, no antes: si todavía no se publica,
-- la entrada no debe verse en /avances.
INSERT INTO avance (tipo, area, titulo, descripcion, alcance_codigo, fecha_publicacion) VALUES
(
  'TERMINADO', 'Afirmación',
  'Filtrar por fecha las planillas de Altar, RSIL, Bautismo y Membresía',
  'En las pestañas "Registro" de Altar, RSIL, Bautismo y Membresía (Nuevos) ahora podés elegir un rango de fechas: Hoy, Ayer, Últimos 7 días, Este mes o uno personalizado. La lista, los totales y el archivo que exportás se ajustan al rango elegido; con "Todas las fechas" ves todo como antes.',
  'AFIRMACION', now()
);
