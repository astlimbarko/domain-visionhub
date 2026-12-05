import { EMBLEMAS_CDP } from './emblemas';
import { CasasDePazLogo } from './CasasDePazLogo';
import { withBasePath } from '@/utils/base-path';
import { useCallback, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { useNavigate } from "react-router-dom";
import {
  CalendarDays,
  House,
  LayoutGrid,
  MapPin,
  UserRound,
} from "lucide-react";
import {
  useCargoVigenteCdp,
  useCdpPerfil,
  useDomicilioCdp,
} from "@/hooks/useCasasDePaz";
import { useFotoPerfilPath, useUrlFotoPerfil } from "@/hooks/usePersonaFoto";
import { useAuthStore } from "@/store/auth.store";
import { iniciales } from "@/components/shared/AvatarIniciales";
import { ROUTES } from "@/utils/constants";
import { AppearanceContext } from "../appearance-context";
import { AppearanceToggle } from "../AppearanceProvider";
import { LeaderMobileMenuContext } from "./menu-context";
import styles from "./mobile-cdp.css?inline";
import navStyles from "./mobile-nav.css?inline";

const shortcuts = [
  { id: "reporte", title: "Reporte Casa de Paz", icono: EMBLEMAS_CDP.reporte },
  { id: "asistencia", title: "Asistencia", icono: EMBLEMAS_CDP.asistencia },
  { id: "evangelismo", title: "Evangelismo", icono: EMBLEMAS_CDP.evangelismo },
  { id: "papeletas", title: "Papeletas", icono: EMBLEMAS_CDP.papeletas },
] as const;
const weekdays = [
  "Domingo",
  "Lunes",
  "Martes",
  "Miércoles",
  "Jueves",
  "Viernes",
  "Sábado",
];

function NetworkLogo() {
  return (
    <span className="network-logo">
      <img src={withBasePath("/mobile-cdp/network-emblem.png")} alt="" />
    </span>
  );
}

export function LeaderMobileHome({
  cdpId,
  networkName,
  networkColor,
  escritorio = false,
  esSublider = false,
}: {
  esSublider?: boolean;
  escritorio?: boolean;
  cdpId: string;
  networkName: string | null;
  networkColor: string | null;
}) {
  const navigate = useNavigate();
  const {
    data: leaders,
    isLoading,
    isError,
    refetch,
  } = useCargoVigenteCdp(cdpId, "LIDER_CDP");
  const { data: details } = useCdpPerfil(cdpId);
  const { data: address } = useDomicilioCdp(cdpId);
  const leader = leaders?.[0];
  const { data: photoPath } = useFotoPerfilPath(leader?.persona_id);
  const { data: photoUrl } = useUrlFotoPerfil(photoPath);
  const personaId = useAuthStore((state) => state.personaId);
  const name =
    leader?.nombre_completo ||
    (isLoading
      ? "Cargando líder…"
      : isError
        ? "No se pudo cargar el líder"
        : "Líder sin asignar");
  const profile = {
    photoUrl,
    address:
      [address?.calle, address?.numero].filter(Boolean).join(" ") ||
      address?.referencia ||
      "Dirección sin registrar",
    networkName: (
      details?.red_nombre ||
      networkName ||
      "Sin red asignada"
    ).replace(/^red\s+/i, ""),
    networkColor:
      networkColor && /^#[0-9a-f]{6}$/i.test(networkColor)
        ? networkColor
        : "#65758b",
  };
  const day =
    details?.dia_reunion != null
      ? weekdays[details.dia_reunion]
      : "Día por definir";
  const meetingTime = details?.hora_reunion?.slice(0, 5);
  const formattedTime =
    meetingTime && /^\d{2}:\d{2}$/.test(meetingTime)
      ? new Intl.DateTimeFormat("es-BO", {
          hour: "2-digit",
          minute: "2-digit",
          hour12: true,
        }).format(new Date(`2000-01-01T${meetingTime}:00`))
      : "Hora por definir";

  const rutas: Record<string, string> = {
    reporte: ROUTES.REPORTES,
    asistencia: ROUTES.HISTORIAL_ASISTENCIA,
    evangelismo: ROUTES.EVANGELISMO,
  };
  const abrir = (ruta: string) => navigate(ruta, { state: { casaDePazId: cdpId } });

  return (
    <InicioCompartido escritorio={escritorio} nombre={name}
      cargo={esSublider ? 'Sublíder de Casa de Paz' : 'Líder de Casa de Paz'}
      perfil={profile} etiqueta="Casa de Paz"
      abrir={abrir} rutaPerfil={leader?.persona_id === personaId ? ROUTES.CUENTA : ROUTES.CASAS_DE_PAZ}
      accesos={shortcuts.map(({ id, title, icono }) => ({
        id, titulo: id === 'reporte' ? <>Reporte<br />Casa de Paz</> : title,
        icono, ruta: rutas[id],
      }))}
      datos={(
        <>
          {isError && <button type="button" onClick={() => refetch()}>Reintentar cargar líder</button>}
          <div className="identity-meta">
            <span className="identity-address" title={profile.address}>
              <MapPin aria-hidden="true" />
              <span className="address-text">{profile.address}</span>
            </span>
            <span><CalendarDays aria-hidden="true" /> {day}, {formattedTime}</span>
          </div>
        </>
      )}
    />
  );
}

interface InicioCompartidoProps {
  escritorio?: boolean;
  nombre: string;
  cargo: string;
  etiqueta: string;
  perfil: { photoUrl?: string | null; networkName: string; networkColor: string };
  rutaPerfil: string;
  abrir: (ruta: string) => void;
  accesos: { id: string; titulo: ReactNode; icono: string; ruta?: string; cargando?: boolean }[];
  datos?: ReactNode;
  nombreIglesia?: string;
}

export function InicioCompartido({
  escritorio, nombre: name, cargo, etiqueta, perfil: profile, abrir, rutaPerfil, accesos, datos, nombreIglesia,
}: InicioCompartidoProps) {
  const appearance = useContext(AppearanceContext);
  const openMenu = useContext(LeaderMobileMenuContext);
  const [failedPhoto, setFailedPhoto] = useState<string | null>(null);
  const [shadow, setShadow] = useState<ShadowRoot | null>(null);
  const surfaceRef = useRef<HTMLDivElement>(null);
  const menuButtonRef = useRef<HTMLButtonElement>(null);
  const attachHost = useCallback((node: HTMLDivElement | null) => {
    if (node) setShadow(node.shadowRoot ?? node.attachShadow({ mode: "open" }));
  }, []);
  const dark = appearance?.mode === "dark";
  useEffect(() => {
    if (!shadow) return;
    const viewport = window.visualViewport;
    if (!viewport) return;
    function updateBottom() {
      if (!viewport) return;
      const gap = Math.max(
        0,
        window.innerHeight - viewport.height - viewport.offsetTop,
      );
      surfaceRef.current?.style.setProperty("--visual-bottom-gap", `${gap}px`);
    }
    updateBottom();
    viewport.addEventListener("resize", updateBottom);
    viewport.addEventListener("scroll", updateBottom);
    window.addEventListener("resize", updateBottom);
    return () => {
      viewport.removeEventListener("resize", updateBottom);
      viewport.removeEventListener("scroll", updateBottom);
      window.removeEventListener("resize", updateBottom);
    };
  }, [shadow]);

  return (
    <div ref={attachHost} data-leader-mobile-host="true">
      {shadow &&
        createPortal(
          <>
            <style>{styles + navStyles}</style>
            <div
              className={escritorio ? "cdp-app cdp-app-desktop" : "cdp-app"}
              data-theme={dark ? "dark" : "light"}
              ref={surfaceRef}
            >
              <header className="cdp-header">
                {nombreIglesia ? <span className="cdp-header-nombre">{nombreIglesia}</span> : <CasasDePazLogo />}
                <AppearanceToggle isolated />
              </header>

              <main className="cdp-main">
                <section
                  className="identity" data-inicio-red={!!nombreIglesia || undefined}
                  aria-label={`Perfil de ${etiqueta}`}
                >
                  <div className="identity-hero">
                    <div className="identity-person">
                      <button
                        className="profile-avatar"
                        onClick={() => abrir(rutaPerfil)}
                        aria-label={`Ver perfil de ${name}`}
                      >
                        <span className="avatar-fallback">
                          {iniciales(name) || <UserRound />}
                        </span>
                        {profile.photoUrl &&
                          failedPhoto !== profile.photoUrl && (
                            <img
                              src={profile.photoUrl}
                              alt=""
                              onError={() =>
                                setFailedPhoto(profile.photoUrl ?? null)
                              }
                            />
                          )}
                        <span
                          className="network-color"
                          style={{ backgroundColor: profile.networkColor }}
                          aria-label={`Color de la red ${profile.networkName}`}
                        />
                      </button>
                      <div className="identity-details">
                        <p className="identity-role">{cargo}</p>
                        <h1>{name}</h1>
                        {datos}
                      </div>
                    </div>
                    <img
                      className="hero-ribbon"
                      src={withBasePath("/mobile-cdp/hero-ribbon-v3.png")}
                      alt=""
                    />
                  </div>
                  <div className="network-signature">
                    <NetworkLogo />
                    <div className="network-wordmark">
                      <span>RED</span>
                      <strong style={{ color: dark ? "#f1f5ff" : "#073bc3" }}>
                        {profile.networkName}
                      </strong>
                      <svg
                        viewBox="0 0 120 16"
                        preserveAspectRatio="none"
                        aria-hidden="true"
                      >
                        <path
                          d="M2 8 Q12 -2 22 8 T42 8 T62 8 T82 8 T102 8 T118 8"
                          fill="none"
                          stroke="currentColor"
                          strokeWidth="2.5"
                          strokeLinecap="round"
                        />
                      </svg>
                    </div>
                  </div>
                </section>

                <section
                  className="access-section"
                  aria-labelledby="access-title"
                >
                  <div className="access-heading">
                    <h2 id="access-title">Acceso Rápido</h2>
                  </div>
                  <nav
                    className="access-grid"
                    aria-label={`Accesos de ${etiqueta}`}
                  >
                    {accesos.map(({ id, titulo, icono, ruta, cargando }) => (
                      <button key={id} type="button" className="access-card"
                        onClick={ruta ? () => abrir(ruta) : undefined} disabled={!ruta}>
                        <span className="access-icon">
                          <img src={withBasePath(icono)} alt="" width={52} height={52} />
                        </span>
                        <span className="access-label">{titulo}</span>
                        {!ruta && <small className="pending-label">{cargando ? 'Cargando…' : 'Próximamente'}</small>}
                      </button>
                    ))}
                  </nav>
                </section>
              </main>

              <nav className="cdp-mobile-nav" data-theme={dark ? "dark" : "light"} aria-label="Navegación principal">
                <button
                  className="cdp-mobile-nav-item"
                  onClick={() => abrir(ROUTES.DASHBOARD)}
                  aria-current="page"
                >
                  <House aria-hidden="true" />
                  <span>Inicio</span>
                </button>
                <button
                  ref={menuButtonRef}
                  className="cdp-mobile-nav-item cdp-mobile-nav-menu"
                  onClick={() => openMenu?.(menuButtonRef.current)}
                >
                  <LayoutGrid aria-hidden="true" />
                  <span>Menú</span>
                </button>
                <button className="cdp-mobile-nav-item" onClick={() => abrir(ROUTES.CALENDARIO)}>
                  <CalendarDays aria-hidden="true" />
                  <span>Calendario</span>
                </button>
              </nav>
            </div>
          </>,
          shadow,
        )}
    </div>
  );
}
