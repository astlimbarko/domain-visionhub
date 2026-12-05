import { useOpcionesRolContextuales } from '@/hooks/useOpcionesRolContextuales';
import { ContenidoPanelRed } from '@/components/layout/ContenidoPanelRed';
import { usaDisenoCasaDePaz } from '@/preview-ui/cdp-presentation';
import { CargandoVistaCdp } from '@/preview-ui/mobile-cdp/CargandoVistaCdp';
import '@/preview-ui/mobile-cdp/report-hero.css';
import '@/preview-ui/mobile-cdp/report-steps.css';
import '@/preview-ui/mobile-cdp/attendance.css';
import '@/preview-ui/mobile-cdp/calendario-cdp.css';
import '@/preview-ui/mobile-cdp/evangelismo-banner.css';
import '@/preview-ui/mobile-cdp/evangelismo-mobile.css';
import '@/preview-ui/mobile-cdp/historial-reportes.css';
import '@/preview-ui/mobile-cdp/personas-cdp.css';
import '@/preview-ui/mobile-cdp/perfil-cdp.css';
import '@/preview-ui/mobile-cdp/dashboard-indicadores.css';
import { EMBLEMAS_CDP } from '@/preview-ui/mobile-cdp/emblemas';
import { AppearanceContext } from '@/preview-ui/appearance-context';
import '@/preview-ui/mobile-cdp/mobile-nav.css';
import { CasasDePazLogo } from '@/preview-ui/mobile-cdp/CasasDePazLogo';
import { withBasePath } from '@/utils/base-path';
import useMediaQuery from '@mui/material/useMediaQuery';
import { LeaderMobileMenuContext, LEADER_MOBILE_QUERY } from '@/preview-ui/mobile-cdp/menu-context';
import '@/preview-ui/mobile-cdp/mobile-shell.css';
import '@/preview-ui/mobile-cdp/adminlte-mobile.css';
import { AppearanceToggle } from '@/preview-ui/AppearanceProvider';
import { useEffect, useContext, type ReactNode, memo, useCallback, useMemo, useRef, useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { useQueryClient } from '@tanstack/react-query';
import { LogOut, X, Home, CalendarDays, LayoutGrid, Menu, ChevronDown, UserCog, Repeat, LifeBuoy, Search, ArrowLeft, Handshake } from 'lucide-react';
import { cn } from '@/lib/utils';
import { permitePrecargaAutomatica, precargarPanelCdp, precargarRuta } from '@/utils/precarga-rutas';
import { Button } from '@/components/ui/button';
import { Spinner } from '@/components/ui/spinner';
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu';
import { Sheet, SheetContent, SheetFooter, SheetHeader, SheetTitle } from '@/components/ui/sheet';
import { useAuthStore } from '@/store/auth.store';
import { cerrarSesion } from '@/services/auth.service';
import { useMiTitulo } from '@/hooks/useMiTitulo';
import { useMisRoles } from '@/hooks/useDashboard';
import { useContextoActivo } from '@/hooks/useContextoActivo';
import { useVolverAlConstructor } from '@/hooks/useVolverAlConstructor';
import type { NavItem } from '@/utils/permisos';
import { obtenerPanelContexto } from '@/utils/paneles-contexto';
import { NotificacionesBell } from '@/components/layout/NotificacionesBell';
import type { ContextoActivo } from '@/types/contexto-activo.types';
import { ROUTES } from '@/utils/constants';
import { ColaboradorAvisoVencimiento } from '@/components/colaborador/ColaboradorAvisoVencimiento';

interface Sombrero { key: string; label: string; contexto: ContextoActivo; }

const EMPTY_SOMBREROS: Sombrero[] = [];
const EMPTY_NAV: NavItem[] = [];

const CORREO_SOPORTE = 'soporte@somoscdv.com';

// KAN-405: "Colaborar" -- ítem fijo abajo del todo del menú lateral, mismo
// lugar/estilo que SoporteFooter, antes del botón de salir. Accesible para
// CUALQUIER rol (Link interno, no mailto) -- no depende de navItems del
// panel activo.
function ColaborarFooter({ onClick, className, oscuro }: { onClick?: () => void; className?: string; oscuro?: boolean }) {
  return (
    <Link
      to={ROUTES.COLABORAR}
      onClick={onClick}
      title="Colaborar con otra área usando un código"
      className={cn(
        'flex items-center gap-2 rounded-xl px-2.5 py-2 text-[12px] font-medium transition-colors',
        oscuro ? 'text-white/70 hover:bg-white/10 hover:text-white' : 'text-muted-foreground hover:bg-sidebar-accent hover:text-foreground',
        className
      )}
    >
      <Handshake className="h-4 w-4 shrink-0" />
      <span className="truncate">Colaborar</span>
    </Link>
  );
}

// 2026-10-07 (pedido del owner): se quitó el botón "Mi Evangelismo" del pie del
// menú lateral (antes KAN-433, EvangelistaFooter con ícono de fuego). La
// decisión es que Evangelismo personal pase a ser un ROL completo al que la
// persona cambia (panel minimalista propio), no una opción suelta en el menú.
// La funcionalidad de fondo (ruta ROUTES.EVANGELISTA, páginas, hooks y backend
// de Evangelista personal) queda INTACTA -- Daniel la retoma como rol. Solo se
// removió este acceso del AppShell.

// Bloque discreto de soporte institucional, al pie del menú lateral (15-gestion-
// administrativa, REQ-UI-1). Abre el cliente de correo con asunto/cuerpo
// prellenados -- no es un formulario propio, para no construir/mantener
// backend solo para esto. Compactado a una sola línea con el correo a la
// vista (antes eran 2 líneas de texto largo sin decir el correo -- pedido
// del owner, 2026-08-04, aplica a todos los sidebars del sistema).
function SoporteFooter({ href, correo, onClick, className, oscuro }: { href: string; correo: string; onClick?: () => void; className?: string; oscuro?: boolean }) {
  return (
    <a
      href={href}
      onClick={onClick}
      title="¿Encontraste un problema? Escribinos"
      className={cn(
        'flex items-center gap-2 rounded-xl px-2.5 py-2 text-[12px] transition-colors',
        oscuro ? 'text-white/60 hover:bg-white/10 hover:text-white' : 'text-muted-foreground hover:bg-sidebar-accent hover:text-foreground',
        className
      )}
    >
      <LifeBuoy className="h-4 w-4 shrink-0" />
      <span className="truncate">{correo}</span>
    </a>
  );
}

type EntradaNav = { tipo: 'item'; item: NavItem } | { tipo: 'grupo'; nombre: string; items: NavItem[] };

/** KAN-411: ítems consecutivos con el mismo `NavItem.grupo` (ej.
 * "Evangelismo", "Afirmación") se colapsan en un solo acordeón -- alcanza
 * con adyacencia simple porque ya vienen contiguos en su arreglo de origen
 * (`CATALOGO_NAV`), sin necesidad de reordenar. Un grupo que termina con 1
 * solo ítem (ej. Líder de Red, que solo ve "Evangelismo" suelto sin
 * "Personas evangelizadas" al lado) se aplana de vuelta a link normal --
 * evita una carpeta redundante de 1 elemento. */
function agruparNavItems(items: NavItem[]): EntradaNav[] {
  const agrupado: EntradaNav[] = [];
  for (const item of items) {
    const ultimo = agrupado[agrupado.length - 1];
    if (item.grupo && ultimo?.tipo === 'grupo' && ultimo.nombre === item.grupo) {
      ultimo.items.push(item);
    } else if (item.grupo) {
      agrupado.push({ tipo: 'grupo', nombre: item.grupo, items: [item] });
    } else {
      agrupado.push({ tipo: 'item', item });
    }
  }
  return agrupado.flatMap((entrada) => (entrada.tipo === 'grupo' && entrada.items.length === 1 ? [{ tipo: 'item' as const, item: entrada.items[0] }] : [entrada]));
}

type SubEntrada = { tipo: 'item'; item: NavItem } | { tipo: 'subgrupo'; nombre: string; items: NavItem[] };

/** KAN-491: segundo nivel de agrupación, DENTRO de un grupo ya abierto. Mismo
 * criterio que agruparNavItems pero por `subgrupo` -- ítems consecutivos con el
 * mismo `subgrupo` se colapsan en un sub-acordeón. Los que no tienen subgrupo
 * quedan sueltos. No se aplana el subgrupo de 1 ítem: si el owner lo definió,
 * se respeta la carpeta. */
function agruparPorSubgrupo(items: NavItem[]): SubEntrada[] {
  const out: SubEntrada[] = [];
  for (const item of items) {
    const ultimo = out[out.length - 1];
    if (item.subgrupo && ultimo?.tipo === 'subgrupo' && ultimo.nombre === item.subgrupo) {
      ultimo.items.push(item);
    } else if (item.subgrupo) {
      out.push({ tipo: 'subgrupo', nombre: item.subgrupo, items: [item] });
    } else {
      out.push({ tipo: 'item', item });
    }
  }
  return out;
}

/** Sub-acordeón de segundo nivel (dentro de un GrupoNavAcordeon). Mismo estilo
 * que el grupo pero con el chip más chico y la etiqueta en peso medio, para que
 * se lea como una carpeta anidada y no compita con el header del departamento. */
function SubgrupoNavAcordeon({
  nombre,
  items,
  oscuro,
  activo,
  renderItem,
}: {
  nombre: string;
  items: NavItem[];
  oscuro?: boolean;
  activo: boolean;
  renderItem: (item: NavItem) => ReactNode;
}) {
  const [abierto, setAbierto] = useState(activo);
  const Icono = items[0].icon;
  return (
    <div className="flex flex-col gap-0.5">
      <button
        type="button"
        onClick={() => setAbierto((a) => !a)}
        className={cn(
          'flex items-center gap-2.5 rounded-xl px-2.5 py-2 text-[13px] font-medium transition-colors',
          oscuro ? 'text-white/80 hover:bg-white/10' : 'text-foreground/80 hover:bg-sidebar-accent'
        )}
      >
        <span
          className="flex h-7 w-7 shrink-0 items-center justify-center rounded-lg"
          style={{ backgroundColor: `color-mix(in oklab, ${items[0].color} 13%, transparent)` }}
        >
          <Icono className="h-[16px] w-[16px]" style={{ color: items[0].color }} />
        </span>
        <span className="flex-1 truncate text-left">{nombre}</span>
        <ChevronDown className={cn('h-3.5 w-3.5 shrink-0 transition-transform', abierto && 'rotate-180', oscuro ? 'text-white/50' : 'text-muted-foreground')} />
      </button>
      {abierto && <div className="flex flex-col gap-0.5 pl-[30px]">{items.map(renderItem)}</div>}
    </div>
  );
}

/** Header colapsable de un grupo -- mismo estilo que ya usaba el header fijo
 * de Dashboard con varios roles/sombreros (`text-[13px] font-semibold`), acá
 * además clickeable. Arranca abierto solo si la ruta activa está adentro del
 * grupo (para no esconder dónde está parado el usuario sin querer); después
 * de eso, el toggle manual del usuario manda. */
function GrupoNavAcordeon({
  nombre,
  items,
  oscuro,
  activo,
  renderItem,
  esRutaActiva,
}: {
  nombre: string;
  items: NavItem[];
  oscuro?: boolean;
  activo: boolean;
  renderItem: (item: NavItem) => ReactNode;
  esRutaActiva: (path: string) => boolean;
}) {
  const [abierto, setAbierto] = useState(activo);
  const Icono = items[0].icon;
  return (
    <div className="flex flex-col gap-0.5">
      <button
        type="button"
        onClick={() => setAbierto((a) => !a)}
        className={cn(
          'flex items-center gap-2.5 rounded-xl px-2.5 py-2 text-[13px] font-semibold transition-colors',
          oscuro ? 'text-white hover:bg-white/10' : 'text-foreground hover:bg-sidebar-accent'
        )}
      >
        <span
          className="flex h-7 w-7 shrink-0 items-center justify-center rounded-lg"
          style={{ backgroundColor: `color-mix(in oklab, ${items[0].color} 13%, transparent)` }}
        >
          <Icono className="h-[16px] w-[16px]" style={{ color: items[0].color }} />
        </span>
        <span className="flex-1 truncate text-left">{nombre}</span>
        <ChevronDown className={cn('h-3.5 w-3.5 shrink-0 transition-transform', abierto && 'rotate-180', oscuro ? 'text-white/50' : 'text-muted-foreground')} />
      </button>
      {abierto && (
        <div className="flex flex-col gap-0.5 pl-[30px]">
          {agruparPorSubgrupo(items).map((sub) =>
            sub.tipo === 'item' ? (
              renderItem(sub.item)
            ) : (
              <SubgrupoNavAcordeon
                key={sub.nombre}
                nombre={sub.nombre}
                items={sub.items}
                oscuro={oscuro}
                activo={sub.items.some((it) => esRutaActiva(it.path))}
                renderItem={renderItem}
              />
            )
          )}
        </div>
      )}
    </div>
  );
}

const EMBLEMAS_MENU_CDP: Partial<Record<string, string>> = {
  [ROUTES.DASHBOARD]: EMBLEMAS_CDP.dashboard,
  [ROUTES.CASAS_DE_PAZ]: EMBLEMAS_CDP.perfil,
  [ROUTES.REPORTES]: EMBLEMAS_CDP.reporte,
  [ROUTES.HISTORIAL_REPORTES]: EMBLEMAS_CDP.historialReportes,
  [ROUTES.HISTORIAL_ASISTENCIA]: EMBLEMAS_CDP.asistencia,
  [ROUTES.CALENDARIO]: EMBLEMAS_CDP.calendario,
  [ROUTES.PERSONAS]: EMBLEMAS_CDP.personas,
  [ROUTES.EVANGELISMO]: EMBLEMAS_CDP.evangelismo,
  [ROUTES.CONTROL_REPORTES]: EMBLEMAS_CDP.reporte,
  [ROUTES.VISITAS]: EMBLEMAS_CDP.calendario,
  [ROUTES.ANUNCIOS]: EMBLEMAS_CDP.papeletas,
};

const NavLinks = memo(function NavLinks({ onNavigate, navItems, sombreros, oscuro, emblemasCdp = false }: {
  onNavigate?: () => void;
  navItems: NavItem[];
  sombreros: Sombrero[];
  oscuro?: boolean;
  emblemasCdp?: boolean;
}) {
  const location = useLocation();
  const escritorio = useMediaQuery("(min-width: 768px)");
  const queryClient = useQueryClient();
  const personaId = useAuthStore((s) => s.personaId);
  const iglesiaActivaId = useAuthStore((s) => s.iglesiaActivaId) ?? undefined;
  const contextoActivo = useAuthStore((s) => s.contextoActivo);
  const setContextoActivo = useAuthStore((s) => s.setContextoActivo);

  // Al pasar el mouse (o el foco, para navegación por teclado) por un link,
  // ya se dispara la carga del módulo y del primer dato que va a pedir --
  // para cuando el click llega, ya no hay nada que esperar.
  function precargar(path: string) {
    precargarRuta(path, queryClient, personaId, iglesiaActivaId);
  }

  function renderItem({ icon: Icon, label, path, color }: NavItem) {
    const [pathname, query] = path.split('?');
    const inicioLider = emblemasCdp && contextoActivo?.rolUI === 'LIDER_CDP' && path === ROUTES.DASHBOARD && !escritorio;
    const activo = (location.pathname === pathname || location.pathname.startsWith(`${pathname}/`)) && (query ? location.search === `?${query}` : !inicioLider || !location.search.includes('vista=indicadores'));

    // Chip de color vivo por sección: el ícono en su color sobre una pastilla
    // teñida. Se satura un poco más cuando la sección está activa.
    const emblema = emblemasCdp ? EMBLEMAS_MENU_CDP[pathname] : undefined;
    const iconoChip = emblemasCdp ? (
      <span className="cdp-drawer-emblem" aria-hidden="true">
        {emblema ? (
          <img src={withBasePath(emblema)} alt="" width={46} height={46} />
        ) : (
          <span className="cdp-drawer-emblem-art" style={{
            backgroundColor: color,
          }}><Icon size={22} strokeWidth={1.8} /></span>
        )}
      </span>
    ) : (
      <span
        className="flex h-7 w-7 shrink-0 items-center justify-center rounded-lg transition-colors"
        style={{ backgroundColor: `color-mix(in oklab, ${color} ${activo ? 22 : 13}%, transparent)` }}
      >
        <Icon className="h-[16px] w-[16px]" style={{ color }} />
      </span>
    );

    if (path === ROUTES.DASHBOARD && sombreros.length > 1 && contextoActivo?.rolUI !== 'LIDER_CDP') {
      return (
        <div key={path} className="flex flex-col gap-0.5">
          <div className={cn('flex items-center gap-2.5 px-2.5 py-2 text-[13px] font-semibold', oscuro ? 'text-white' : 'text-foreground')}>
            {iconoChip}{label}
          </div>
          {sombreros.map((s) => {
            const activoSombrero = activo && contextoActivo?.clave === s.contexto.clave;
            return (
              <Link
                key={s.key}
                to={path}
                onClick={() => {
                  setContextoActivo(s.contexto);
                  onNavigate?.();
                }}
                onMouseEnter={() => precargar(path)} onFocus={() => precargar(path)} onPointerDown={() => precargar(path)}
                className={cn(
                  'truncate rounded-xl py-2 pr-3 pl-[44px] text-[13px] transition-all',
                  oscuro
                    ? cn('text-white/60 hover:bg-white/10 hover:text-white', activoSombrero && 'bg-white/10 font-medium text-white')
                    : cn('text-muted-foreground hover:bg-sidebar-accent hover:text-foreground', activoSombrero && 'bg-sidebar-accent font-medium text-foreground')
                )}>
                {s.label}
              </Link>
            );
          })}
        </div>
      );
    }

    return (
      <Link key={path} to={path} aria-current={activo ? 'page' : undefined} onClick={onNavigate}
        onMouseEnter={() => precargar(path)} onFocus={() => precargar(path)} onPointerDown={() => precargar(path)}
        className={cn(
          'flex items-center gap-2.5 rounded-xl px-2.5 py-2 text-[13px] font-medium transition-all',
          oscuro
            ? cn('hover:bg-white/10', activo ? 'bg-white/10 text-white' : 'text-white/60 hover:text-white')
            : cn('hover:bg-sidebar-accent', activo ? 'bg-sidebar-accent text-foreground' : 'text-muted-foreground hover:text-foreground')
        )}>
        {iconoChip}<span className="truncate">{label}</span>
      </Link>
    );
  }

  return (
    <nav className="flex flex-1 flex-col gap-0.5">
      {agruparNavItems(navItems).map((entrada) => {
        if (entrada.tipo === 'item') return renderItem(entrada.item);
        const esRutaActiva = (path: string) => location.pathname === path || location.pathname.startsWith(`${path}/`);
        const activoGrupo = entrada.items.some((item) => esRutaActiva(item.path));
        return <GrupoNavAcordeon key={entrada.nombre} nombre={entrada.nombre} items={entrada.items} oscuro={oscuro} activo={activoGrupo} renderItem={renderItem} esRutaActiva={esRutaActiva} />;
      })}
    </nav>
  );
});

export function AppShell({ children }: { children: ReactNode }) {
  const isolatedMenuTrigger = useRef<HTMLButtonElement | null>(null);
  const menuDragStart = useRef<{x:number;y:number} | null>(null);
  const [menuDragY, setMenuDragY] = useState(0);
  const nombreCompleto = useAuthStore((s) => s.nombreCompleto);
  const correo = useAuthStore((s) => s.correo);
  const iglesias = useAuthStore((s) => s.iglesias);
  const iglesiaActivaId = useAuthStore((s) => s.iglesiaActivaId);
  const setContextoActivo = useAuthStore((s) => s.setContextoActivo);
  const logout = useAuthStore((s) => s.logout);
  const [menuAbierto, setMenuAbierto] = useState(false);
  const navegandoDesdeMenu = useRef(false);
  const [cambiandoSeccion, setCambiandoSeccion] = useState(false);
  const openIsolatedMenu = useCallback((trigger: HTMLButtonElement | null) => {
    isolatedMenuTrigger.current = trigger;
    setMenuAbierto(true);
  }, []);
  // Buscador del navbar (KAN-74): hoy solo visual, sin funcionalidad todavia
  // -- ver esa tarea para programarlo. Arranca colapsado en una lupa (movil
  // Y desktop, mismo patron para "no contaminar la pantalla" -- pedido del
  // owner, 2026-08-04); un solo estado alcanza porque los 2 headers nunca
  // estan visibles a la vez (uno es sm:hidden, el otro hidden sm:flex).
  const [busquedaAbierta, setBusquedaAbierta] = useState(false);
  const [valorBusqueda, setValorBusqueda] = useState('');
  const navigate = useNavigate();
  const queryClient = useQueryClient();

  const { data: titulo } = useMiTitulo(iglesiaActivaId ?? undefined);

  const { contextoActivo, contextosDisponibles } = useContextoActivo();
  // KAN-339: "Volver al Constructor" -- null si no aplica (no se esta en modo
  // lectura). Vive en el navbar, no arriba del contenido de cada pagina
  // (pedido del owner 2026-09-10, quedaba pegado justo encima del banner de
  // color de cada Departamento).
  const volverAlConstructorBase = useVolverAlConstructor();
  // KAN-339 seguimiento (2026-09-10, pedido del owner): el boton dispara una
  // recarga completa (window.location.href dentro del hook), asi que sin
  // feedback se siente "colgado" un instante. Overlay local nomas para dar
  // esa señal -- no hace falta limpiar el estado despues, la pagina se
  // recarga entera.
  const [volviendoAlConstructor, setVolviendoAlConstructor] = useState(false);
  const volverAlConstructor = volverAlConstructorBase
    ? () => { setVolviendoAlConstructor(true); volverAlConstructorBase(); }
    : null;
  const panelContexto = useMemo(() => contextoActivo ? obtenerPanelContexto(contextoActivo) : null, [contextoActivo]);
  const rolUI = contextoActivo?.rolUI ?? null;
  const esOscuro = panelContexto?.temaOscuro ?? false;
  // Super Admin es un rol de plataforma, no pertenece a ninguna iglesia --
  // mostrar el nombre de la iglesia que este viendo (iglesiaActivaId, que
  // igual puede estar seteada) confundia (hallazgo en vivo verificando
  // KAN-377, 2026-09-13).
  const nombreMarca = rolUI === 'SUPER_ADMIN' ? 'VisionHub' : (iglesias.find((i) => i.id === iglesiaActivaId)?.nombre ?? 'Centro de Vida');
  // KAN-358 seguimiento (2026-09-10, pedido del owner tras probarlo en vivo):
  // Evangelismo (Lider de Departamento) tiene solo 2 pantallas que ya se
  // cruzan entre si con un boton en el hero -- el sidebar de escritorio
  // quedaba ocupando espacio sin aportar nada. Se oculta el <aside> (no se
  // borran los items del catalogo, "por si se usan en el futuro" -- ver
  // paneles-contexto.ts). Solo escritorio: en mobile no hay un sidebar fijo
  // que robe espacio, sigue mostrando el drawer normal.
  const ocultarSidebarDesktop = contextoActivo?.rolUI === 'LIDER_DEPARTAMENTO' && contextoActivo.departamentoCodigo === 'EVANGELISMO';
  const disenoCdp = usaDisenoCasaDePaz(rolUI);
  const contextoRed = contextoActivo?.alcance === 'RED' ? contextoActivo : null;
  const disenoCompartido = disenoCdp || !!contextoRed;
  const opcionesRed = useOpcionesRolContextuales(!!contextoRed);
  const ocultarEvangelismoRed = !!contextoRed && (!opcionesRed || opcionesRed.some(({ rolUI: rol }) => rol === 'LIDER_CDP'));
  const rutaInicioCdp = ROUTES.DASHBOARD;
  const colorNavbarRol = disenoCompartido ? undefined : panelContexto?.colorNavbar;
  const navbarClaro = disenoCompartido ? false : (panelContexto?.textoNavbarClaro ?? false);
  const estiloNavbarColor = colorNavbarRol ? { backgroundColor: colorNavbarRol } : undefined;
  const estiloSidebarColor = colorNavbarRol
    ? { backgroundColor: `color-mix(in oklab, ${colorNavbarRol} 10%, white)` }
    : undefined;

  const cargoLabel = panelContexto?.titulo ?? '';
  // El menú de cuenta (botón de perfil arriba a la derecha) muestra solo el
  // nombre -- el rol del panel activo ya se ve en el título de la sección
  // (cargoLabel, líneas de arriba/sidebar), repetirlo ahí era redundante
  // (pedido explícito del owner, 2026-08-21).
  const textoUsuario = nombreCompleto || correo || '';
  // El sidebar se obtiene exclusivamente del contexto elegido. Las demás
  // capacidades permanecen en el selector y nunca se suman a este menú.
  const officialNav = useMemo(() => (panelContexto?.navItems ?? EMPTY_NAV)
    .filter((item) => !ocultarEvangelismoRed || item.path !== ROUTES.EVANGELISMO)
    .map(item => rolUI === 'SUBLIDER_CDP' && item.path === ROUTES.DASHBOARD ? { ...item, label: 'Inicio' } : item),
  [panelContexto?.navItems, rolUI, ocultarEvangelismoRed]);
  const escritorioCdp = useMediaQuery('(min-width: 768px)') && disenoCdp;
  const navItems = useMemo(() => rolUI === 'LIDER_CDP' && !escritorioCdp ? [
    {icon:Home,label:'Inicio',path:ROUTES.DASHBOARD,color:'#2459c4'},
    ...officialNav.map(item=>item.path === ROUTES.DASHBOARD ? {...item,path:`${ROUTES.DASHBOARD}?vista=indicadores`} : item),
    {icon:Handshake,label:'Colaborar',path:ROUTES.COLABORAR,color:'#526176'},
  ] : escritorioCdp ? officialNav.filter(item => item.path !== ROUTES.MEMBRESIA_CDP) : officialNav, [rolUI, officialNav, escritorioCdp]);

  // Correo de soporte con contexto prellenado (rol, iglesia, sección) --
  // decisión del owner (15-gestion-administrativa, OQ-SOPORTE): facilita que
  // el usuario operativo describa el problema sin tener que copiar esos datos
  // a mano.
  const location = useLocation();
  const mobileViewport = useMediaQuery(LEADER_MOBILE_QUERY);
  const temaNavegacion = useContext(AppearanceContext)?.mode;
  const mobileLeader = mobileViewport && disenoCdp;
  useEffect(() => {
    if (!cambiandoSeccion) return;
    const main = document.querySelector('[data-mobile-leader="true"] main.cdp-content');
    if (!main) { setCambiandoSeccion(false); return; }
    let timer: ReturnType<typeof setTimeout> | undefined;
    const limite = setTimeout(() => setCambiandoSeccion(false), 8000);
    const comprobar = () => {
      clearTimeout(timer);
      if (main.querySelector('.cdp-cargando, .cargando-ruta')) return;
      timer = setTimeout(() => setCambiandoSeccion(false), 180);
    };
    const observer = new MutationObserver(comprobar);
    observer.observe(main, { childList: true, subtree: true });
    comprobar();
    return () => { clearTimeout(limite); clearTimeout(timer); observer.disconnect(); };
  }, [cambiandoSeccion, location.pathname, location.search]);

  useEffect(() => {
    if (!mobileLeader || !permitePrecargaAutomatica()) return;
    let vigente = true;
    const timer = window.setTimeout(() => {
      void precargarPanelCdp(() => vigente);
      for (const ruta of Object.values(EMBLEMAS_CDP)) {
        const imagen = new Image();
        imagen.src = withBasePath(ruta);
        void imagen.decode().catch(() => {});
      }
    }, 2000);
    return () => { vigente = false; window.clearTimeout(timer); };
  }, [mobileLeader]);

  const mobileLeaderHome = mobileViewport && location.pathname === ROUTES.DASHBOARD
    && (!!contextoRed || (disenoCdp && (rolUI === 'SUBLIDER_CDP' || new URLSearchParams(location.search).get('vista') !== 'indicadores')));
  // El cuerpo (no solo la barra/sidebar) también se oscurece, pero solo en
  // /administracion (y sus subpáginas, ej. /administracion/cuentas-huerfanas
  // -- KAN-424) -- otras páginas (Afirmación, etc.) siguen viviendo con el
  // cuerpo claro de siempre aunque el rol activo sea Super Admin.
  const esPanelAdmin = location.pathname.startsWith(ROUTES.ADMINISTRACION);
  const cuerpoSoporte = [
    'Hola equipo,',
    '',
    'Encontré un problema en el sistema. Estos son los detalles:',
    '',
    `- Usuario: ${textoUsuario || correo || 'N/D'}`,
    `- Rol: ${rolUI ?? 'N/D'}`,
    `- Iglesia: ${nombreMarca}`,
    `- Sección: ${location.pathname}`,
    '',
    'Descripción del problema:',
    '(Contá qué pasó, qué esperabas que pasara, y los pasos para reproducirlo)',
  ].join('\n');
  const mailtoSoporte = `mailto:${CORREO_SOPORTE}?subject=${encodeURIComponent('Reporte de incidencia')}&body=${encodeURIComponent(cuerpoSoporte)}`;

  // Sombreros para Dashboard multi-vista -- SOLO del mismo nivel que el
  // rolUI ya resuelto (determinarRolUI, permisos.ts: SUPER_ADMIN > PASTOR >
  // SUPERVISOR > LIDER_RED > LIDER_CDP > SUBLIDER_CDP). Antes se armaban
  // agregando TODOS los cargos que la persona tuviera sin importar su rol
  // activo -- un Supervisor que además fuera Sublíder de alguna CdP (cargo
  // "de sombra", no su rol operativo) veía "Panel operativo" mezclado con
  // "CdP (sub): ..." bajo el mismo Dashboard, como si fueran del mismo nivel
  // (pedido del owner, 2026-08-06: "los dashboards de los roles superiores
  // no deberían tener sus sombras de otros roles"). Ahora cada rama solo
  // deja pasar entradas del propio nivel -- para SUPERVISOR/LIDER_RED/
  // LIDER_CDP con más de una Red/CdP a cargo (multi-instancia real del mismo
  // nivel, no un rol distinto), sigue permitiendo elegir entre ellas.
  const { data: roles } = useMisRoles(iglesiaActivaId ?? undefined);
  const sombreros: Sombrero[] = [];
  if (rolUI === 'SUPERVISOR') {
    for (const contexto of contextosDisponibles ?? []) {
      if (contexto.rolUI === 'SUPERVISOR') {
        sombreros.push({ key: contexto.clave, label: titulo ?? 'Panel operativo', contexto });
      }
    }
  } else if (rolUI === 'LIDER_RED') {
    for (const contexto of contextosDisponibles ?? []) {
      if (contexto.alcance !== 'RED') continue;
      const red = roles?.redes_lider?.find((item) => item.id === contexto.redId);
      sombreros.push({
        key: contexto.clave,
        label: `${contexto.cargoRed === 'SUPERVISOR' ? 'Supervisión' : 'Red'}: ${red?.nombre ?? 'Sin nombre'}`,
        contexto,
      });
    }
  } else if (rolUI === 'LIDER_CDP') {
    for (const contexto of contextosDisponibles ?? []) {
      if (contexto.alcance !== 'CDP' || contexto.rolUI !== 'LIDER_CDP') continue;
      const cdp = roles?.cdp_lider?.find((item) => item.id === contexto.cdpId);
      sombreros.push({
        key: contexto.clave,
        label: `CdP: ${cdp?.etiqueta ?? 'Sin referencia'}`,
        contexto,
      });
    }
  }

  async function handleLogout() {
    await cerrarSesion();
    logout();
    // El QueryClient es un singleton que vive toda la pestaña -- sin esto,
    // el cache de datos cacheados por iglesiaId (no por usuario) sobrevive
    // al logout, y la siguiente cuenta que inicie sesion en la MISMA
    // iglesia ve por un instante los datos de la cuenta anterior (roles,
    // titulo, etc.) hasta que el refetch en segundo plano los corrige.
    // Bug real reportado por el owner, 2026-07-26.
    queryClient.clear();
  }

  function handleCambiarRol() {
    setContextoActivo(null);
    navigate(ROUTES.SELECCIONAR_ROL);
  }

  return (
    <LeaderMobileMenuContext.Provider value={openIsolatedMenu}>
    <div data-mobile-leader={(mobileViewport && disenoCompartido) || undefined} data-mobile-leader-home={mobileLeaderHome || undefined} data-preview-panel={disenoCompartido ? 'lider-cdp' : undefined} data-panel-red={!!contextoRed || undefined} className="flex min-h-svh flex-col bg-background">
      {mobileLeader && cambiandoSeccion && (
        <div data-cdp-navigation-loading style={{ position: "fixed", inset: 0, zIndex: 1600, display: "grid", alignItems: "center", background: "var(--background)" }}>
          <CargandoVistaCdp />
        </div>
      )}
      {/* KAN-405: visible en TODA la app mientras el permiso de Colaborador
          esté por vencer -- no solo en /colaborar (ver ese componente). */}
      <ColaboradorAvisoVencimiento />
      <div className="flex flex-1 flex-col bg-background sm:flex-row">
      {volviendoAlConstructor && (
        <div className="fixed inset-0 z-50 flex flex-col items-center justify-center gap-3 bg-background/80 backdrop-blur-sm">
          <Spinner className="h-8 w-8" />
          <p className="text-sm font-medium text-muted-foreground">Volviendo al Constructor...</p>
        </div>
      )}
      {/* El Super Admin trabaja directamente en Administración y abre cada
          organigrama desde su iglesia. Su menú lateral queda oculto en todos
          los tamaños hasta que exista un menú con nuevas funciones reales. */}
      <aside id="app-desktop-sidebar" data-cdp-part="sidebar"
        className={cn(
          'w-[250px] shrink-0 flex-col border-r',
          esOscuro || ocultarSidebarDesktop ? 'hidden' : 'hidden sm:flex',
          colorNavbarRol ? 'p-0' : 'p-4',
          esOscuro ? 'border-white/10 bg-[#0a0e1a]' : colorNavbarRol ? 'border-black/5' : 'border-sidebar-border bg-sidebar'
        )}
        style={!colorNavbarRol ? estiloSidebarColor : undefined}
      >
        {colorNavbarRol ? (
          // Misma altura/borde que la barra superior de escritorio de acá
          // abajo -- juntas forman una sola barra de ancho completo (pedido
          // del owner, 2026-08-04, ver opencode/red/2.png), aunque sigan
          // siendo 2 elementos separados en el DOM.
          <div className="flex h-[52px] shrink-0 items-center gap-3 border-b border-black/10 px-4" style={estiloNavbarColor}>
            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-[var(--brand-navy)]">
              <img src={withBasePath("/logo.png")} alt={nombreMarca} className="h-5 w-5 object-contain brightness-0 invert" />
            </div>
            <span className={cn('truncate text-[15px] font-bold tracking-tight', navbarClaro ? 'text-white' : 'text-sidebar-foreground')}>{nombreMarca}</span>
          </div>
        ) : (
          <div className="mb-6 flex items-center gap-3 px-3 pt-1">
            {disenoCdp ? <CasasDePazLogo compact /> : (
              <>
                <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-[var(--brand-navy)]">
                  <img src={withBasePath("/logo.png")} alt={nombreMarca} className="h-5 w-5 object-contain brightness-0 invert" />
                </div>
                <span className={cn('text-[15px] font-bold tracking-tight', esOscuro ? 'text-white' : 'text-sidebar-foreground')}>{nombreMarca}</span>
              </>
            )}
          </div>
        )}
        <div className={cn('flex flex-1 flex-col', colorNavbarRol && 'p-4')} style={colorNavbarRol ? estiloSidebarColor : undefined}>
          <NavLinks emblemasCdp={escritorioCdp} navItems={navItems} sombreros={disenoCdp ? EMPTY_SOMBREROS : sombreros} oscuro={esOscuro} />
          <div className={cn('mt-2 flex flex-col gap-0.5 border-t pt-3', esOscuro ? 'border-white/10' : 'border-sidebar-border')}>
            {rolUI !== 'LIDER_CDP' && <ColaborarFooter oscuro={esOscuro} />}
            {rolUI !== 'LIDER_CDP' && <SoporteFooter href={mailtoSoporte} correo={CORREO_SOPORTE} oscuro={esOscuro} />}
          </div>
        </div>
      </aside>

      {/* Header mobile */}
      <header data-cdp-part="mobile-header"
        className={cn(
          disenoCdp ? 'flex items-center justify-between border-b sm:hidden' : 'flex items-center justify-between border-b px-4 py-3 sm:hidden',
          esOscuro ? 'border-white/10 bg-[#0a0e1a]' : colorNavbarRol ? 'border-black/10' : 'border-sidebar-border bg-sidebar'
        )}
        style={estiloNavbarColor}
      >
        <div className="flex min-w-0 items-center gap-3">
          {/* KAN-377: Super Admin (esOscuro) quedaba sin forma de abrir el
              drawer mobile -- este boton estaba excluido junto con el Sheet
              de abajo, y "Salir" solo vive dentro de ese Sheet. */}
          {!contextoRed && <Button
            variant="ghost"
            size="icon"
            aria-label="Abrir menú"
            className={cn('shrink-0 rounded-xl', navbarClaro ? 'text-white hover:bg-white/10' : 'text-sidebar-foreground hover:bg-sidebar-accent')}
            onClick={() => setMenuAbierto(true)}
          >
            <Menu className="h-5 w-5" />
          </Button>}
          {disenoCdp ? <CasasDePazLogo compact /> : (
            <>
              <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-[var(--brand-navy)]">
                <img src={withBasePath("/logo.png")} alt={nombreMarca} className="h-4.5 w-4.5 object-contain brightness-0 invert" />
              </div>
              {/* Con navbar de color propio (hoy Lider de Red), el header movil
                  dice el cargo -- no el nombre de la iglesia (pedido del owner,
                  2026-08-04, mismo criterio que la barra de escritorio). Se
                  queda visible aunque se abra el buscador -- si no entra,
                  trunca detrás del campo en vez de desaparecer del todo. */}
              <span className={cn('min-w-0 truncate text-[15px] font-bold', navbarClaro ? 'text-white' : 'text-sidebar-foreground')}>{colorNavbarRol ? cargoLabel : nombreMarca}</span>
            </>
          )}
        </div>
        <div className={cn('flex shrink-0 items-center gap-1', navbarClaro && 'text-white/70')}>
          {volverAlConstructor && (
            <Button
              variant="ghost"
              size="icon"
              aria-label="Volver al Constructor"
              className={cn('rounded-xl', navbarClaro ? 'text-white hover:bg-white/10' : 'text-sidebar-foreground hover:bg-black/5')}
              onClick={volverAlConstructor}
            >
              <ArrowLeft className="h-4.5 w-4.5" />
            </Button>
          )}
          {colorNavbarRol && (
            busquedaAbierta ? (
              // Buscador todavía no funcional (KAN-74) -- Enter no hace nada
              // (evita el submit del form), Escape cierra y limpia.
              <input
                autoFocus
                type="text"
                value={valorBusqueda}
                onChange={(e) => setValorBusqueda(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === 'Escape') { setBusquedaAbierta(false); setValorBusqueda(''); }
                  else if (e.key === 'Enter') e.preventDefault();
                }}
                onBlur={() => { if (!valorBusqueda) setBusquedaAbierta(false); }}
                placeholder="Buscar..."
                title="Buscador todavía no funcional"
                className="h-8 w-36 shrink-0 rounded-lg border border-white/20 bg-white/90 px-2.5 text-[13px] text-foreground placeholder:text-muted-foreground outline-none"
              />
            ) : (
              <Button
                variant="ghost"
                size="icon"
                aria-label="Buscar"
                className={cn('rounded-xl', navbarClaro ? 'text-white hover:bg-white/10' : 'text-sidebar-foreground hover:bg-black/5')}
                onClick={() => setBusquedaAbierta(true)}
              >
                <Search className="h-4.5 w-4.5" />
              </Button>
            )
          )}
          <NotificacionesBell />
          {disenoCompartido && <AppearanceToggle/>}
        </div>
      </header>

      {/* Drawer mobile */}
      <Sheet open={menuAbierto} onOpenChange={(open)=>{setMenuAbierto(open);setMenuDragY(0);menuDragStart.current=null;}}>
        <SheetContent overlayClassName={disenoCdp ? 'cdp-menu-overlay' : undefined} onCloseAutoFocus={event => {
            if (navegandoDesdeMenu.current) {
              event.preventDefault();
              navegandoDesdeMenu.current = false;
              return;
            }
            if (isolatedMenuTrigger.current?.isConnected) {
              event.preventDefault();
              isolatedMenuTrigger.current.focus({ preventScroll: true });
            }
          }} showCloseButton={!disenoCompartido} data-preview-panel={disenoCompartido ? 'lider-cdp-drawer' : undefined}
          side={disenoCompartido ? 'bottom' : 'left'}
          className={cn('flex w-[270px] flex-col border-none p-0', esOscuro ? 'bg-[#0a0e1a]' : !colorNavbarRol && 'bg-sidebar', disenoCompartido && 'gap-0')}
          // KAN-377: para Super Admin colorNavbarRol siempre existe ('#0A0E1A'),
          // asi que estiloSidebarColor (10% mezclado con blanco -- pensado para
          // navbars de color claro) pisaba el bg-[#0a0e1a] del tema oscuro via
          // style inline. Nunca se habia notado porque el Sheet estaba
          // inalcanzable para Super Admin hasta este fix.
          style={{...(esOscuro ? undefined : estiloSidebarColor), ...(disenoCompartido && menuDragY > 0 ? {transform:'translateY('+menuDragY+'px)',transition:'none'} : {})}}
        >
          {disenoCompartido && <div className="cdp-menu-drag-handle" aria-hidden="true"
            onPointerDown={e=>{menuDragStart.current={x:e.clientX,y:e.clientY};e.currentTarget.setPointerCapture(e.pointerId);}}
            onPointerMove={e=>{if(menuDragStart.current)setMenuDragY(Math.max(0,e.clientY-menuDragStart.current.y));}}
            onPointerUp={e=>{const start=menuDragStart.current;menuDragStart.current=null;setMenuDragY(0);if(start && e.clientY-start.y>80 && e.clientY-start.y>Math.abs(e.clientX-start.x))setMenuAbierto(false);}}
            onPointerCancel={()=>{menuDragStart.current=null;setMenuDragY(0);}}><span/></div>}
          <div className={disenoCompartido ? 'cdp-menu-scroll' : 'contents'}>
          <SheetHeader className={cn(disenoCompartido ? 'cdp-menu-header border-b p-0' : 'border-b px-5 py-4', esOscuro ? 'border-white/10' : 'border-sidebar-border')}>
            <SheetTitle className={cn('flex items-center gap-3', esOscuro ? 'text-white' : 'text-sidebar-foreground')}>
              {disenoCdp ? <CasasDePazLogo compact /> : (
                <>
                  <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-[var(--brand-navy)]">
                    <img src={withBasePath("/logo.png")} alt={nombreMarca} className="h-4.5 w-4.5 object-contain brightness-0 invert" />
                  </div>
                  <span className="text-[15px] font-bold">{nombreMarca}</span>
                </>
              )}
              {disenoCompartido && <button type="button" className="cdp-menu-close" aria-label="Cerrar menú" onClick={()=>{setMenuAbierto(false);setMenuDragY(0);menuDragStart.current=null;}}><X size={20}/></button>}
            </SheetTitle>
          </SheetHeader>
          <div className="flex flex-1 flex-col overflow-y-auto p-4">
            <NavLinks emblemasCdp={mobileViewport && disenoCompartido} onNavigate={() => { navegandoDesdeMenu.current = true; if (mobileLeader) setCambiandoSeccion(true); setMenuAbierto(false); }} navItems={disenoCdp ? navItems.filter(item => item.path !== ROUTES.DASHBOARD && (!mobileViewport || item.path !== ROUTES.MEMBRESIA_CDP)) : navItems} sombreros={disenoCdp ? EMPTY_SOMBREROS : sombreros} oscuro={esOscuro} />
          </div>
          <div className={cn('flex flex-col gap-0.5 border-t px-3 pt-3', esOscuro ? 'border-white/10' : 'border-sidebar-border')}>
            {rolUI !== 'LIDER_CDP' && <ColaborarFooter onClick={() => setMenuAbierto(false)} oscuro={esOscuro} />}
            {rolUI !== 'LIDER_CDP' && <SoporteFooter href={mailtoSoporte} correo={CORREO_SOPORTE} onClick={() => setMenuAbierto(false)} oscuro={esOscuro} />}
          </div>
          <SheetFooter className="gap-1 p-3">
            <button
              data-cdp-account onClick={() => { setMenuAbierto(false); navigate(ROUTES.CUENTA); }}
              className={cn(
                'flex items-center gap-2.5 rounded-xl px-2.5 py-2 text-[13px] font-medium transition-colors',
                esOscuro ? 'text-white hover:bg-white/10' : 'text-sidebar-foreground hover:bg-sidebar-accent'
              )}
            >
              <UserCog className="h-4 w-4" /> Mi cuenta
            </button>
            {contextosDisponibles && contextosDisponibles.length > 1 && (
              <button
                onClick={() => { setMenuAbierto(false); handleCambiarRol(); }}
                className={cn(
                  'flex items-center gap-2.5 rounded-xl px-2.5 py-2 text-[13px] font-medium transition-colors',
                  esOscuro ? 'text-white hover:bg-white/10' : 'text-sidebar-foreground hover:bg-sidebar-accent'
                )}
              >
                <Repeat className="h-4 w-4" /> Cambiar rol
              </button>
            )}
            <button
              onClick={async () => { setMenuAbierto(false); await handleLogout(); }}
              className="flex items-center gap-2.5 rounded-xl px-2.5 py-2 text-[13px] font-medium text-destructive transition-colors hover:bg-destructive/10"
            >
              <LogOut className="h-4 w-4" /> {disenoCompartido ? 'Cerrar sesión' : 'Salir'}
            </button>
          </SheetFooter>
          </div>
        </SheetContent>
      </Sheet>

      {disenoCompartido && mobileViewport && !mobileLeaderHome && (
        <nav className="cdp-mobile-nav" data-theme={temaNavegacion} aria-label="Navegación principal">
          <Link className="cdp-mobile-nav-item" to={rutaInicioCdp}><Home aria-hidden="true" /><span>Inicio</span></Link>
          <button type="button" className="cdp-mobile-nav-item cdp-mobile-nav-menu" aria-expanded={menuAbierto} onClick={() => setMenuAbierto(true)}>
            <LayoutGrid aria-hidden="true" /><span>Menú</span>
          </button>
          <Link className="cdp-mobile-nav-item" to={ROUTES.CALENDARIO} aria-current={location.pathname.startsWith(ROUTES.CALENDARIO) ? 'page' : undefined}>
            <CalendarDays aria-hidden="true" /><span>Calendario</span>
          </Link>
        </nav>
      )}
      {disenoCdp && !mobileViewport && <nav className="cdp-bottom-nav" aria-label="Navegación del líder">
      <Link to={rutaInicioCdp} aria-current={location.pathname === rutaInicioCdp && !location.search.includes('vista=indicadores') ? 'page' : undefined}><Home size={23}/><span>Inicio</span></Link>
      <button type="button" className="cdp-menu-launch" aria-expanded={menuAbierto} aria-label="Abrir menú del líder" onClick={()=>setMenuAbierto(true)}><span><LayoutGrid size={25}/><strong>Menú</strong></span><span className="cdp-menu-small-label">Menú</span></button>
      <Link to={ROUTES.CALENDARIO} aria-current={location.pathname.startsWith(ROUTES.CALENDARIO) ? 'page' : undefined}><CalendarDays size={23}/><span>Calendario</span></Link></nav>}
      {/* Content */}
      {/* KAN-367 (2026-09-17, pedido del owner): bg-muted/30 -> /80. --muted
          es un gris muy pálido (#f5f5f7); a /30-/50 no se notaba casi nada
          de diferencia contra blanco puro, hacía falta subir bastante la
          opacidad para que el contraste con las cards blancas se note de
          verdad. Pedido general de fondo, no específico de una pantalla
          (este wrapper es compartido por toda la app). */}
      <div data-cdp-part="desktop-workspace" className={cn('flex min-w-0 flex-1 flex-col', esOscuro && esPanelAdmin ? 'bg-[#12172a]' : 'bg-muted/80')}>
        {/* Barra superior delgada — solo en desktop; en móvil las acciones de
            cuenta viven en el pie del drawer. */}
        <header data-cdp-part="desktop-header"
          className={cn(
            'hidden items-center gap-4 border-b px-8 sm:flex',
            colorNavbarRol ? 'h-[52px]' : 'py-1.5',
            esOscuro ? 'border-white/10 bg-[#0a0e1a]' : colorNavbarRol ? 'border-black/10' : 'border-border bg-card'
          )}
          style={estiloNavbarColor}
        >
          {disenoCdp && !escritorioCdp && <CasasDePazLogo compact />}
          {!escritorioCdp && <div className="min-w-0 shrink-0">
            {esOscuro ? (
              // El panel de Super Admin es global (gestiona todas las iglesias a
              // la vez) -- elegir "iglesia activa" ahí no filtra nada y solo
              // confunde el flujo de rol (KAN-67), así que no se muestra el
              // selector mientras se actúa como Super Admin. Misma barra oscura
              // del módulo de Estructura Organizacional, solo el color -- el
              // resto de esta barra (campanita, menú de cuenta) queda igual.
              <p className="text-[13px] font-semibold text-white">Administración</p>
            ) : (
              // Antes había acá un selector de iglesia que aparecía para
              // cualquier rol con más de una iglesia asociada (bug: no era un
              // selector "oficial" de nada, solo confundía -- pedido del
              // owner, 2026-08-04). En su lugar, el cargo del rol activo.
              <p className={cn('text-[13px] font-semibold', navbarClaro ? 'text-white' : 'text-foreground')}>{cargoLabel}</p>
            )}
          </div>}
          <div className="flex-1" />
          <div className={cn('ml-auto flex items-center gap-1', navbarClaro && 'text-white/70')}>
          {volverAlConstructor && (
            <Button
              variant="ghost"
              size="sm"
              className={cn('gap-1.5 rounded-xl text-[13px]', navbarClaro ? 'text-white hover:bg-white/10' : 'text-muted-foreground hover:bg-muted hover:text-foreground')}
              onClick={volverAlConstructor}
            >
              <ArrowLeft className="h-3.5 w-3.5" />
              Volver al Constructor
            </Button>
          )}
          {colorNavbarRol && (
            // Buscador todavía no funcional (KAN-74) -- mismo patrón
            // colapsable que en móvil, para "no contaminar la pantalla"
            // (pedido del owner, 2026-08-04): arranca en una lupa, a la
            // izquierda de la campanita, y se despliega al hacer clic.
            busquedaAbierta ? (
              <input
                autoFocus
                type="text"
                value={valorBusqueda}
                onChange={(e) => setValorBusqueda(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === 'Escape') { setBusquedaAbierta(false); setValorBusqueda(''); }
                  else if (e.key === 'Enter') e.preventDefault();
                }}
                onBlur={() => { if (!valorBusqueda) setBusquedaAbierta(false); }}
                placeholder="Buscar..."
                title="Buscador todavía no funcional"
                className="h-8 w-48 rounded-lg border border-white/20 bg-white/90 px-2.5 text-[13px] text-foreground placeholder:text-muted-foreground outline-none"
              />
            ) : (
              <Button
                variant="ghost"
                size="icon"
                aria-label="Buscar"
                className={cn('rounded-xl', navbarClaro ? 'text-white hover:bg-white/10' : 'text-muted-foreground hover:bg-muted hover:text-foreground')}
                onClick={() => setBusquedaAbierta(true)}
              >
                <Search className="h-4 w-4" />
              </Button>
            )
          )}
          <NotificacionesBell />
          {disenoCompartido && <AppearanceToggle/>}
          {/* modal={false} (2026-09-06, bug real reportado por el owner): por
              default Radix bloquea el scroll del body al abrir el menu y
              agrega su propia compensacion de ancho de scrollbar
              (react-remove-scroll-bar, margin-right con !important) -- pero
              `html` ya fuerza `overflow-y: scroll` + `scrollbar-gutter:
              stable` (ver index.css, fix de 2026-08-27), asi que la
              scrollbar nunca desaparece y esa compensacion termina siendo un
              corrimiento de mas, no una correccion real. Con modal={false}
              el menu no bloquea el scroll (no hace falta, no es un dialogo
              que exija foco exclusivo) y el corrimiento desaparece. */}
          <DropdownMenu modal={false}>
            <DropdownMenuTrigger asChild>
              <button className={cn(
                'flex min-w-0 max-w-full items-center gap-2 rounded-lg px-2 py-1.5 text-[13px] transition-all',
                navbarClaro
                  ? 'text-white/80 hover:bg-white/10 hover:text-white'
                  : 'text-muted-foreground hover:bg-muted hover:text-foreground'
              )}>
                <div className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary text-[10px] font-bold text-primary-foreground">
                  {(nombreCompleto ?? correo ?? '?')[0]?.toUpperCase()}
                </div>
                <span className="max-w-[240px] truncate">{textoUsuario}</span>
                <ChevronDown className="h-3 w-3 shrink-0 opacity-40" />
              </button>
            </DropdownMenuTrigger>
            <DropdownMenuContent
              align="end"
              className={cn('w-44', esOscuro && 'border border-white/10 bg-[#0a0e1a] text-white')}
            >
              <DropdownMenuItem
                onSelect={() => navigate(ROUTES.CUENTA)}
                className={cn('gap-2', esOscuro && 'focus:bg-white/10 focus:text-white')}
              >
                <UserCog className="h-4 w-4" /> Mi cuenta
              </DropdownMenuItem>
              {contextosDisponibles && contextosDisponibles.length > 1 && (
                <DropdownMenuItem
                  onSelect={handleCambiarRol}
                  className={cn('gap-2', esOscuro && 'focus:bg-white/10 focus:text-white')}
                >
                  <Repeat className="h-4 w-4" /> Cambiar rol
                </DropdownMenuItem>
              )}
              <DropdownMenuItem
                onSelect={handleLogout}
                className={cn('gap-2 text-destructive focus:text-destructive', esOscuro && 'focus:bg-destructive/20')}
              >
                <LogOut className="h-4 w-4" /> {disenoCdp ? 'Cerrar sesión' : 'Salir'}
              </DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
          </div>
        </header>
        <main className={disenoCompartido ? 'cdp-content flex-1' : 'flex-1 p-5 sm:p-8'}>
          {contextoRed ? <ContenidoPanelRed>{children}</ContenidoPanelRed> : children}
        </main>
      </div>
      </div>
    </div>
    </LeaderMobileMenuContext.Provider>
  );
}
