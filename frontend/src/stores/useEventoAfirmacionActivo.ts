import { create } from 'zustand';

interface EventoActivoStore {
  eventoId: string | null;
  titulo: string | null;
  /** true = campaña fija del colaborador temporal: la eligió el líder al
   * generar el código y no se puede cambiar desde el selector. */
  fijo: boolean;
  setEventoActivo: (eventoId: string | null, titulo?: string | null) => void;
  setEventoFijo: (eventoId: string | null, titulo?: string | null) => void;
  limpiarFijo: () => void;
  limpiar: () => void;
}

export const useEventoAfirmacionActivo = create<EventoActivoStore>((set) => ({
  eventoId: null,
  titulo: null,
  fijo: false,
  setEventoActivo: (eventoId, titulo = null) => set({ eventoId, titulo, fijo: false }),
  setEventoFijo: (eventoId, titulo = null) => set({ eventoId, titulo, fijo: !!eventoId }),
  limpiarFijo: () => set({ fijo: false }),
  limpiar: () => set({ eventoId: null, titulo: null, fijo: false }),
}));
