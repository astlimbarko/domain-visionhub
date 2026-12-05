import { InicioRed } from '@/components/dashboard/InicioRed';
import useMediaQuery from '@mui/material/useMediaQuery';
import { LeaderHome } from '@/preview-ui/LeaderHome';
import { useState } from 'react';
import { Navigate, useSearchParams } from 'react-router-dom';
import { ArrowLeft } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { useContextoActivo } from '@/hooks/useContextoActivo';
import { ROUTES } from '@/utils/constants';
import { DashboardPastor } from '@/components/dashboard/DashboardPastor';
import { DashboardSupervisor } from '@/components/dashboard/DashboardSupervisor';
import { DashboardLiderRed } from '@/components/dashboard/DashboardLiderRed';
import { DashboardLiderCdp } from '@/components/dashboard/DashboardLiderCdp';
import type { ContextoActivo } from '@/types/contexto-activo.types';
import type { Vista } from '@/types/dashboard.types';
import { vistaInicialParaContexto } from '@/utils/contextos-disponibles';
import { rutaInicialParaContexto } from '@/utils/paneles-contexto';

interface DashboardContextualProps {
  contexto: ContextoActivo;
  vistaInicial: Vista;
}

function DashboardContextual({ contexto, vistaInicial }: DashboardContextualProps) {
  const [pila, setPila] = useState<Vista[]>([vistaInicial]);

  function avanzar(nueva: Vista) {
    setPila((prev) => [...prev, nueva]);
  }

  function volver() {
    setPila((prev) => (prev.length > 1 ? prev.slice(0, -1) : prev));
  }

  function irARed(redId: string) {
    setPila((prev) => {
      const existe = prev.findIndex((vista) => vista.tipo === 'red' && vista.redId === redId);
      if (existe >= 0) return prev.slice(0, existe + 1);
      return [...prev, { tipo: 'red', redId }];
    });
  }

  const vista = pila[pila.length - 1];
  const esSupervisorDeLaRedActiva =
    vista.tipo === 'red'
    && contexto.alcance === 'RED'
    && contexto.redId === vista.redId
    && contexto.cargoRed === 'SUPERVISOR';

  return (
    <div className="flex flex-col gap-5">
      {pila.length > 1 && (
        <Button
          variant="ghost"
          size="sm"
          className="w-fit gap-1.5 rounded-xl text-muted-foreground hover:text-foreground"
          onClick={volver}
        >
          <ArrowLeft className="h-4 w-4" />
          Volver
        </Button>
      )}

      {vista.tipo === 'pastor' && <DashboardPastor onSeleccionarIglesia={(iglesiaId) => avanzar({ tipo: 'supervisor', iglesiaId })} />}
      {vista.tipo === 'supervisor' && <DashboardSupervisor iglesiaId={vista.iglesiaId} onSeleccionarRed={irARed} />}
      {vista.tipo === 'red' && (
        <DashboardLiderRed
          redId={vista.redId}
          esSublider={esSupervisorDeLaRedActiva}
          onSeleccionarCdp={(cdpId) => avanzar({ tipo: 'cdp', cdpId, esSublider: false })}
        />
      )}
      {vista.tipo === 'cdp' && <DashboardLiderCdp casaDePazId={vista.cdpId} esSublider={vista.esSublider}
        indicadoresLider={contexto.rolUI === "LIDER_CDP" && contexto.alcance === "CDP" && contexto.cdpId === vista.cdpId} />}
    </div>
  );
}

export function Dashboard() {
  const [search] = useSearchParams();
  const escritorio = useMediaQuery('(min-width: 1024px)');
  const { contextoActivo, contextosDisponibles } = useContextoActivo();

  if (!contextoActivo) {
    // KAN-376 seguimiento (2026-09-13): mandar siempre a SELECCIONAR_ROL acá
    // rebotaba en loop infinito (parpadeo) contra el guard equivalente de esa
    // pantalla (opcionesContextuales.length <= 1 -> vuelve para acá) apenas
    // una cuenta con 0 roles resueltos podía llegar al Dashboard -- posible
    // desde que una invitación real sin Persona todavía deja de estar
    // bloqueada antes de PrivateLayout. Solo tiene sentido elegir si hay más
    // de una opción; con 0 o 1 no hay nada que elegir (mismo criterio que ya
    // usa PrivateLayout para esta misma redirección).
    if (contextosDisponibles && contextosDisponibles.length > 1) {
      return <Navigate to={ROUTES.SELECCIONAR_ROL} replace />;
    }
    return (
      <div className="flex flex-col items-center gap-2 rounded-2xl border border-dashed border-border p-10 text-center text-muted-foreground">
        <p className="font-medium text-foreground">Todavía no tenés ningún rol asignado en esta iglesia.</p>
        <p className="text-sm">Completá tu membresía o esperá a que te asignen un cargo para ver tu panel.</p>
      </div>
    );
  }

  if (contextoActivo.rolUI === 'SUBLIDER_CDP' && contextoActivo.alcance === 'CDP') return <LeaderHome key={contextoActivo.clave} cdpId={contextoActivo.cdpId} esSublider />;
  if (!escritorio && contextoActivo.rolUI === 'LIDER_CDP' && contextoActivo.alcance === 'CDP' && search.get('vista') !== 'indicadores') return <LeaderHome key={contextoActivo.clave} cdpId={contextoActivo.cdpId}/>;

  if (contextoActivo.alcance === 'RED') return <InicioRed key={contextoActivo.clave} contexto={contextoActivo} />;

  const vistaInicial = vistaInicialParaContexto(contextoActivo);
  if (!vistaInicial) {
    return <Navigate to={rutaInicialParaContexto(contextoActivo)} replace />;
  }

  // La clave fuerza un remount sin pintar datos del contexto anterior durante
  // el cambio entre dos Redes o Casas de Paz del mismo usuario.
  return <DashboardContextual key={contextoActivo.clave} contexto={contextoActivo} vistaInicial={vistaInicial} />;
}
