import { useMemo, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { ChevronDown, ChevronRight, GitMerge, Home, Search, UserRound, Users, X } from 'lucide-react';
import { cn } from '@/lib/utils';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Skeleton } from '@/components/ui/skeleton';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { TarjetaHeader } from '@/components/shared/SeccionPerfil';
import { AZUL, VERDE, AMBAR, MORADO } from '@/components/dashboard/DashboardUI';
import { Timeline, type TimelineItem } from '@/components/shared/Timeline';
import { FichaPersonaSheet } from '@/components/personas/FichaPersonaSheet';
import { EMBLEMAS_CDP } from '@/preview-ui/mobile-cdp/emblemas';
import { withBasePath } from '@/utils/base-path';
import { usePersonasDeRed } from '@/hooks/usePersonas';
import type { PersonaDeRed } from '@/types/persona.types';

const GRIS = '#8e8e93';
const INDIGO = '#5856d6';

/** Cuántas personas se muestran antes de "Mostrar más" (escala a redes grandes). */
const LOTE = 12;

/** Color estable por estado, para el avatar y el acento de cada persona. */
const COLOR_POR_ESTADO: Record<string, string> = { CRE: VERDE, NC: AZUL, SIM: AMBAR, REC: MORADO };
const PALETA_FALLBACK = [AZUL, VERDE, AMBAR, MORADO];
function colorEstado(sigla: string | null): string {
  if (!sigla) return GRIS;
  if (COLOR_POR_ESTADO[sigla]) return COLOR_POR_ESTADO[sigla];
  let h = 0;
  for (const ch of sigla) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
  return PALETA_FALLBACK[h % PALETA_FALLBACK.length];
}

function iniciales(nombre: string): string {
  const p = nombre.trim().split(/\s+/);
  return ((p[0]?.[0] ?? '') + (p[1]?.[0] ?? '')).toUpperCase() || '?';
}

/** DATE 'YYYY-MM-DD' → 'DD/MM/YYYY' sin corrimiento de zona horaria. */
function fechaCorta(iso: string | null): string {
  if (!iso) return '—';
  const [y, m, d] = iso.split('-');
  return `${d}/${m}/${y}`;
}

function trailProcedencia(p: PersonaDeRed): TimelineItem[] {
  return p.procedencia.map((item, i) => ({
    id: `${p.persona_id}-${i}`,
    dotColor: item.vigente ? VERDE : item.por_fusion ? AMBAR : GRIS,
    titulo: (
      <span className="flex flex-wrap items-center gap-1.5">
        {item.etiqueta}
        {item.vigente && <Badge variant="secondary" className="rounded-full text-[10px]">Actual</Badge>}
        {item.por_fusion && (
          <Badge variant="outline" className="gap-1 rounded-full border-amber-500 text-[10px] text-amber-600">
            <GitMerge className="h-2.5 w-2.5" /> Fusión
          </Badge>
        )}
      </span>
    ),
    fecha: item.fecha_fin ? `${fechaCorta(item.fecha_inicio)} – ${fechaCorta(item.fecha_fin)}` : `desde ${fechaCorta(item.fecha_inicio)}`,
    descripcion: item.motivo ?? undefined,
  }));
}

/**
 * Filtro con el que se puede abrir esta pantalla desde afuera (dashboard del
 * Líder/Supervisor de Red, 2026-09-09, accesos rápidos con base en REPORTE
 * 2026 VISION.xlsx) -- cada card de acceso rápido navega acá con uno de
 * estos en `location.state.filtroInicial`. Mismo patrón que
 * FiltroInicialPersonasCdp en PersonasDeCdpVista.tsx.
 */
export type FiltroInicialPersonasRed =
  | { tipo: 'RANGO_MIEMBRO'; valor: string }
  | { tipo: 'BAUTIZADO' }
  | { tipo: 'EFESIO' }
  | { tipo: 'MINISTRO' }
  | { tipo: 'ANCIANO' }
  | { tipo: 'DIACONO' }
  | { tipo: 'SUB_MENTOR' }
  | { tipo: 'MENTOR' }
  | { tipo: 'LIDER_CDP' }
  | { tipo: 'SUBLIDER_CDP' }
  | { tipo: 'LIDER_MINISTERIO' };

type Orden = 'NOMBRE' | 'RECIENTE' | 'ANTIGUO';

const OPCIONES_ORDEN: { value: Orden; label: string }[] = [
  { value: 'NOMBRE', label: 'Nombre (A-Z)' },
  { value: 'RECIENTE', label: 'Ingreso más reciente' },
  { value: 'ANTIGUO', label: 'Ingreso más antiguo' },
];

/** Texto corto para la píldora de "filtro activo" en la barra de filtros. */
function etiquetaFiltroRapido(f: FiltroInicialPersonasRed): string {
  switch (f.tipo) {
    case 'RANGO_MIEMBRO': return f.valor === 'DISCIPULO' ? 'Discípulos' : f.valor;
    case 'BAUTIZADO': return 'Bautizados';
    case 'EFESIO': return 'Efesios';
    case 'MINISTRO': return 'Ministros';
    case 'ANCIANO': return 'Ancianos';
    case 'DIACONO': return 'Diáconos';
    case 'SUB_MENTOR': return 'Sub mentores';
    case 'MENTOR': return 'Mentores';
    case 'LIDER_CDP': return 'Líderes de Casa de Paz';
    case 'SUBLIDER_CDP': return 'Sub líderes';
    case 'LIDER_MINISTERIO': return 'Líderes de ministerio';
  }
}

/** Si la persona cumple el filtro rápido con el que se abrió la pantalla (card del dashboard). */
function cumpleFiltroRapido(p: PersonaDeRed, f: FiltroInicialPersonasRed): boolean {
  switch (f.tipo) {
    case 'RANGO_MIEMBRO': return p.rango_miembro === f.valor;
    case 'BAUTIZADO': return p.bautizado;
    case 'EFESIO': return p.tiene_efesio;
    case 'MINISTRO': return p.cargo_ministro;
    case 'ANCIANO': return p.cargo_anciano;
    case 'DIACONO': return p.cargo_diacono;
    case 'SUB_MENTOR': return p.cargo_sub_mentor;
    case 'MENTOR': return p.cargo_mentor;
    case 'LIDER_CDP': return p.es_lider_cdp;
    case 'SUBLIDER_CDP': return p.es_sublider_cdp;
    case 'LIDER_MINISTERIO': return p.ministerios.some((m) => m.es_lider);
  }
}

interface Props {
  redId: string;
}

/**
 * Roster de solo lectura de las personas de la Red (Líder de Red). Arriba, un
 * buscador y filtros, con acceso al detalle y a la procedencia de cada persona.
 */
export function PersonasDeRedVista({ redId }: Props) {
  const { data: personas = [], isLoading, isError, refetch } = usePersonasDeRed(redId);
  const location = useLocation();
  // Se lee una sola vez al montar (lazy initializer) -- si la persona navega
  // manualmente después, no se vuelve a pisar lo que ella misma eligió.
  const [filtroInicial] = useState<FiltroInicialPersonasRed | undefined>(
    () => (location.state as { filtroInicial?: FiltroInicialPersonasRed } | null)?.filtroInicial
  );

  const [texto, setTexto] = useState('');
  const [estado, setEstado] = useState('TODOS');
  const [cdp, setCdp] = useState('TODAS');
  const [orden, setOrden] = useState<Orden>('NOMBRE');
  const [visibles, setVisibles] = useState(LOTE);
  const [expandidoId, setExpandidoId] = useState<string>();
  const [seleccionadaId, setSeleccionadaId] = useState<string>();
  const [filtroRapido, setFiltroRapido] = useState<FiltroInicialPersonasRed | undefined>(filtroInicial);

  const cantidadFiltros = Number(estado !== 'TODOS') + Number(cdp !== 'TODAS') + Number(orden !== 'NOMBRE');

  function limpiarFiltros() {
    setTexto('');
    setEstado('TODOS');
    setCdp('TODAS');
    setOrden('NOMBRE');
    setFiltroRapido(undefined);
    setVisibles(LOTE);
  }

  const estados = useMemo(() => {
    const m = new Map<string, string>();
    for (const p of personas) if (p.estado_sigla) m.set(p.estado_sigla, p.estado_nombre ?? p.estado_sigla);
    return Array.from(m.entries()).sort((a, b) => a[0].localeCompare(b[0]));
  }, [personas]);

  const conteoPorEstado = useMemo(() => {
    const m = new Map<string, number>();
    for (const p of personas) if (p.estado_sigla) m.set(p.estado_sigla, (m.get(p.estado_sigla) ?? 0) + 1);
    return m;
  }, [personas]);

  const casas = useMemo(() => {
    const s = new Set<string>();
    for (const p of personas) s.add(p.casa_de_paz_etiqueta);
    return Array.from(s).sort((a, b) => a.localeCompare(b));
  }, [personas]);

  const totalFusion = personas.filter((p) => p.proviene_de_fusion).length;

  const filtradas = useMemo(() => {
    const q = texto.trim().toLowerCase();
    const resultado = personas.filter((p) => {
      if (q && !p.nombre_completo.toLowerCase().includes(q) && !p.casa_de_paz_etiqueta.toLowerCase().includes(q) && !(p.lider_nombre ?? '').toLowerCase().includes(q)) return false;
      if (estado !== 'TODOS' && p.estado_sigla !== estado) return false;
      if (cdp !== 'TODAS' && p.casa_de_paz_etiqueta !== cdp) return false;
      if (filtroRapido && !cumpleFiltroRapido(p, filtroRapido)) return false;
      return true;
    });
    const ordenadas = [...resultado];
    if (orden === 'NOMBRE') {
      ordenadas.sort((a, b) => a.nombre_completo.localeCompare(b.nombre_completo));
    } else {
      // Sin fecha de ingreso, la persona queda al final sin importar la dirección elegida.
      ordenadas.sort((a, b) => {
        if (!a.fecha_ingreso && !b.fecha_ingreso) return 0;
        if (!a.fecha_ingreso) return 1;
        if (!b.fecha_ingreso) return -1;
        return orden === 'RECIENTE' ? b.fecha_ingreso.localeCompare(a.fecha_ingreso) : a.fecha_ingreso.localeCompare(b.fecha_ingreso);
      });
    }
    return ordenadas;
  }, [personas, texto, estado, cdp, orden, filtroRapido]);
  const visiblesLista = filtradas.slice(0, visibles);

  return (
    <div className="flex min-w-0 flex-col" data-cdp-personas="true" data-cdp-personas-lista="true">
      {/* ── Filtro activo (llegó desde un acceso directo del dashboard) ───────── */}
      {filtroRapido && (
        <div className="flex items-center gap-2 rounded-xl border border-primary/30 bg-primary/5 px-3 py-2">
          <span className="text-[13px] text-muted-foreground">Filtrando por:</span>
          <span className="rounded-full bg-primary/10 px-2.5 py-0.5 text-[13px] font-semibold text-primary">{etiquetaFiltroRapido(filtroRapido)}</span>
          <Button variant="ghost" size="sm" className="ml-auto h-7 gap-1 rounded-lg px-2 text-xs text-muted-foreground" onClick={() => setFiltroRapido(undefined)}>
            <X className="h-3.5 w-3.5" /> Quitar
          </Button>
        </div>
      )}

      {/* ── Filtros ────────────────────────────────────────────────────────────── */}
      <div className="cdp-personas-busqueda flex flex-col gap-2">
        <div className="relative w-full flex-1 sm:min-w-[220px]">
          <Search className="pointer-events-none absolute top-1/2 left-3.5 h-4 w-4 -translate-y-1/2 text-muted-foreground/60" />
          <Input className="h-11 rounded-2xl border-border bg-muted/50 pl-10 text-[14px]" aria-label="Buscar por persona, casa o líder" placeholder="Buscar persona, casa o líder…" value={texto} onChange={(e) => { setTexto(e.target.value); setVisibles(LOTE); }} />
        </div>
        <details className="cdp-personas-filtros">
          <summary>Filtros y orden{cantidadFiltros > 0 ? ` (${cantidadFiltros})` : ''}</summary>
          <div>
            {estados.length > 0 && (
              <Select value={estado} onValueChange={(v) => { setEstado(v); setVisibles(LOTE); }}>
                <SelectTrigger className="h-11 w-full" aria-label="Estado"><SelectValue placeholder="Estado" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="TODOS">Todos los estados</SelectItem>
                  {estados.map(([sigla, nombre]) => (
                    <SelectItem key={sigla} value={sigla}>
                      {nombre} ({conteoPorEstado.get(sigla) ?? 0})
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            )}
            {casas.length > 1 && (
              <Select value={cdp} onValueChange={(v) => { setCdp(v); setVisibles(LOTE); }}>
                <SelectTrigger className="h-11 w-full" aria-label="Casa de Paz"><SelectValue placeholder="Casa de Paz" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="TODAS">Todas las Casas de Paz</SelectItem>
                  {casas.map((c) => (<SelectItem key={c} value={c}>{c}</SelectItem>))}
                </SelectContent>
              </Select>
            )}
            <Select value={orden} onValueChange={(v) => { setOrden(v as Orden); setVisibles(LOTE); }}>
              <SelectTrigger className="h-11 w-full" aria-label="Orden"><SelectValue placeholder="Ordenar" /></SelectTrigger>
              <SelectContent>
                {OPCIONES_ORDEN.map((o) => (<SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>))}
              </SelectContent>
            </Select>
            {cantidadFiltros > 0 && <Button type="button" variant="outline" onClick={limpiarFiltros}>Restablecer filtros</Button>}
          </div>
        </details>
      </div>

      {/* ── Listado ────────────────────────────────────────────────────────────── */}
      <section className="cdp-personas-miembros overflow-hidden rounded-2xl border border-border/60 bg-card">
        <TarjetaHeader icon={Users} emblema={withBasePath(EMBLEMAS_CDP.miembros)} color={INDIGO} titulo="Miembros de la Red"
          descripcion={isLoading ? 'Cargando miembros…' : `${filtradas.length} de ${personas.length} personas · ${casas.length} casas${totalFusion > 0 ? ` · ${totalFusion} por fusión` : ''}`} />
        <div className="flex flex-col gap-2 p-5">
          {isLoading ? (
            Array.from({ length: 6 }).map((_, i) => <Skeleton key={i} className="h-24 w-full rounded-2xl" />)
          ) : isError && personas.length === 0 ? (
            <div className="flex flex-col items-center gap-3 px-3 py-8 text-center">
              <p className="text-sm text-muted-foreground">No se pudo cargar el listado.</p>
              <Button variant="outline" onClick={() => void refetch()}>Reintentar</Button>
            </div>
          ) : personas.length === 0 ? (
            <div className="flex flex-col items-center gap-3 py-12">
              <UserRound className="h-8 w-8 text-muted-foreground/50" />
              <p className="text-[13px] text-muted-foreground">Las Casas de Paz de esta Red todavía no tienen miembros.</p>
            </div>
          ) : filtradas.length === 0 ? (
            <div className="flex flex-col items-center gap-3 py-8">
              <p className="text-center text-sm text-muted-foreground">Nadie coincide con los filtros.</p>
              <Button variant="outline" onClick={limpiarFiltros}>Limpiar búsqueda y filtros</Button>
            </div>
          ) : (
            <>
              {visiblesLista.map((p) => {
                const abierto = expandidoId === p.persona_id;
                const color = colorEstado(p.estado_sigla);
                return (
                  <div
                    key={p.persona_id}
                    className="cdp-personas-fila bg-card"
                  >
                    <div className="flex items-center gap-1 py-2 sm:gap-2">
                      <button type="button" className="flex min-h-11 min-w-0 flex-1 items-start gap-2 rounded-lg px-1 text-left hover:bg-muted/40 focus-visible:outline-2 focus-visible:outline-ring sm:gap-3" onClick={() => setSeleccionadaId(p.persona_id)}>
                        <span
                          className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[12px] font-bold"
                          style={{ backgroundColor: `color-mix(in oklab, ${color} 16%, transparent)`, color, boxShadow: `0 0 0 2px color-mix(in oklab, ${color} 22%, transparent)` }}
                        >
                          {iniciales(p.nombre_completo)}
                        </span>
                        <div className="min-w-0 flex-1 space-y-1">
                          <p className="flex flex-wrap items-center gap-1.5 text-[14px] font-semibold text-foreground">
                            <span className="min-w-0 break-words">{p.nombre_completo}</span>
                            {p.estado_sigla && (
                              <span className="inline-flex shrink-0 items-center rounded-full px-1.5 py-0.5 text-[10px] font-semibold" style={{ backgroundColor: `color-mix(in oklab, ${color} 15%, transparent)`, color }} title={p.estado_nombre ?? undefined}>
                                {p.estado_sigla}
                              </span>
                            )}
                            {p.proviene_de_fusion && <GitMerge className="h-3 w-3 shrink-0 text-amber-500" aria-label="Llegó por fusión" />}
                          </p>
                          <p className="flex items-start gap-1.5 text-xs text-muted-foreground">
                            <Home className="mt-0.5 size-3 shrink-0" aria-hidden="true" />
                            <span className="min-w-0 break-words">{p.casa_de_paz_etiqueta}</span>
                          </p>
                          <p className="break-words text-xs text-muted-foreground">
                            {p.lider_nombre ? `Líder: ${p.lider_nombre}` : 'Sin líder'}
                            {p.edad !== null && <span className="hidden sm:inline"> · {p.edad} años</span>}
                            <span className="hidden sm:inline"> · Ingreso {fechaCorta(p.fecha_ingreso)}</span>
                          </p>
                        </div>
                        <ChevronRight className="mt-0.5 size-4 shrink-0 text-muted-foreground" aria-hidden="true" />
                      </button>
                      {p.procedencia.length > 1 && (
                        <Button
                          variant="ghost"
                          size="sm"
                          className="min-h-11 shrink-0 gap-1 rounded-lg px-2 text-xs text-muted-foreground"
                          aria-expanded={abierto}
                          aria-label={`Procedencia de ${p.nombre_completo}`}
                          onClick={() => setExpandidoId(abierto ? undefined : p.persona_id)}
                          title="Procedencia (historial de Casas de Paz)"
                        >
                          {p.procedencia.length} CdP
                          <ChevronDown className={cn('h-3.5 w-3.5 transition-transform', abierto && 'rotate-180')} />
                        </Button>
                      )}
                    </div>

                    {abierto && (
                      <div className="border-t border-border/50 bg-muted/30 px-3 py-3 sm:pl-[52px]">
                        <p className="mb-2 text-[11px] font-medium text-muted-foreground">Procedencia de {p.nombre_completo}</p>
                        <Timeline items={trailProcedencia(p)} />
                      </div>
                    )}
                  </div>
                );
              })}

              {filtradas.length > visibles && (
                <Button variant="outline" className="mt-1 w-full rounded-xl" onClick={() => setVisibles((v) => v + LOTE)}>
                  Mostrar más ({filtradas.length - visibles} restantes)
                </Button>
              )}
            </>
          )}
        </div>
      </section>

      <FichaPersonaSheet personaId={seleccionadaId} onOpenChange={(open) => !open && setSeleccionadaId(undefined)} />
    </div>
  );
}
