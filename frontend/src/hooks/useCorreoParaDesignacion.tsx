import { useEffect, useRef, useState } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { CompletarCorreoPersonaDialog } from '@/components/shared/CompletarCorreoPersonaDialog';
import { consultarCorreoDesignacion } from '@/services/correo-designacion.service';
import { crearControlCorreo, type CorreoPendiente, type PersonaCorreo } from '@/utils/correo-designacion';

export function useCorreoParaDesignacion() {
  const control = useRef(crearControlCorreo());
  const [pendiente, setPendiente] = useState<CorreoPendiente | null>(null);
  const qc = useQueryClient();
  useEffect(() => { const actual = control.current; return () => actual.cancelar(); }, []);
  function cancelar() { control.current.cancelar(); setPendiente(null); }
  async function preparar(persona: PersonaCorreo, continuar: (correo: string) => void) {
    try { await control.current.verificar(persona, consultarCorreoDesignacion, continuar, setPendiente); }
    catch (e) { toast.error(e instanceof Error ? e.message : 'No se pudo comprobar el correo de la persona.'); }
  }
  const dialogo = pendiente ? (
    <CompletarCorreoPersonaDialog key={pendiente.persona.id} persona={pendiente.persona} onCancelar={cancelar}
      onContinuar={(correo) => {
        setPendiente(null);
        void qc.invalidateQueries({ queryKey: ['estructura-organizacional'] });
        pendiente.continuar(correo);
      }} />
  ) : null;
  return { preparar, cancelar, dialogo };
}
