import { ChevronLeft, ChevronRight } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Spinner } from '@/components/ui/spinner';
import type { TipoEvento } from '@/types/calendario.types';
import { nombreMes } from '@/utils/calendario-fechas';
import { iconoTipoEvento } from '@/utils/tipo-evento-icono';

interface Props {
  anio: number;
  mes: number;
  tipos: TipoEvento[];
  filtroTipoId?: string;
  setFiltroTipoId: (id?: string) => void;
  calendarioMovil: boolean;
  actualizando: boolean;
  irMesAnterior: () => void;
  irMesSiguiente: () => void;
  irAHoy: () => void;
}

export function ControlesCalendario({
  anio, mes, tipos, filtroTipoId, setFiltroTipoId, calendarioMovil, actualizando,
  irMesAnterior, irMesSiguiente, irAHoy,
}: Props) {
  return (
    <div className="calendario-cdp-controles flex flex-col gap-3 rounded-2xl border border-border/60 bg-muted/20 p-3 sm:flex-row sm:items-center sm:justify-between sm:p-2 sm:pl-4">
      <div className="calendario-cdp-mes flex flex-wrap items-center gap-2">
        <Button variant="ghost" size="icon" className="rounded-xl" onClick={irMesAnterior} aria-label="Mes anterior">
          <ChevronLeft className="h-4 w-4" />
        </Button>
        <span aria-live={calendarioMovil ? "polite" : undefined} className="flex w-36 items-center justify-center gap-1.5 text-center text-sm font-semibold tracking-tight capitalize">
          {nombreMes(anio, mes)}
          {actualizando && <Spinner className="h-3 w-3 text-muted-foreground" />}
        </span>
        <Button variant="ghost" size="icon" className="rounded-xl" onClick={irMesSiguiente} aria-label="Mes siguiente">
          <ChevronRight className="h-4 w-4" />
        </Button>
      </div>

      {/* Requisito 3.4: filtrar por tipo de evento. Los chips también sirven de leyenda de colores. */}
      {calendarioMovil && (
        <div className="calendario-cdp-filtros">
          <Button type="button" variant="ghost" onClick={irAHoy}>Hoy</Button>
          {tipos.length > 0 && (
            <label>
              <span className="sr-only">Filtrar por tipo de evento</span>
              <select value={filtroTipoId ?? ''} onChange={(event) => setFiltroTipoId(event.target.value || undefined)}>
                <option value="">Todos los eventos</option>
                {tipos.map((tipo) => <option value={tipo.id} key={tipo.id}>{tipo.nombre}</option>)}
              </select>
            </label>
          )}
        </div>
      )}
      {!calendarioMovil && tipos.length > 0 && (
        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => setFiltroTipoId(undefined)}
            className={`rounded-full border px-3.5 py-1.5 text-xs font-semibold transition-all active:scale-[0.97] ${
              filtroTipoId === undefined
                ? 'border-primary bg-primary text-primary-foreground shadow-sm shadow-primary/25'
                : 'border-border/70 bg-background text-muted-foreground hover:border-border hover:text-foreground'
            }`}
          >
            Todos
          </button>
          {tipos.map((t) => {
            const Icono = iconoTipoEvento(t.codigo);
            const activo = filtroTipoId === t.id;
            return (
              <button
                key={t.id}
                type="button"
                onClick={() => setFiltroTipoId(activo ? undefined : t.id)}
                className={`flex items-center gap-2 rounded-full border py-1 pr-3.5 pl-1 text-xs font-semibold transition-all active:scale-[0.97] ${
                  activo ? 'text-foreground shadow-sm' : 'border-border/70 bg-background text-muted-foreground hover:border-border hover:text-foreground'
                }`}
                style={activo ? { borderColor: t.color, backgroundColor: `color-mix(in oklab, ${t.color} 14%, transparent)` } : undefined}
              >
                <span
                  className="flex h-5.5 w-5.5 shrink-0 items-center justify-center rounded-full"
                  style={{ backgroundColor: `color-mix(in oklab, ${t.color} ${activo ? 30 : 16}%, transparent)` }}
                >
                  <Icono className="h-3.5 w-3.5" style={{ color: t.color }} />
                </span>
                {t.nombre}
              </button>
            );
          })}
        </div>
      )}
    </div>
  );
}
