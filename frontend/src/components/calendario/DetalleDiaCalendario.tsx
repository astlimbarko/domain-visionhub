import type { ReactNode, RefObject } from 'react';
import { Button } from '@/components/ui/button';
import { Sheet, SheetClose, SheetContent, SheetDescription, SheetTitle } from '@/components/ui/sheet';
import { fechaLegible } from '@/utils/calendario-fechas';

export function DetalleDiaCalendario({ fecha, alCerrar, foco, descripcion, compacto, children }: {
  fecha: string | null;
  alCerrar: () => void;
  foco: RefObject<HTMLElement | null>;
  descripcion: string;
  compacto: boolean;
  children: ReactNode;
}) {
  return (
    <Sheet open={!!fecha} onOpenChange={(open) => { if (!open) alCerrar(); }}>
      <SheetContent side="bottom" showCloseButton={false}
        className={compacto ? 'calendario-cdp-panel max-h-[85dvh] gap-0 overflow-y-auto rounded-t-2xl p-0' : 'max-h-[85vh] gap-0 overflow-y-auto rounded-t-2xl p-0'}
        onCloseAutoFocus={compacto ? (event) => {
          if (foco.current?.isConnected) {
            event.preventDefault();
            foco.current.focus();
          }
        } : undefined}>
        <SheetTitle className="sr-only">{fecha ? fechaLegible(fecha) : 'Actividades del día'}</SheetTitle>
        <SheetDescription className="sr-only">{descripcion}</SheetDescription>
        <div className="mx-auto mt-2 h-1.5 w-10 shrink-0 rounded-full bg-muted-foreground/25" />
        {children}
        {compacto && <SheetClose asChild><Button type="button" variant="outline" className="calendario-cdp-cerrar">Cerrar</Button></SheetClose>}
      </SheetContent>
    </Sheet>
  );
}
