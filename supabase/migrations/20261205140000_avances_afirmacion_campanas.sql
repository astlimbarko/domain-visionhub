-- Avances (KAN-388) -- la sección "Eventos" de Afirmación pasa a llamarse
-- "Campañas", con tabla propia `campana_afirmacion`. Se agrega junto con el
-- merge/deploy de la funcionalidad, no antes.
INSERT INTO avance (tipo, area, titulo, descripcion, alcance_codigo, fecha_publicacion) VALUES
(
  'TERMINADO', 'Afirmación',
  'La sección "Eventos" de Afirmación ahora se llama "Campañas"',
  'En Afirmación, la sección antes llamada "Eventos" ahora es "Campañas". Una campaña agrupa los registros de un período (por ejemplo "Bautismo Global") para verlos y filtrarlos juntos. La encontrás en el menú de Afirmación, y el selector "Campaña:" aparece en las pestañas Registro de Altar, RSIL, Bautismo y Membresía.',
  'AFIRMACION', now()
);
