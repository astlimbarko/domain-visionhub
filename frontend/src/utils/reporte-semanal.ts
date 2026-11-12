import { finSemanaISO, inicioSemanaISO, rangoSemanaBreve } from './calendario-fechas';

export interface ReporteSemana {
  id: string;
  fecha_reunion: string;
  reunion_no_realizada: boolean;
  evento_megafiesta_id: string | null;
}

export interface ContextoReporteSemana {
  excluirIds?: readonly string[];
  fechaOriginal?: string;
}

/** La fecha es de celebración, nunca de carga. */
export function seleccionarConflictosSemana(
  registros: readonly ReporteSemana[], fecha: string, contexto: ContextoReporteSemana = {},
): ReporteSemana[] {
  const desde = inicioSemanaISO(fecha);
  const hasta = finSemanaISO(fecha);
  return registros.filter((r) =>
    !contexto.excluirIds?.includes(r.id) && r.fecha_reunion >= desde && r.fecha_reunion <= hasta,
  );
}

export function conflictoSemanaBloqueante(
  conflictos: readonly ReporteSemana[], fecha: string, contexto: ContextoReporteSemana = {},
): boolean {
  const conservaSemana = !!contexto.fechaOriginal && inicioSemanaISO(contexto.fechaOriginal) === inicioSemanaISO(fecha);
  // Corregir contenido histórico no debe aumentar colisiones existentes.
  return conflictos.some((r) => r.fecha_reunion === fecha || !conservaSemana);
}

export function mensajeConflictoSemana(fecha: string): string {
  return `Ya hay un reporte para la semana del ${rangoSemanaBreve(fecha)}. Revisá el existente o corregí la fecha real de celebración.`;
}

export function esErrorConflictoSemana(error: unknown): boolean {
  return typeof error === 'object' && error !== null && 'message' in error &&
    typeof error.message === 'string' && error.message.includes('REPORTE_SEMANA_OCUPADA');
}
