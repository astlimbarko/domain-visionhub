import { fechaBolivia, horaBolivia, ZONA_BOLIVIA } from './fecha-bolivia';
import { calcularEdad } from './edad';
import type { RegistroProcesoAfirmacion } from '@/services/afirmacion.service';

// jsPDF se importa DINÁMICAMENTE dentro del export (no al tope): es una librería
// pesada y, al ser las puertas lazy, cargarla en el módulo engordaba el chunk de
// Altar/Bautismo/RSIL y los hacía lentos al abrir. Así solo se baja al tocar PDF.

// Export de la pestaña "Registro" de las puertas (Altar / Bautismo / RSIL).
// Formato simple = lo que ya muestra la tabla (pedido del owner 2026-10-09).
const COLUMNAS = ['N°', 'Nombre completo', 'Edad', 'Teléfono', 'Fecha', 'Hora', 'Colaborador', 'Quién lo invitó', 'Red'];

function fechaCorta(iso: string | null): string {
  if (!iso) return '—';
  return new Date(`${iso}T00:00:00`).toLocaleDateString('es-BO');
}
function horaDe(creacion: string): string {
  return new Date(creacion).toLocaleTimeString('es-BO', { hour: '2-digit', minute: '2-digit' });
}
function fechaLarga(d: Date, diaBolivia: boolean): string {
  return d.toLocaleDateString('es-BO', { day: 'numeric', month: 'long', year: 'numeric', ...(diaBolivia ? { timeZone: ZONA_BOLIVIA } : {}) });
}

function ordenarAlfabetico(r: RegistroProcesoAfirmacion[]): RegistroProcesoAfirmacion[] {
  return [...r].sort((a, b) => a.nombre_completo.localeCompare(b.nombre_completo, 'es'));
}

function aFila(r: RegistroProcesoAfirmacion, i: number, diaBolivia: boolean): string[] {
  return [
    String(i + 1),
    r.nombre_completo,
    r.fecha_nacimiento ? String(calcularEdad(r.fecha_nacimiento)) : '—',
    r.telefono ?? '—',
    fechaCorta(r.fecha),
    diaBolivia ? horaBolivia(r.fecha_creacion) : horaDe(r.fecha_creacion),
    r.registrado_por_nombre ?? '—',
    r.invitado_por ?? '—',
    r.red_nombre ?? '—',
  ];
}

function nombreArchivo(proceso: string, diaBolivia: boolean): string {
  const hoy = diaBolivia ? fechaBolivia() : new Date().toISOString().slice(0, 10);
  const limpio = proceso.normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-zA-Z0-9]+/g, '-').replace(/^-|-$/g, '');
  return `Registro_${limpio}_${hoy}`;
}

/** Descarga un Blob con un nombre de archivo explícito (método estándar). */
function descargarArchivo(blob: Blob, nombre: string): void {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = nombre;
  a.rel = 'noopener';
  a.style.display = 'none';
  document.body.appendChild(a);
  a.click();
  setTimeout(() => {
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  }, 0);
}

export async function exportarRegistroProcesoPdf(registros: RegistroProcesoAfirmacion[], opciones: { proceso: string; diaBolivia?: boolean }): Promise<void> {
  const { jsPDF } = await import('jspdf');
  const autoTable = (await import('jspdf-autotable')).default;
  // Landscape: con 8 columnas en vertical quedaba apretado y los nombres largos
  // (ej. "quién lo invitó") se partían demasiado. autoTable igual envuelve el
  // texto y crece el alto de fila si hace falta.
  const doc = new jsPDF({ orientation: 'landscape', unit: 'pt', format: 'letter' });
  doc.setFontSize(14);
  doc.text(`Registro de ${opciones.proceso}`, 40, 40);
  doc.setFontSize(10);
  doc.setTextColor(110);
  doc.text(`Generado: ${fechaLarga(new Date(), opciones.diaBolivia ?? false)} · ${registros.length} personas`, 40, 56);
  autoTable(doc, {
    startY: 70,
    head: [COLUMNAS],
    body: ordenarAlfabetico(registros).map((r, i) => aFila(r, i, opciones.diaBolivia ?? false)),
    styles: { fontSize: 9, cellPadding: 3 },
    headStyles: { fillColor: [0, 113, 227] },
    margin: { left: 40, right: 40 },
  });
  descargarArchivo(doc.output('blob'), `${nombreArchivo(opciones.proceso, opciones.diaBolivia ?? false)}.pdf`);
}

export async function exportarRegistroProcesoXls(registros: RegistroProcesoAfirmacion[], opciones: { proceso: string; diaBolivia?: boolean }): Promise<void> {
  const XLSX = await import('xlsx');
  const filas = ordenarAlfabetico(registros).map((r, i) => aFila(r, i, opciones.diaBolivia ?? false));
  const datos = [
    [`Registro de ${opciones.proceso}`],
    [`Generado: ${fechaLarga(new Date(), opciones.diaBolivia ?? false)} · ${registros.length} personas`],
    [],
    COLUMNAS,
    ...filas,
  ];
  const hoja = XLSX.utils.aoa_to_sheet(datos);
  hoja['!cols'] = [
    { wch: 5 }, { wch: 34 }, { wch: 7 }, { wch: 16 }, { wch: 14 }, { wch: 10 }, { wch: 24 }, { wch: 24 }, { wch: 18 },
  ];
  const libro = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(libro, hoja, 'Registro');
  XLSX.writeFile(libro, `${nombreArchivo(opciones.proceso, opciones.diaBolivia ?? false)}.xlsx`);
}
