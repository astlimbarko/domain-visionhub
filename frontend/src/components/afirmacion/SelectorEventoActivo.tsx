import { useEffect, useState } from 'react';
import { Calendar, Lock } from 'lucide-react';

import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { useEventosAfirmacion } from '@/hooks/useAfirmacionEventos';
import { useAuthStore } from '@/store/auth.store';
import { useEventoAfirmacionActivo } from '@/stores/useEventoAfirmacionActivo';

export function SelectorEventoActivo() {
  const iglesiaId = useAuthStore((s) => s.iglesiaActivaId);
  const { eventoId, titulo, fijo, setEventoActivo } = useEventoAfirmacionActivo();
  const { data: eventos = [] } = useEventosAfirmacion(fijo ? null : iglesiaId, true);
  const [value, setValue] = useState(eventoId || '');

  useEffect(() => {
    setValue(eventoId || '');
  }, [eventoId]);

  if (fijo) {
    return (
      <div className="flex items-center gap-2">
        <Calendar className="h-4 w-4 text-muted-foreground" />
        <span className="text-sm text-muted-foreground">Campaña:</span>
        <span className="text-sm font-medium">{titulo ?? 'Asignada'}</span>
        <Lock className="h-3.5 w-3.5 text-muted-foreground" aria-label="Campaña fija asignada por el líder" />
      </div>
    );
  }

  const onChange = (v: string) => {
    if (v === 'sin-evento') {
      setEventoActivo(null);
      setValue('');
      return;
    }
    const ev = eventos.find((e) => e.id === v);
    setEventoActivo(v, ev?.titulo || null);
    setValue(v);
  };

  return (
    <div className="flex items-center gap-2">
      <Calendar className="h-4 w-4 text-muted-foreground" />
      <Select value={value} onValueChange={onChange}>
        <SelectTrigger className="w-[240px] h-9">
          <SelectValue placeholder="Sin campaña (acumulado)" />
        </SelectTrigger>
        <SelectContent>
          <SelectItem value="sin-evento">Sin campaña (acumulado)</SelectItem>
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
