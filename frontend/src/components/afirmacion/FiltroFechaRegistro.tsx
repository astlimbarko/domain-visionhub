import { rangoBolivia } from '@/utils/fecha-bolivia';
// Filtro de fecha compartido por las pestañas "Registro" de las puertas de
// Afirmación (Altar, RSIL, Bautismo y Membresía Nuevos). Filtra sobre el campo
// `fecha` de cada registro (la fecha con la que se registró en el proceso, no
// `fecha_creacion`) y se combina con la búsqueda, el filtro por colaborador y
// el evento activo que ya existen en esas pantallas.
//
// Es 100% frontend: el historial ya se trae completo por iglesia, así que no
// hace falta tocar Supabase ni RPCs. Por defecto "Todas las fechas" para no
// cambiar el comportamiento actual de las planillas.
import { useState } from 'react';
import { CalendarRange } from 'lucide-react';

import { Input } from '@/components/ui/input';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { CAMPO_ESTILO } from '@/lib/estilos';
import { aISO } from '@/utils/calendario-fechas';
import type { RangoFechas } from '@/utils/filtro-fechas';

type PresetFecha = 'TODO' | 'HOY' | 'AYER' | 'ULTIMOS_7' | 'ESTE_MES' | 'PERSONALIZADO';

const PRESETS: { value: PresetFecha; label: string }[] = [
  { value: 'TODO', label: 'Todas las fechas' },
  { value: 'HOY', label: 'Hoy' },
  { value: 'AYER', label: 'Ayer' },
  { value: 'ULTIMOS_7', label: 'Últimos 7 días' },
  { value: 'ESTE_MES', label: 'Este mes' },
  { value: 'PERSONALIZADO', label: 'Rango personalizado' },
];

/** Fecha local de hoy desplazada `dias` (negativo = hacia atrás), en ISO. */
function fechaLocalISO(dias = 0): string {
  const d = new Date();
  d.setDate(d.getDate() + dias);
  return aISO(d);
}

function rangoDePreset(preset: PresetFecha, diaBolivia: boolean): RangoFechas | null {
  if (diaBolivia) return rangoBolivia(preset);
  switch (preset) {
    case 'HOY': {
      const hoy = fechaLocalISO();
      return { desde: hoy, hasta: hoy };
    }
    case 'AYER': {
      const ayer = fechaLocalISO(-1);
      return { desde: ayer, hasta: ayer };
    }
    case 'ULTIMOS_7':
      return { desde: fechaLocalISO(-6), hasta: fechaLocalISO() };
    case 'ESTE_MES': {
      const ahora = new Date();
      return {
        desde: aISO(new Date(ahora.getFullYear(), ahora.getMonth(), 1)),
        hasta: fechaLocalISO(),
      };
    }
    default:
      return null;
  }
}

/** Selector de fecha de las planillas: atajos + rango personalizado. Emite el
 * rango elegido (o `null` cuando es "Todas las fechas"). */
export function FiltroFechaRegistro({
  onChange,
  diaBolivia = false,
}: {
  diaBolivia?: boolean;
  onChange: (rango: RangoFechas | null) => void;
}) {
  const [preset, setPreset] = useState<PresetFecha>('TODO');
  const [desde, setDesde] = useState('');
  const [hasta, setHasta] = useState('');

  function elegirPreset(nuevo: string) {
    const p = nuevo as PresetFecha;
    setPreset(p);

    if (p === 'PERSONALIZADO') {
      // Al entrar en personalizado arranca con lo que ya estaba elegido (si
      // hay un rango válido) y no vuelve a mostrar toda la lista.
      if (desde && hasta) onChange(desde <= hasta ? { desde, hasta } : { desde: hasta, hasta: desde });
      else onChange(null);
      return;
    }

    const rango = rangoDePreset(p, diaBolivia);
    onChange(rango);
    setDesde(rango?.desde ?? '');
    setHasta(rango?.hasta ?? '');
  }

  function cambiarDesde(nuevo: string) {
    setDesde(nuevo);
    if (nuevo && hasta) onChange(nuevo <= hasta ? { desde: nuevo, hasta } : { desde: hasta, hasta: nuevo });
    else onChange(null);
  }

  function cambiarHasta(nuevo: string) {
    setHasta(nuevo);
    if (desde && nuevo) onChange(desde <= nuevo ? { desde, hasta: nuevo } : { desde: nuevo, hasta: desde });
    else onChange(null);
  }

  return (
    <div className="flex flex-wrap items-center gap-2">
      <Select value={preset} onValueChange={elegirPreset}>
        <SelectTrigger className={`w-52 ${CAMPO_ESTILO}`} aria-label="Filtrar por fecha">
          <CalendarRange className="h-4 w-4 shrink-0 text-muted-foreground" />
          <SelectValue />
        </SelectTrigger>
        <SelectContent>
          {PRESETS.map((p) => (
            <SelectItem key={p.value} value={p.value}>
              {p.label}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>

      {preset === 'PERSONALIZADO' && (
        <div className="flex items-center gap-1.5">
          <Input
            type="date"
            aria-label="Desde"
            className="h-10 w-[9.5rem]"
            value={desde}
            max={hasta || undefined}
            onChange={(e) => cambiarDesde(e.target.value)}
          />
          <span className="text-xs text-muted-foreground">a</span>
          <Input
            type="date"
            aria-label="Hasta"
            className="h-10 w-[9.5rem]"
            value={hasta}
            min={desde || undefined}
            onChange={(e) => cambiarHasta(e.target.value)}
          />
        </div>
      )}
    </div>
  );
}
