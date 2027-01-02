export function normalizarCorreoDesignacion(valor: string): string {
  const correo = valor.trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(correo)) throw new Error('Ingresá un correo válido.');
  return correo;
}

export interface PersonaCorreo { id: string; nombre: string }
export interface CorreoPendiente { persona: PersonaCorreo; continuar: (correo: string) => void }

/** Descarta respuestas tardías al cancelar o elegir otra persona. */
export function crearControlCorreo() {
  let revision = 0;
  return {
    cancelar() { revision++; },
    async verificar(
      persona: PersonaCorreo,
      leer: (id: string) => Promise<string | null>,
      continuar: (correo: string) => void,
      solicitar: (pendiente: CorreoPendiente) => void,
    ) {
      const actual = ++revision;
      const correo = (await leer(persona.id))?.trim();
      if (actual !== revision) return;
      const finalizar = (valor: string) => {
        if (actual !== revision) return;
        revision++;
        continuar(valor);
      };
      if (correo) finalizar(correo);
      else solicitar({ persona, continuar: finalizar });
    },
  };
}
