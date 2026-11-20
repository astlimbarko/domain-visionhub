import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { CampoOtp } from '@/components/shared/CampoOtp';
import { supabase } from '@/services/supabase';
import { aISO, inicioSemanaISO } from '@/utils/calendario-fechas';

interface VistaPrevia {
  casa_de_paz_id: string; casa_nombre: string;
  red_origen_id: string; red_origen_nombre: string;
  red_destino_id: string; red_destino_nombre: string; fecha_efectiva: string;
  integrantes: number; reportes_origen: number; reportes_destino: number; otp_requerido: boolean;
  iglesia_origen_nombre?: string; iglesia_destino_nombre?: string;
}
interface Destino { id: string; nombre: string; iglesia_id: string; iglesia_nombre: string }

function errorTraslado(error: unknown): string {
  const raw = error && typeof error === 'object' && 'message' in error ? String(error.message) : '';
  if (raw.includes('NO_AUTENTICADO')) return 'Tu sesión terminó. Volvé a iniciar sesión.';
  if (raw.includes('SIN_PERMISO')) return 'No tenés permiso para trasladar esta Casa de Paz.';
  if (raw.includes('OTP')) return 'El código de autorización no es válido o venció.';
  if (raw.includes('HISTORIA_REQUIERE_REVISION')) return 'Hay reportes sin una pertenencia histórica comprobable. Deben revisarse antes de trasladar; no se cambió la casa.';
  if (raw.includes('FECHA_DEBE_SER_LUNES')) return 'Elegí un lunes que no sea posterior a hoy.';
  if (raw.includes('MISMA_IGLESIA')) return 'Este traslado solo admite redes activas de la misma iglesia.';
  if (raw.includes('GRUPO_DISTINTO')) return 'La red debe pertenecer a la misma madre o a uno de sus satélites vigentes.';
  if (raw.includes('MEMBRESIA_ESPECIAL')) return 'Esta casa tiene una configuración especial de membresía que debe revisarse antes del traslado.';
  if (raw.includes('ESTADO') || raw.includes('CDP_INEXISTENTE')) return 'La casa o su pertenencia cambió. Cerrá y revisá nuevamente antes de trasladar.';
  return 'No se pudo confirmar la operación. Revisá la conexión; si reintentás el mismo traslado no se duplicará.';
}

export function TrasladarCasaDialog({ open, onOpenChange, casaId, onTrasladada }: {
  open: boolean; onOpenChange: (open: boolean) => void; casaId: string;
  onTrasladada: () => void;
}) {
  const queryClient = useQueryClient();
  const destinos = useQuery({
    queryKey: ['estructura', 'destinos-traslado', casaId],
    queryFn: async () => {
      const { data, error } = await supabase.rpc('fn_destinos_traslado_cdp', { p_cdp_id: casaId });
      if (error) throw error;
      return (data ?? []) as Destino[];
    },
    enabled: open,
  });
  const [destino, setDestino] = useState('');
  const [fecha, setFecha] = useState(() => inicioSemanaISO(aISO(new Date())));
  const [motivo, setMotivo] = useState('');
  const [otp, setOtp] = useState('');
  const [vista, setVista] = useState<VistaPrevia | null>(null);
  const [error, setError] = useState('');
  const previa = useMutation({
    mutationFn: async () => {
      const { data, error } = await supabase.rpc('fn_previsualizar_traslado_cdp', {
        p_cdp_id: casaId, p_red_destino_id: destino, p_fecha_efectiva: fecha,
      });
      if (error) throw error;
      return data as VistaPrevia;
    },
    onSuccess: (data) => { setVista(data); setError(''); },
    onError: (e) => setError(errorTraslado(e)),
  });
  const confirmar = useMutation({
    mutationFn: async () => {
      if (!vista) throw new Error('Sin vista previa');
      const { data, error } = await supabase.rpc('fn_trasladar_cdp_red', {
        p_cdp_id: vista.casa_de_paz_id, p_red_origen_id: vista.red_origen_id,
        p_red_destino_id: vista.red_destino_id, p_fecha_efectiva: vista.fecha_efectiva,
        p_motivo: motivo.trim(), p_otp: otp || null,
      });
      if (error) throw error;
      if (!data?.traslado_id) throw new Error('Respuesta incompleta');
      return data as { traslado_id: string; ya_aplicado: boolean };
    },
    onSuccess: (data) => {
      void queryClient.invalidateQueries();
      toast.success(data.ya_aplicado ? 'Este traslado ya estaba registrado.' : 'Casa de Paz trasladada. Se conservaron sus integrantes y su historial.');
      onTrasladada();
    },
    onError: (e) => setError(errorTraslado(e)),
  });
  const ocupado = previa.isPending || confirmar.isPending;
  return <Dialog open={open} onOpenChange={(value) => { if (!ocupado) onOpenChange(value); }}>
    <DialogContent className="max-w-md">
      <DialogHeader>
        <DialogTitle>Trasladar Casa de Paz</DialogTitle>
        <DialogDescription>La misma casa y sus integrantes pasarán a otra red. Su historial se conserva.</DialogDescription>
      </DialogHeader>
      {!vista ? <div className="space-y-3">
        <label className="block space-y-1 text-sm">Red de destino
          <select value={destino} onChange={(e) => setDestino(e.target.value)} disabled={ocupado} className="h-10 w-full rounded-md border border-input bg-background px-3">
            <option value="">Elegir red</option>
            {(destinos.data ?? []).map((r) => <option key={r.id} value={r.id}>{r.nombre} · {r.iglesia_nombre}</option>)}
          </select>
        </label>
        {destinos.isLoading && <p className="text-xs text-muted-foreground">Consultando redes autorizadas…</p>}
        {destinos.error && <p role="alert" className="text-sm text-destructive">No se pudieron consultar las redes autorizadas. Cerrá y volvé a intentar.</p>}
        <label className="block space-y-1 text-sm">Desde el lunes
          <Input type="date" value={fecha} max={aISO(new Date())} onChange={(e) => setFecha(e.target.value)} disabled={ocupado} />
        </label>
        <p className="text-xs text-muted-foreground">La semana va del lunes al domingo. Se usa la fecha de celebración, aunque el reporte se cargue después.</p>
        <label className="block space-y-1 text-sm">Motivo
          <Input value={motivo} maxLength={500} onChange={(e) => setMotivo(e.target.value)} disabled={ocupado} />
        </label>
      </div> : <div className="space-y-3 text-sm">
        <p className="font-medium">{vista.casa_nombre}</p>
        <p>{vista.red_origen_nombre} → {vista.red_destino_nombre}</p>
        {vista.iglesia_origen_nombre && <p className="text-muted-foreground">{vista.iglesia_origen_nombre} → {vista.iglesia_destino_nombre}</p>}
        <p>Desde el lunes {vista.fecha_efectiva.split('-').reverse().join('/')}</p>
        <p>Se conservan {vista.integrantes} integrantes. Los {vista.reportes_origen} reportes anteriores quedan en {vista.red_origen_nombre}; los {vista.reportes_destino} del corte en adelante cuentan en {vista.red_destino_nombre}.</p>
        <p className="text-muted-foreground">La casa completa conserva todos sus reportes. No se vuelve a inscribir a sus personas.</p>
        {vista.otp_requerido && <CampoOtp value={otp} onChange={setOtp} />}
      </div>}
      {error && <p role="alert" className="text-sm text-destructive">{error}</p>}
      <DialogFooter>
        <Button variant="outline" disabled={ocupado} onClick={() => { if (vista) { setVista(null); setError(''); setOtp(''); } else onOpenChange(false); }}>{vista ? 'Volver' : 'Cancelar'}</Button>
        {vista ? <Button disabled={ocupado || (vista.otp_requerido && !/^\d{6}$/.test(otp))} onClick={() => confirmar.mutate()}>{confirmar.isPending ? 'Trasladando…' : 'Confirmar traslado'}</Button>
          : <Button disabled={ocupado || !destino || !fecha || !motivo.trim()} onClick={() => previa.mutate()}>{previa.isPending ? 'Revisando…' : 'Revisar traslado'}</Button>}
      </DialogFooter>
    </DialogContent>
  </Dialog>;
}
