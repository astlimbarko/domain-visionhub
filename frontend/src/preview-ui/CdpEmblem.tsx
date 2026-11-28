import { useId, type ReactNode } from 'react';
import { EMBLEMAS_CDP } from './mobile-cdp/emblemas';
import { withBasePath } from '@/utils/base-path';
import {
  Baby, BadgeCheck, BookOpen, CalendarCheck, CalendarClock, CalendarDays,
  CalendarPlus, CalendarRange, Church, ClipboardList, Droplets, Flag, Flame,
  HandHeart, HeartHandshake, History, Home, IdCard, MapPin, MessageSquareQuote,
  ListChecks, Network, NotebookPen, PenLine, ShieldCheck, Sprout, Target, Ticket, UserCheck, UserRoundPlus, Wallet,
  Users, type LucideIcon,
} from 'lucide-react';

// Each concept keeps its silhouette and color at every screen size.
const identities = {
  miembros: { icon: Users, color: '#7463c5' },
  ninos: { icon: Baby, color: '#d68a3b' },
  evangelizados: { icon: Sprout, color: '#dc9b0b' },
  reunion: { icon: CalendarCheck, color: '#3489a1' },
  discipulos: { icon: BookOpen, color: '#497fbc' },
  creyentes: { icon: UserCheck, color: '#409b83' },
  simpatizantes: { icon: HeartHandshake, color: '#c47c68' },
  bautizados: { icon: Droplets, color: '#329db9' },
  afirmados: { icon: BadgeCheck, color: '#6372b8' },
  sublideres: { icon: ShieldCheck, color: '#a362a7' },
  ministerios: { icon: Church, color: '#9a8353' },
  testimonio: { icon: MessageSquareQuote, color: '#b66586' },
  historial: { icon: History, color: '#a84465' },
  calendario: { icon: CalendarDays, color: '#c2a329' },
  proximos: { icon: CalendarClock, color: '#66819b' },
  metas: { icon: Target, color: '#a47845' },
  lugar: { icon: MapPin, color: '#688753' },
  perfil: { icon: Home, color: '#8760ae' },
  membresia: { icon: IdCard, color: '#596b8f' },
  reporte: { icon: ClipboardList, color: '#5d73a5' },
  red: { icon: Network, color: '#638d91' },
  periodo: { icon: CalendarRange, color: '#867eac' },
  objetivo: { icon: Flag, color: '#ad775d' },
  nuevaPersona: { icon: UserRoundPlus, color: '#8670bc' },
  nuevoEvento: { icon: CalendarPlus, color: '#b68f32' },
  nuevoEvangelizado: { icon: HandHeart, color: '#c17a23' },
  constancia: { icon: Flame, color: '#c45f49' },
  boletas: { icon: Ticket, color: '#7c8973' },
  asistencia: { icon: ListChecks, color: '#457e91' },
  informacion: { icon: NotebookPen, color: '#526da6' },
  finanzas: { icon: Wallet, color: '#4e8c74' },
  narracion: { icon: PenLine, color: '#94705c' },
} satisfies Record<string, { icon: LucideIcon; color: string }>;

const labels: Record<string, keyof typeof identities> = {
  Miembros: 'miembros', 'Miembros de la Casa de Paz': 'miembros',
  Niños: 'ninos', Evangelizados: 'evangelizados', 'Evangelizados del mes': 'evangelizados',
  'Personas registradas': 'evangelizados', 'Última reunión': 'reunion',
  Discípulos: 'discipulos', Creyentes: 'creyentes', Simpatizantes: 'simpatizantes',
  Bautizados: 'bautizados', Afirmados: 'afirmados', Sublíderes: 'sublideres',
  'Ministerios por personas': 'ministerios', Testimonio: 'testimonio',
  'Reportes recientes': 'historial', Calendario: 'calendario', Próximos: 'proximos',
  'Nueva persona': 'nuevaPersona', 'Nuevo evento': 'nuevoEvento',
  'Nuevo evangelizado': 'nuevoEvangelizado', Membresía: 'membresia',
  'Lugar de reunión': 'lugar', 'Calendario de evangelismo': 'periodo',
  Asistencia: 'asistencia', 'Información general': 'informacion',
  Finanzas: 'finanzas', Testimonios: 'testimonio', Evangelismo: 'evangelizados',
};

// Existing mobile artwork is the source of truth for module identities.
const moduleArtwork: Partial<Record<keyof typeof identities, string>> = {
  miembros: EMBLEMAS_CDP.miembros,
  calendario: EMBLEMAS_CDP.calendario,
  historial: EMBLEMAS_CDP.historialReportes,
  perfil: EMBLEMAS_CDP.perfil,
  membresia: EMBLEMAS_CDP.membresia,
  reporte: EMBLEMAS_CDP.reporte,
  asistencia: EMBLEMAS_CDP.asistencia,
};
const labelArtwork: Record<string, string> = {
  Evangelismo: EMBLEMAS_CDP.evangelismo,
};

export function CdpEmblem({ icon: Original, label, fallback, size = 40 }: {
  icon: LucideIcon; label?: string; fallback?: ReactNode; size?: number;
}) {
  const id = useId().replaceAll(':', '');
  const key = label?.startsWith('¿Qué se desató') ? 'narracion' : label && labels[label];
  const identity = key ? identities[key] : Object.values(identities).find(item => item.icon === Original);
  const Icon = identity?.icon ?? Original;
  const color = identity?.color ?? '#73889a';
  const artwork = (label && labelArtwork[label]) || (key ? moduleArtwork[key] : undefined);
  return (
    <span className={fallback ? 'cdp-emblem-switch' : 'cdp-emblem'} aria-hidden="true">
      {artwork ? <img className="cdp-emblem-art" src={withBasePath(artwork)} alt="" width={size} height={size}
        style={{ width: size, height: size }} /> : <svg className="cdp-emblem-art" style={{ width: size, height: size }} width={size} height={size} viewBox="0 0 64 64" focusable="false">
        <defs>
          <linearGradient id={`${id}-tone`} x2="1" y2="1">
            <stop stopColor={color} /><stop offset="1" stopColor={color} stopOpacity=".82" />
          </linearGradient>
          <clipPath id={`${id}-edge`}><circle cx="32" cy="32" r="29.35" /></clipPath>
        </defs>
        <g clipPath={`url(#${id}-edge)`}>
          <circle cx="32" cy="32" r="30" fill={`url(#${id}-tone)`} />
          <path d="M-4 43C13 39 19 16 39 10c10-3 19-2 29 1V0H0Z" fill="#fff" opacity=".14" />
          <path d="M0 55c16 0 27-4 39-15 8-8 16-14 29-17v42H0Z" fill="#fff" opacity=".13" />
          <Icon x={17} y={17} width={30} height={30} style={{ width: 30, height: 30, color: '#fff', strokeWidth: 1.5 }} color="#fff" strokeWidth={1.5} />
        </g>
      </svg>}
      {fallback && <span className="cdp-emblem-legacy">{fallback}</span>}
    </span>
  );
}
