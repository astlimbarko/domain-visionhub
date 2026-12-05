import { CdpEmblem } from '@/preview-ui/CdpEmblem';
import { ControlesCalendario } from '@/components/calendario/ControlesCalendario';
import { DetalleDiaCalendario } from '@/components/calendario/DetalleDiaCalendario';
import { useMemo, useRef, useState } from 'react';
import { toast } from 'sonner';
import { CalendarClock, CalendarDays, Globe2, Plus, Trash2 } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { Skeleton } from '@/components/ui/skeleton';
import { TarjetaHeader } from '@/components/shared/SeccionPerfil';
import { MORADO } from '@/components/dashboard/DashboardUI';
import { ConfirmarQuitarDialog } from '@/components/shared/ConfirmarQuitarDialog';
import { useAuthStore } from '@/store/auth.store';
import {
  useCrearEventoRed,
  useEliminarEventoRed,
  useEventosRed,
  useProximosRed,
  useTiposEvento,
} from '@/hooks/useCalendario';
import { CalendarioGrid } from '@/components/calendario/CalendarioGrid';
import { EventoFormDialog } from '@/components/calendario/EventoFormDialog';
import { aISO, fechaLegible } from '@/utils/calendario-fechas';
import { iconoTipoEvento } from '@/utils/tipo-evento-icono';

interface Props {
  redId: string;
}

/**
 * Calendario a nivel Red: mismo layout que Calendario.tsx (CdP) pero sin
 * selector de CdP ni cumpleaños (la Red no tiene miembros propios). Todo
 * evento que el Líder de Red crea acá queda "de la Red" (red_id) y ya
 * aparece automáticamente en el calendario de cada una de sus CdP -- ver
 * `fn_eventos_cdp` (13_calendario.sql) y `pol_evento_insert` (16_rls.sql),
 * que ya soportaban esto antes de que hubiera una pantalla para usarlo.
 */
export function CalendarioRed({ redId }: Props) {
  const iglesiaActivaId = useAuthStore((s) => s.iglesiaActivaId) ?? undefined;
  const botonDia = useRef<HTMLElement | null>(null);

  const hoy = new Date();
  const [anio, setAnio] = useState(hoy.getFullYear());
  const [mes, setMes] = useState(hoy.getMonth());
  const [diaSeleccionado, setDiaSeleccionado] = useState<string | null>(null);
  const [dialogoAbierto, setDialogoAbierto] = useState(false);
  const [filtroTipoId, setFiltroTipoId] = useState<string | undefined>(undefined);
  const [eventoAEliminar, setEventoAEliminar] = useState<{ id: string; titulo: string } | null>(null);

  const desde = aISO(new Date(anio, mes, 1));
  const hasta = aISO(new Date(anio, mes + 1, 0));

  const { data: tipos = [] } = useTiposEvento(iglesiaActivaId);
  const { data: eventos = [], isLoading: cargandoEventos, isFetching: actualizandoEventos, isError: errorEventos, refetch: recargarEventos } = useEventosRed(redId, desde, hasta, filtroTipoId);
  const { data: proximos = [], isLoading: cargandoProximos, isError: errorProximos, refetch: recargarProximos } = useProximosRed(redId);
  const crearEvento = useCrearEventoRed(redId);
  const eliminarEvento = useEliminarEventoRed(redId);

  function manejarEliminarEvento() {
    if (!eventoAEliminar) return;
    eliminarEvento.mutate(eventoAEliminar.id, {
      onSuccess: () => {
        toast.success('Evento eliminado');
        setEventoAEliminar(null);
      },
      onError: (e) => {
        const error = e as { message?: string } | null;
        const mensaje = typeof error?.message === 'string' ? error.message : '';
        if (mensaje.includes('row-level security') || mensaje.includes('permission denied')) {
          toast.error('No tenés permiso para eliminar este evento');
        } else {
          toast.error('No se pudo eliminar el evento');
        }
        setEventoAEliminar(null);
      },
    });
  }

  // A diferencia del calendario de CdP, acá no hay que filtrar CUMPLEANOS/MEGA_FIESTA
  // por rol: cualquier tipo creable sirve para un evento "de toda la Red".
  const tiposCreables = tipos.filter((t) => t.codigo !== 'CUMPLEANOS');

  // Revertido (2026-09-08): 1 toque = ver el detalle del día, 2do toque
  // (botón "Agregar" en esa tarjeta) = recién ahí se abre el formulario.
  function manejarSeleccionarDia(fecha: string) {
    if (document.activeElement instanceof HTMLElement) botonDia.current = document.activeElement;
    setDiaSeleccionado(fecha);
  }

  function irMesAnterior() {
    const f = new Date(anio, mes - 1, 1);
    setAnio(f.getFullYear());
    setMes(f.getMonth());
  }

  function irMesSiguiente() {
    const f = new Date(anio, mes + 1, 1);
    setAnio(f.getFullYear());
    setMes(f.getMonth());
  }

  const eventosDelDiaSeleccionado = useMemo(() => {
    if (!diaSeleccionado) return [];
    return eventos.filter((e) => {
      const fin = e.fecha_fin ?? e.fecha_inicio;
      return diaSeleccionado >= e.fecha_inicio && diaSeleccionado <= fin;
    });
  }, [eventos, diaSeleccionado]);

  const contenidoDetalleDia = diaSeleccionado && (
    <>
      <TarjetaHeader
        icon={CalendarDays}
        color={MORADO}
        titulo={fechaLegible(diaSeleccionado)}
        descripcion={`${eventosDelDiaSeleccionado.length} ${eventosDelDiaSeleccionado.length === 1 ? "evento" : "eventos"}`}
        accion={
          <Button size="sm" variant="outline" className="gap-1.5 rounded-xl" onClick={() => setDialogoAbierto(true)}>
            <Plus className="h-3.5 w-3.5" />
            Agregar
          </Button>
        }
      />
      <div className="flex flex-col gap-2.5 p-4">
        {eventosDelDiaSeleccionado.length === 0 && <p className="text-sm text-muted-foreground">Sin eventos.</p>}
        {eventosDelDiaSeleccionado.map((e) => {
          const Icono = iconoTipoEvento(e.tipo_codigo);
          return (
            <div key={e.id} className="flex items-start gap-3 rounded-xl border border-border/60 bg-background/60 p-2.5 text-sm">
              <div
                className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl"
                style={{ backgroundColor: `color-mix(in oklab, ${e.color} 15%, transparent)` }}
              >
                <Icono className="h-5 w-5" style={{ color: e.color }} />
              </div>
              <div className="min-w-0 flex-1 pt-0.5">
                <p className="flex flex-wrap items-center gap-1.5 break-words font-medium">
                  {e.titulo}
                  <span className="inline-flex items-center gap-1 rounded-full bg-muted px-1.5 py-0.5 text-[10px] font-medium text-muted-foreground">
                    <Globe2 className="h-2.5 w-2.5" />
                    De la Red
                  </span>
                </p>
                <p className="text-xs font-medium" style={{ color: e.color }}>
                  {e.tipo_nombre}
                </p>
                <p className="text-xs text-muted-foreground">
                  {e.hora_inicio && `${e.hora_inicio.slice(0, 5)}${e.hora_fin ? ` – ${e.hora_fin.slice(0, 5)}` : ''}`}
                  {e.es_multi_dia && (e.hora_inicio ? ' · varios días' : 'Varios días')}
                </p>
                {e.descripcion && <p className="mt-0.5 text-xs text-muted-foreground">{e.descripcion}</p>}
              </div>
              <button
                type="button"
                aria-label={`Eliminar evento: ${e.titulo}`}
                onClick={() => setEventoAEliminar({ id: e.id, titulo: e.titulo })}
                className="grid size-11 shrink-0 place-items-center rounded-lg text-muted-foreground/60 transition-colors hover:bg-destructive/10 hover:text-destructive"
              >
                <Trash2 className="h-4 w-4" />
              </button>
            </div>
          );
        })}
      </div>
    </>
  );

  return (
    <div className="flex min-w-0 flex-col gap-4" data-calendario-cdp="true">
      <div className="calendario-cdp-acciones flex justify-end gap-2">
        <Button onClick={() => setDialogoAbierto(true)} className="calendario-cdp-nuevo gap-2 rounded-xl shadow-sm shadow-primary/20 active:scale-[0.98]">
          <CdpEmblem icon={Plus} label="Nuevo evento" size={28} fallback={<Plus className="h-4 w-4" />} />
          Nuevo evento
        </Button>
      </div>

      <Tabs defaultValue="mes" className="gap-3">
        <TabsList aria-label="Vistas del calendario">
          <TabsTrigger value="mes">Mes</TabsTrigger>
          <TabsTrigger value="proximos">Próximos</TabsTrigger>
        </TabsList>
        <TabsContent value="mes" className="gap-3">
          <ControlesCalendario anio={anio} mes={mes} tipos={tipos}
            filtroTipoId={filtroTipoId} setFiltroTipoId={setFiltroTipoId}
            calendarioMovil actualizando={actualizandoEventos && !cargandoEventos}
            irMesAnterior={irMesAnterior} irMesSiguiente={irMesSiguiente}
            irAHoy={() => { setAnio(hoy.getFullYear()); setMes(hoy.getMonth()); }} />

          <section aria-label="Calendario mensual" className="overflow-hidden rounded-2xl border border-border/60 bg-card">
            <p className="calendario-cdp-ayuda">Tocá un día para ver sus actividades.</p>
            <div className="calendario-cdp-grid p-4">
              {cargandoEventos ? (
                <Skeleton className="h-80 w-full rounded-xl" />
              ) : errorEventos && eventos.length === 0 ? (
                <div className="flex flex-col items-center gap-3 py-8 text-center">
                  <p className="text-sm text-muted-foreground">No se pudieron cargar los eventos del mes.</p>
                  <Button type="button" variant="outline" onClick={() => void recargarEventos()}>Reintentar</Button>
                </div>
              ) : (
                <>
                  <CalendarioGrid compacto anio={anio} mes={mes} eventos={eventos}
                    diaSeleccionado={diaSeleccionado} onSeleccionarDia={manejarSeleccionarDia} />
                  <div className="calendario-cdp-leyenda"><span><i aria-hidden="true" /> Eventos</span></div>
                </>
              )}
            </div>
          </section>
        </TabsContent>

        <TabsContent value="proximos">
          <section className="overflow-hidden rounded-2xl border border-border/60 bg-card">
            <header className="border-b border-border px-4 py-3">
              <h2 className="font-semibold">Próximos eventos de la Red</h2>
            </header>
            <div className="p-3 sm:p-4">
              {cargandoProximos ? (
                <Skeleton className="h-24 w-full rounded-lg" />
              ) : errorProximos && proximos.length === 0 ? (
                <div className="flex flex-col items-center gap-3 py-8 text-center">
                  <p className="text-sm text-muted-foreground">No se pudieron cargar los próximos eventos.</p>
                  <Button type="button" variant="outline" onClick={() => void recargarProximos()}>Reintentar</Button>
                </div>
              ) : proximos.length === 0 ? (
                <p className="py-5 text-center text-sm text-muted-foreground">No hay eventos próximos.</p>
              ) : (
                <ul className="divide-y divide-border">
                  {proximos.map((evento, i) => (
                    <li key={i} className="flex items-start gap-2.5 px-1 py-3">
                      <span className="grid size-9 shrink-0 place-items-center rounded-lg bg-muted text-muted-foreground">
                        <CalendarClock className="size-4" aria-hidden="true" />
                      </span>
                      <div className="min-w-0 flex-1 break-words">
                        <p className="text-sm font-medium">{evento.titulo}</p>
                        <time className="text-xs text-muted-foreground" dateTime={evento.fecha}>{fechaLegible(evento.fecha)}</time>
                      </div>
                      <span className="shrink-0 rounded-lg bg-muted px-2 py-1 text-xs font-medium">
                        {evento.dias_faltantes === 0 ? 'Hoy' : evento.dias_faltantes === 1 ? 'Mañana' : `En ${evento.dias_faltantes} días`}
                      </span>
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </section>
        </TabsContent>
      </Tabs>

      <EventoFormDialog
        open={dialogoAbierto}
        onOpenChange={setDialogoAbierto}
        tipos={tiposCreables}
        fechaInicial={diaSeleccionado ?? aISO(hoy)}
        onCrear={(valores) =>
          crearEvento.mutateAsync({
            red_id: redId,
            iglesia_id: iglesiaActivaId as string,
            tipo_evento_id: valores.tipo_evento_id,
            titulo: valores.titulo,
            descripcion: valores.descripcion || undefined,
            fecha_inicio: valores.fecha_inicio,
            fecha_fin: valores.fecha_fin || undefined,
            hora_inicio: valores.hora_inicio || undefined,
            hora_fin: valores.hora_fin || undefined,
          })
        }
      />

      <ConfirmarQuitarDialog
        open={!!eventoAEliminar}
        onOpenChange={(open) => !open && setEventoAEliminar(null)}
        titulo="Eliminar evento"
        descripcion={eventoAEliminar ? `¿Seguro que querés eliminar "${eventoAEliminar.titulo}"? Esta acción no se puede deshacer.` : undefined}
        procesando={eliminarEvento.isPending}
        onConfirmar={manejarEliminarEvento}
        textoConfirmar="Sí, eliminar"
        textoProcesando="Eliminando..."
      />

      <DetalleDiaCalendario fecha={diaSeleccionado} alCerrar={() => setDiaSeleccionado(null)}
        foco={botonDia} descripcion="Eventos de Red de la fecha seleccionada." compacto>
        {contenidoDetalleDia}
      </DetalleDiaCalendario>
    </div>
  );
}
