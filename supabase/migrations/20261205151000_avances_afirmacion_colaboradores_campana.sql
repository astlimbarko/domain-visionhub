-- Avances (KAN-388) -- colaboradores temporales asignados a una campaña.
-- Se agrega junto con el merge/deploy de la funcionalidad, no antes.
INSERT INTO avance (tipo, area, titulo, descripcion, alcance_codigo, fecha_publicacion) VALUES
(
  'TERMINADO', 'Afirmación',
  'Los colaboradores temporales pueden quedar asignados a una campaña',
  'Al generar un código de colaborador en Afirmación, el líder puede elegir la campaña en la que va a trabajar. Quien entra con ese código queda en esa campaña: sus registros se guardan ahí y la campaña aparece fija (no la puede cambiar). En el detalle de la campaña se ve el equipo asignado.',
  'AFIRMACION', now()
);
