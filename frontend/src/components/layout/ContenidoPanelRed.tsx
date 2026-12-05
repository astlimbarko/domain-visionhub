import type { ReactNode } from 'react';
import { matchPath, useLocation } from 'react-router-dom';
import { EMBLEMAS_CDP } from '@/preview-ui/mobile-cdp/emblemas';
import { withBasePath } from '@/utils/base-path';
import { ROUTES } from '@/utils/constants';
import '@/preview-ui/panel-red.css';

const encabezados = [
  [ROUTES.CASAS_DE_PAZ, 'Gestión de Casas de Paz', EMBLEMAS_CDP.perfil],
  [ROUTES.PERSONAS, 'Personas de la Red', EMBLEMAS_CDP.personas],
  [ROUTES.CONTROL_REPORTES, 'Control de reportes', EMBLEMAS_CDP.reporte],
  [ROUTES.CALENDARIO, 'Calendario', EMBLEMAS_CDP.calendario],
  [ROUTES.EVANGELISMO, 'Evangelismo de Red', EMBLEMAS_CDP.evangelismo],
  [ROUTES.VISITAS, 'Visitas', EMBLEMAS_CDP.calendario],
] as const;

export function ContenidoPanelRed({ children }: { children: ReactNode }) {
  const { pathname } = useLocation();
  if (pathname === ROUTES.DASHBOARD) return <>{children}</>;

  const encabezado = encabezados.find(([ruta]) => matchPath(ruta, pathname));
  return (
    <div className="red-seccion">
      {encabezado && (
        <header className="calendario-cdp-identidad">
          <img src={withBasePath(encabezado[2])} alt="" width={44} height={44} />
          <h1 className="calendario-cdp-titulo">{encabezado[1]}</h1>
        </header>
      )}
      {children}
    </div>
  );
}
