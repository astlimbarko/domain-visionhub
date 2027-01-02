import { useState } from 'react';
import { toast } from 'sonner';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { completarCorreoDesignacion } from '@/services/correo-designacion.service';
import type { PersonaCorreo } from '@/utils/correo-designacion';

export function CompletarCorreoPersonaDialog({ persona, onCancelar, onContinuar }: {
  persona: PersonaCorreo; onCancelar: () => void; onContinuar: (correo: string) => void;
}) {
  const [correo, setCorreo] = useState('');
  const [guardando, setGuardando] = useState(false);
  async function guardar(evento: React.FormEvent) {
    evento.preventDefault();
    if (guardando) return;
    setGuardando(true);
    try {
      const guardado = await completarCorreoDesignacion(persona.id, correo);
      onContinuar(guardado);
    } catch (e) {
      toast.error(e instanceof Error ? e.message : 'No se pudo guardar el correo.');
    } finally { setGuardando(false); }
  }
  return (
    <Dialog open onOpenChange={(abierto) => { if (!abierto && !guardando) onCancelar(); }}>
      <DialogContent className="max-w-md">
        <form onSubmit={(e) => void guardar(e)} className="space-y-4">
          <DialogHeader>
            <DialogTitle>Esta persona no tiene correo registrado</DialogTitle>
            <DialogDescription>
              {persona.nombre}. Podés añadirlo ahora a su ficha existente antes de continuar.
              Esto no crea otra persona ni cambia su cuenta de acceso.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-2">
            <Label htmlFor="correo-persona-designacion">Correo electrónico</Label>
            <Input id="correo-persona-designacion" type="email" required autoFocus autoComplete="off"
              value={correo} onChange={(e) => setCorreo(e.target.value)} disabled={guardando} />
          </div>
          <DialogFooter>
            <Button type="button" variant="outline" disabled={guardando} onClick={onCancelar}>Cancelar</Button>
            <Button type="submit" disabled={guardando || !correo.trim()}>{guardando ? 'Guardando…' : 'Guardar correo y continuar'}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
