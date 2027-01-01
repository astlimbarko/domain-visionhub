/** Día civil de participación en Bolivia; auditoría conserva su instante UTC. */
export const ZONA_BOLIVIA = 'America/La_Paz';

export function fechaBolivia(ahora = new Date()): string {
  const partes = new Intl.DateTimeFormat('en-US', {
    timeZone: ZONA_BOLIVIA, year: 'numeric', month: '2-digit', day: '2-digit',
  }).formatToParts(ahora);
  const valor = (tipo: string) => partes.find((p) => p.type === tipo)!.value;
  return `${valor('year')}-${valor('month')}-${valor('day')}`;
}

/** Desplaza un día civil, sin depender de la zona del equipo. */
export function desplazarFecha(fecha: string, dias: number): string {
  const d = new Date(`${fecha}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + dias);
  return d.toISOString().slice(0, 10);
}

export function horaBolivia(instante: string): string {
  return new Date(instante).toLocaleTimeString('es-BO', {
    timeZone: ZONA_BOLIVIA, hour: '2-digit', minute: '2-digit',
  });
}

export function rangoBolivia(preset: string, ahora = new Date()): { desde: string; hasta: string } | null {
  const hoy = fechaBolivia(ahora);
  switch (preset) {
    case 'HOY': return { desde: hoy, hasta: hoy };
    case 'AYER': {
      const ayer = desplazarFecha(hoy, -1);
      return { desde: ayer, hasta: ayer };
    }
    case 'ULTIMOS_7': return { desde: desplazarFecha(hoy, -6), hasta: hoy };
    case 'ESTE_MES': return { desde: `${hoy.slice(0, 7)}-01`, hasta: hoy };
    default: return null;
  }
}
