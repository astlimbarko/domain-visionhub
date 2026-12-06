// Helper de filtrado por fecha para las planillas de Afirmación. Vive fuera
// del componente para que el archivo del filtro solo exporte componentes
// (regla de Fast Refresh del proyecto).
export interface RangoFechas {
  desde: string;
  hasta: string;
}

/** Devuelve los registros cuya `fecha` cae dentro del rango (inclusive). */
export function filtrarPorFecha<T extends { fecha: string }>(registros: T[], rango: RangoFechas | null): T[] {
  if (!rango) return registros;
  return registros.filter((r) => r.fecha >= rango.desde && r.fecha <= rango.hasta);
}
