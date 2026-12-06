import { Calendar, Lock } from 'lucide-react';

import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { useEventosAfirmacion } from '@/hooks/useAfirmacionEventos';
import { useAuthStore } from '@/store/auth.store';
import { useEventoAfirmacionActivo } from '@/stores/useEventoAfirmacionActivo';

export function SelectorEventoActivoCompacto({ procesoCodigo }: { procesoCodigo?: string }) {
  const iglesiaId = useAuthStore((s) => s.iglesiaActivaId);
  const { eventoId, titulo, fijo, setEventoActivo } = useEventoAfirmacionActivo();
  // Solo campañas activas y que cubran esta puerta (actividad). Si la campaña
  // es fija (colaborador temporal), no hace falta listar nada.
  const { data: eventos = [] } = useEventosAfirmacion(
    fijo ? null : iglesiaId,
    true,
    procesoCodigo ?? null
  );

  // Campaña fija: el líder la eligió al generar el código, no se puede cambiar.
  if (fijo) {
    return (
      <div className="flex items-center gap-2 text-sm">
        <Calendar className="h-4 w-4 text-muted-foreground" />
        <span className="text-muted-foreground">Campaña:</span>
        <span className="font-medium">{titulo ?? 'Asignada'}</span>
        <Lock
          className="h-3.5 w-3.5 text-muted-foreground"
          aria-label="Campaña fija asignada por el líder"
        />
      </div>
    );
  }

  const onChange = (v: string) => {
    if (v === '__none__') {
      setEventoActivo(null);
      return;
    }
    const ev = eventos.find((e) => e.id === v);
    setEventoActivo(v, ev?.titulo || null);
  };

  return (
    <div className="flex items-center gap-2 text-sm">
      <Calendar className="h-4 w-4 text-muted-foreground" />
      <span className="text-muted-foreground">Campaña:</span>
      <Select value={eventoId || '__none__'} onValueChange={onChange}>
        <SelectTrigger className="h-8 w-[220px]">
          <SelectValue placeholder="Sin campaña" />
        </SelectTrigger>
        <SelectContent>
          <SelectItem value="__none__">Sin campaña (acumulado)</SelectItem>
          {eventos.map((e) => (
            <SelectItem key={e.id} value={e.id}>
              {e.titulo}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  );
}
