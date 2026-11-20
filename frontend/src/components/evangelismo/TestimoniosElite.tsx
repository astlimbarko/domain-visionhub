import { useFichaPersonaStore } from '@/store/ficha-persona.store';
import { useRef, useState } from 'react';
import { ChevronRight } from 'lucide-react';
import { Sheet, SheetClose, SheetContent, SheetDescription, SheetHeader, SheetTitle } from '@/components/ui/sheet';
import { Button } from '@/components/ui/button';
import { Sparkles } from 'lucide-react';
import { Skeleton } from '@/components/ui/skeleton';
import { TarjetaHeader } from '@/components/shared/SeccionPerfil';
import { EVANGELISMO_COLOR } from '@/utils/evangelismo-colores';
import { useTestimoniosEvangelismo } from '@/hooks/useEvangelismo';
import { PersonaNombreLink } from '@/components/personas/PersonaNombreLink';
import { fechaLegible } from '@/utils/calendario-fechas';

const AMARILLO = EVANGELISMO_COLOR.AMARILLO;

interface Props {
  casaDePazId: string;
  movil?: boolean;
}

/**
 * Pestaña "Testimonios Elite" (2026-09-10, pedido del owner): listado de
 * solo lectura de los milagros/testimonios cargados para evangelizados de
 * tipo Elite. La carga NO sucede acá -- es un campo opcional del propio
 * formulario "Nuevo evangelizado" (NuevoEvangelizadoDialog.tsx) que solo
 * aparece cuando se elige el tipo Elite; esta pestaña solo muestra lo que
 * ya quedó guardado.
 */
export function TestimoniosElite({ casaDePazId, movil = false }: Props) {
  const { data: testimonios = [], isLoading, isError, refetch } = useTestimoniosEvangelismo(casaDePazId);

  const [testimonioId, setTestimonioId] = useState<string | null>(null);
  const filaActiva = useRef<HTMLButtonElement>(null);
  const abrirFicha = useFichaPersonaStore((estado) => estado.abrir);
  const testimonio = testimonios.find((item) => item.id === testimonioId);

  if (movil) {
    return (
      <section className="cdp-evangelismo-stories" aria-label="Testimonios">
        <h2>Testimonios</h2>
        {isLoading ? (
          <Skeleton className="h-24 w-full rounded-xl" />
        ) : isError ? (
          <div className="cdp-evangelismo-stories-empty" role="alert">
            <p>No se pudieron cargar los testimonios.</p>
            <Button type="button" variant="outline" onClick={() => refetch()}>Reintentar</Button>
          </div>
        ) : testimonios.length === 0 ? (
          <p className="cdp-evangelismo-stories-empty">
            Todavía no hay testimonios. Podés escribir uno al registrar a una persona de tipo Elite.
          </p>
        ) : (
          <div>
            {testimonios.map((item) => (
              <button key={item.id} type="button" className="cdp-evangelismo-story" aria-haspopup="dialog"
                onClick={(event) => {
                  filaActiva.current = event.currentTarget;
                  setTestimonioId(item.id);
                }}>
                <span>
                  <strong>{item.nombre_completo}</strong>
                  <small>{fechaLegible(item.fecha_creacion.slice(0, 10))}</small>
                  <span className="line-clamp-2">{item.texto}</span>
                </span>
                <ChevronRight size={18} aria-hidden="true" />
              </button>
            ))}
          </div>
        )}
        <Sheet open={!!testimonio} onOpenChange={(abierto) => { if (!abierto) setTestimonioId(null); }}>
          <SheetContent side="bottom" className="cdp-evangelismo-story-panel" showCloseButton={false}
            onCloseAutoFocus={(event) => {
              if (filaActiva.current?.isConnected) {
                event.preventDefault();
                filaActiva.current.focus();
              }
            }}>
            {testimonio && (
              <>
                <SheetHeader>
                  <SheetTitle>{testimonio.nombre_completo}</SheetTitle>
                  <SheetDescription>{fechaLegible(testimonio.fecha_creacion.slice(0, 10))}</SheetDescription>
                </SheetHeader>
                <p className="cdp-evangelismo-story-text">{testimonio.texto}</p>
                <div className="cdp-evangelismo-story-actions">
                  {testimonio.persona_id && (
                    <Button type="button" variant="ghost" onClick={() => {
                      if (!testimonio.persona_id) return;
                      setTestimonioId(null);
                      abrirFicha(testimonio.persona_id);
                    }}>Ver ficha de la persona</Button>
                  )}
                  <SheetClose asChild><Button type="button" variant="outline">Cerrar</Button></SheetClose>
                </div>
              </>
            )}
          </SheetContent>
        </Sheet>
      </section>
    );
  }

  return (
    <section className="overflow-hidden rounded-2xl border border-border/60 bg-card">
      <TarjetaHeader
        icon={Sparkles}
        color={AMARILLO}
        titulo="Testimonios Elite"
        descripcion={`${testimonios.length} cargado${testimonios.length === 1 ? '' : 's'}`}
      />
      <div className="flex flex-col gap-3 p-5">
        {isLoading ? (
          <Skeleton className="h-40 w-full rounded-xl" />
        ) : testimonios.length === 0 ? (
          <p className="text-sm text-muted-foreground">
            Todavía no se cargó ningún testimonio -- se agregan al registrar un evangelizado de tipo Elite.
          </p>
        ) : (
          <div className="flex flex-col gap-2">
            {testimonios.map((t) => (
              <div key={t.id} className="flex flex-col gap-1.5 rounded-xl border border-border/60 px-4 py-3">
                <div className="flex items-center justify-between gap-2">
                  {t.persona_id ? (
                    <PersonaNombreLink personaId={t.persona_id} className="min-w-0 truncate text-sm font-semibold">
                      {t.nombre_completo}
                    </PersonaNombreLink>
                  ) : (
                    <span className="truncate text-sm font-semibold text-foreground">{t.nombre_completo}</span>
                  )}
                  <span className="shrink-0 text-xs text-muted-foreground">{fechaLegible(t.fecha_creacion.slice(0, 10))}</span>
                </div>
                <p className="text-sm text-foreground/90">{t.texto}</p>
              </div>
            ))}
          </div>
        )}
      </div>
    </section>
  );
}
