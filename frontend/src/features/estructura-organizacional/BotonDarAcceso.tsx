import { useState } from 'react';
import { KeyRound } from 'lucide-react';
import { toast } from 'sonner';
import { useDarAccesoPersona } from '@/hooks/useInvitacionLider';
import { useCorreoParaDesignacion } from '@/hooks/useCorreoParaDesignacion';

/**
 * 2026-10-03: "Dar acceso" a un responsable (líder/sublíder) que YA existe en
 * el sistema pero NO tiene cuenta. Le crea la cuenta con contraseña 12345678
 * (la cambia al entrar) vinculándola a la persona existente -- sin duplicar.
 * Si la persona no tiene correo cargado, se pide uno acá mismo.
 *
 * Estilo liviano (texto, sin fondo) igual que RestablecerContrasenaBoton /
 * BotonReenviarInvitacion, para que conviva en la misma fila.
 */
const ESTILO_DEFECTO =
  "relative flex shrink-0 cursor-pointer items-center gap-1 text-[11px] font-semibold text-emerald-700 before:absolute before:-inset-2 before:content-[''] hover:text-emerald-900 disabled:cursor-not-allowed disabled:opacity-50";

export function BotonDarAcceso({
  personaId,
  correo,
  className,
}: {
  personaId: string;
  /** Correo de la persona (si ya lo tiene cargado). Si no, se pide uno. */
  correo?: string | null;
  className?: string;
}) {
  const darAcceso = useDarAccesoPersona();
  const [correoListo, setCorreoListo] = useState<string | null>(null);
  const correoDesignacion = useCorreoParaDesignacion();

  function ejecutar(correoFinal: string) {
    darAcceso.mutate(
      { personaId, correo: correoFinal },
      {
        onSuccess: () => {
          toast.success('Acceso creado. Contraseña: 12345678 (la cambia al entrar).');
          setCorreoListo(null);
        },
        onError: (e) => toast.error(e instanceof Error ? e.message : 'No se pudo dar acceso'),
      },
    );
  }

  function manejarClick() {
    void correoDesignacion.preparar(
      { id: personaId, nombre: correo?.trim() || 'La persona seleccionada' },
      setCorreoListo,
    );
  }

  if (correoListo) {
    return (
      <div className="flex min-w-0 flex-wrap items-center justify-end gap-1.5">
        <span className="max-w-full basis-full truncate text-right text-xs" title={correoListo}>{correoListo}</span>
        <button
          type="button"
          disabled={darAcceso.isPending}
          onClick={() => ejecutar(correoListo)}
          className="relative shrink-0 cursor-pointer text-[11px] font-semibold text-emerald-700 before:absolute before:-inset-2 before:content-[''] hover:text-emerald-900 disabled:opacity-50"
        >
          {darAcceso.isPending ? 'Creando…' : 'Crear acceso'}
        </button>
        <button
          type="button"
          disabled={darAcceso.isPending}
          onClick={() => { correoDesignacion.cancelar(); setCorreoListo(null); }}
          className="relative shrink-0 cursor-pointer text-[11px] font-semibold text-slate-400 before:absolute before:-inset-2 before:content-[''] hover:text-slate-600"
        >
          Cancelar
        </button>
      </div>
    );
  }

  return (
    <><button type="button" disabled={darAcceso.isPending} onClick={manejarClick} className={className ?? ESTILO_DEFECTO}>
      <KeyRound className="h-3 w-3" />
      {darAcceso.isPending ? 'Creando…' : 'Dar acceso'}
    </button>{correoDesignacion.dialogo}</>
  );
}
