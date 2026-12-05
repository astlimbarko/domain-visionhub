import useMediaQuery from '@mui/material/useMediaQuery';
import { useNavigate } from 'react-router-dom';
import { useMisRoles } from '@/hooks/useDashboard';
import { useOpcionesRolContextuales } from '@/hooks/useOpcionesRolContextuales';
import { useFotoPerfilPath, useUrlFotoPerfil } from '@/hooks/usePersonaFoto';
import { InicioCompartido } from '@/preview-ui/mobile-cdp/LeaderMobileHome';
import { EMBLEMAS_CDP } from '@/preview-ui/mobile-cdp/emblemas';
import { LEADER_MOBILE_QUERY } from '@/preview-ui/mobile-cdp/menu-context';
import { useAuthStore } from '@/store/auth.store';
import type { ContextoActivo } from '@/types/contexto-activo.types';
import { ROUTES, rutaConstructorResumen } from '@/utils/constants';

export function InicioRed({ contexto }: { contexto: Extract<ContextoActivo, { alcance: 'RED' }> }) {
  const navegar = useNavigate();
  const movil = useMediaQuery(LEADER_MOBILE_QUERY);
  const roles = useOpcionesRolContextuales();
  const lideraCasa = roles?.some(({ rolUI }) => rolUI === 'LIDER_CDP');
  const { data: asignaciones } = useMisRoles(contexto.iglesiaId);
  const red = asignaciones?.redes_lider?.find(({ id }) => id === contexto.redId);
  const nombre = useAuthStore((s) => s.nombreCompleto)?.trim() || 'Mi perfil';
  const nombreIglesia = useAuthStore((s) => s.iglesias.find(({ id }) => id === contexto.iglesiaId)?.nombre) || 'Centro de Vida';
  const personaId = useAuthStore((s) => s.personaId) ?? undefined;
  const { data: rutaFoto } = useFotoPerfilPath(personaId);
  const { data: foto } = useUrlFotoPerfil(rutaFoto);
  const accesos = [
    { id: 'casas', ruta: ROUTES.CASAS_DE_PAZ, titulo: 'Gestión de Casas de Paz', icono: EMBLEMAS_CDP.perfil },
    { id: 'reportes', ruta: ROUTES.CONTROL_REPORTES, titulo: 'Control de reportes', icono: EMBLEMAS_CDP.reporte },
    { id: 'constructor', ruta: rutaConstructorResumen(contexto.iglesiaId), titulo: 'Constructor', icono: EMBLEMAS_CDP.dashboard },
    lideraCasa
      ? { id: 'visitas', ruta: ROUTES.VISITAS, titulo: 'Visitas', icono: EMBLEMAS_CDP.calendario }
      : { id: 'evangelismo', ruta: roles ? ROUTES.EVANGELISMO : undefined, titulo: roles ? 'Evangelismo' : null,
        icono: roles ? EMBLEMAS_CDP.evangelismo : EMBLEMAS_CDP.dashboard, cargando: !roles },
  ];

  return (
    <InicioCompartido escritorio={!movil} nombreIglesia={nombreIglesia} nombre={nombre}
      cargo={contexto.cargoRed === 'SUPERVISOR' ? 'Supervisor de Red' : 'Líder de Red'}
      etiqueta="la Red" rutaPerfil={ROUTES.CUENTA} abrir={(ruta) => navegar(ruta)}
      perfil={{
        photoUrl: foto,
        networkName: red?.nombre.replace(/^red\s+/i, '') || 'Activa',
        networkColor: red?.color && /^#[0-9a-f]{6}$/i.test(red.color) ? red.color : '#65758b',
      }}
      accesos={accesos}
    />
  );
}
