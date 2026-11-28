import { usaDisenoCasaDePaz } from '@/preview-ui/cdp-presentation';
import { ArrowLeft } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { ROUTES } from '@/utils/constants';
import { useAuthStore } from '@/store/auth.store';

/**
 * Botón fijo (2026-09-11, pedido del owner) en las pantallas a las que se
 * llega desde un acceso rápido del Dashboard (Líder de Red, Supervisor de
 * Red, Líder/Sublíder de CdP) -- sin esto, probar otro acceso obligaba a
 * volver a buscar "Dashboard" en el menú lateral. Mismo estilo que el botón
 * "Volver" ya usado en pages/Dashboard.tsx para la pila de inspección.
 * Casa de Paz usa su navegación principal y omite este acceso redundante.
 */
export function VolverAlDashboard() {
  const navigate = useNavigate();
  const rol = useAuthStore((s) => s.contextoActivo?.rolUI ?? s.rolActivo);
  if (usaDisenoCasaDePaz(rol)) return null;
  return (
    <Button
      variant="ghost"
      size="sm"
      className="hidden w-fit gap-1.5 md:inline-flex rounded-xl text-muted-foreground hover:text-foreground"
      onClick={() => navigate(ROUTES.DASHBOARD)}
    >
      <ArrowLeft className="h-4 w-4" />
      Volver al Dashboard
    </Button>
  );
}
