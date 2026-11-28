import { usaDisenoCasaDePaz } from '@/preview-ui/cdp-presentation';
import { Sprout, HandHeart, UserRoundPlus } from 'lucide-react';
import { CdpEmblem } from '@/preview-ui/CdpEmblem';
import { CargandoVistaCdp, useCargaInicialCdp } from '@/preview-ui/mobile-cdp/CargandoVistaCdp';
import useMediaQuery from '@mui/material/useMediaQuery';
import { EvangelismoBanner } from '@/components/evangelismo/EvangelismoBanner';
import { LEADER_SHARED_DESIGN_QUERY } from '@/preview-ui/mobile-cdp/menu-context';
import '@/preview-ui/mobile-cdp/evangelismo-banner.css';
import '@/preview-ui/mobile-cdp/evangelismo-mobile.css';
import type { ReactNode } from 'react';
import { lazy, Suspense, useEffect, useMemo, useRef, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { toast } from 'sonner';
import {
  CalendarRange,
  ChevronLeft,
  ChevronRight,
  Flag,
  Flame,
  Heart,
  LayoutGrid,
  MapPin,
  Network,
  Plus,
  Sparkles,
  Target,
  Trophy,
  UserPlus,
  Users,
  HeartHandshake,
} from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Skeleton } from '@/components/ui/skeleton';
import { Spinner } from '@/components/ui/spinner';
import { Input } from '@/components/ui/input';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { TarjetaHeader, GRADIENTE_HERO, DEGRADADO_IDENTIDAD, HeroDato } from '@/components/shared/SeccionPerfil';
import { gradienteHeroColor, degradadoIdentidadColor } from '@/components/dashboard/DashboardUI';
import { useRedes } from '@/hooks/useCasasDePaz';
import { DescargarPdfButton } from '@/components/shared/DescargarPdfButton';
import { CardIndicadorPastel } from '@/components/dashboard/CardIndicadorPastel';
import { EVANGELISMO_COLOR } from '@/utils/evangelismo-colores';
import { esMetaAsignada, quienAsignoMeta } from '@/utils/evangelismo-meta';
import { useAuthStore } from '@/store/auth.store';
import { useContextoActivo } from '@/hooks/useContextoActivo';
import { useMisCasasDePaz } from '@/hooks/useCalendario';
import {
  useActualizarMetaPropia,
  useCrearEvangelizado,
  useEvangelizados,
  useMetaPropia,
  useSoyRolSuperiorDeCdp,
  useTasaEvangelismo,
  useTiposEvangelismo,
} from '@/hooks/useEvangelismo';
import { NuevoEvangelizadoDialog } from '@/components/evangelismo/NuevoEvangelizadoDialog';
import { PersonaNombreLink } from '@/components/personas/PersonaNombreLink';
// recharts es ~129 kB gzip (vendor-charts). Cargado bajo demanda -- mismo
// patrón que DashboardLiderCdp.tsx -- para que la página (cards + calendario +
// meta) pinte sin esperar a que baje todo recharts. Si el usuario entra
// directo a la pestaña Calendario, ese chunk no se descarga nunca.
const EvangelismoTrendChart = lazy(() =>
  import('@/components/evangelismo/EvangelismoTrendChart').then((m) => ({ default: m.EvangelismoTrendChart }))
);
import { CalendarioEvangelismo } from '@/components/evangelismo/CalendarioEvangelismo';
import { TestimoniosElite } from '@/components/evangelismo/TestimoniosElite';
import { EvangelismoRed } from '@/components/evangelismo/EvangelismoRed';
import { EvangelismoSupervisorVista } from '@/components/evangelismo/EvangelismoSupervisorVista';
import { ProximamentePlaceholder } from '@/components/shared/ProximamentePlaceholder';
import { VolverAlDashboard } from '@/components/shared/VolverAlDashboard';
import { aISO, fechaLegible, nombreMes } from '@/utils/calendario-fechas';

// Paleta exacta pedida por el owner (2026-08-02), con hex propios para el
// módulo -- ver `evangelismo-colores.ts`. Un color por sección para que se
// distingan a simple vista, no un solo tono repetido en toda la pantalla.
const { AZUL, VERDE, NARANJA, MORADO, ROSA, CELESTE } = EVANGELISMO_COLOR;

function DetalleEvangelismo({ titulo, children }: { titulo: string; children: ReactNode }) {
  return (
    <details name="cdp-evangelismo-resumen" className="cdp-evangelismo-detail">
      <summary>{titulo}<ChevronRight size={18} aria-hidden="true" /></summary>
      <div className="cdp-evangelismo-detail-body">{children}</div>
    </details>
  );
}

const POR_PAGINA = 5;

function Paginas({ pagina, total, cambiar }: { pagina: number; total: number; cambiar: (pagina: number) => void }) {
  const paginas = Math.ceil(total / POR_PAGINA);
  if (paginas <= 1) return null;
  return (
    <nav className="cdp-evangelismo-pagination" aria-label="Páginas de evangelizados">
      <Button variant="outline" size="sm" disabled={pagina === 0} onClick={() => cambiar(pagina - 1)}>Anterior</Button>
      <span aria-live="polite">{pagina + 1} de {paginas}</span>
      <Button variant="outline" size="sm" disabled={pagina === paginas - 1} onClick={() => cambiar(pagina + 1)}>Siguiente</Button>
    </nav>
  );
}

export function Evangelismo() {
  const personaId = useAuthStore((s) => s.personaId);
  const iglesiaActivaId = useAuthStore((s) => s.iglesiaActivaId) ?? undefined;
  const { contextoActivo } = useContextoActivo();
  const rolUI = contextoActivo?.rolUI ?? null;
  const anchoMovil = useMediaQuery(LEADER_SHARED_DESIGN_QUERY);
  const bannerMovilCdp = anchoMovil && usaDisenoCasaDePaz(rolUI);
  // El sublíder ya puede registrar evangelizados (decisión del owner,
  // 2026-09-04, revierte la restricción de solo-lectura del 2026-07-31).
  // La meta propia se mantiene bloqueada para este rol.
  const esSublider = rolUI === 'SUBLIDER_CDP';

  const { data: misCasasCrudo, isLoading: cargandoCasas } = useMisCasasDePaz(personaId);
  const misCasas = misCasasCrudo;
  const location = useLocation();
  // Acceso directo desde el Dashboard de un Líder/Supervisor de Red (o
  // Pastor/Supervisor) inspeccionando una Casa de Paz ajena (2026-09-11,
  // DashboardLiderCdp.tsx dentro de pages/Dashboard.tsx) -- tiene que ganarle
  // a las ramas de Red/iglesia-completa de más abajo, que si no siempre
  // muestran el panel agregado en vez de la CdP puntual que se inspecciona.
  const estadoNav = location.state as { casaDePazId?: string; casaDePazEtiqueta?: string } | null;
  const cdpDelContexto = contextoActivo?.alcance === 'CDP' ? contextoActivo.cdpId : undefined;
  // El acceso desde Inicio manda el ID de la casa activa como contexto.
  const cdpInspeccionada = estadoNav?.casaDePazId !== cdpDelContexto ? estadoNav?.casaDePazId : undefined;
  // "Nuevo evangelizado" (INSERT en evangelismo) exige fn_puede_reportar_cdp,
  // que NO incluye Líder/Sublíder de Red -- solo Pastor/Supervisor (operativo
  // de la iglesia) o el propio Líder/Sublíder de esa CdP. Se oculta el botón
  // para no mostrar una acción que el backend va a rechazar.
  const puedeRegistrarInspeccionando = rolUI === 'SUPERVISOR' || rolUI === 'PASTOR';
  const cdpActiva = cdpInspeccionada ?? cdpDelContexto;
  const redIdActiva = contextoActivo?.alcance === 'CDP' ? contextoActivo.redId : undefined;
  const { data: redes = [] } = useRedes(iglesiaActivaId);
  const colorRedInfo = redes.find((r) => r.id === redIdActiva)?.color;
  // KAN-251: color elegido para la Red en el Constructor -- blanco es el
  // valor "sin elegir" (mismo criterio que layout.ts/PanelRedEstructura).
  const colorRed = colorRedInfo && colorRedInfo.toUpperCase() !== '#FFFFFF' ? colorRedInfo : null;
  const contenedorRef = useRef<HTMLDivElement>(null);

  const hoy = new Date();
  const [anio, setAnio] = useState(hoy.getFullYear());
  const [mes, setMes] = useState(hoy.getMonth());
  const [dialogoAbierto, setDialogoAbierto] = useState(false);
  const [metaLocal, setMetaLocal] = useState<string>('');
  const [diaSeleccionado, setDiaSeleccionado] = useState<string | null>(null);

  const [paginaMes, setPaginaMes] = useState(0);
  const [paginaDia, setPaginaDia] = useState(0);

  function seleccionarDia(fecha: string | null) {
    setDiaSeleccionado(fecha);
    setPaginaDia(0);
  }

  const desde = aISO(new Date(anio, mes, 1));
  const hasta = aISO(new Date(anio, mes + 1, 0));
  // Mes anterior, para la KPI de variación -- mismo patrón que ya usa el Dashboard.
  const desdeAnterior = aISO(new Date(anio, mes - 1, 1));
  const hastaAnterior = aISO(new Date(anio, mes, 0));

  const { data: tasa, isLoading: cargandoTasa } = useTasaEvangelismo(cdpActiva, desde, hasta);
  const { data: tasaAnterior } = useTasaEvangelismo(cdpActiva, desdeAnterior, hastaAnterior);
  const { data: metaPropia } = useMetaPropia(cdpActiva);
  const { data: esRolSuperior } = useSoyRolSuperiorDeCdp(cdpActiva);
  // El input de meta propia se siembra con lo guardado en la BD -- antes ese
  // valor solo se mostraba como placeholder (texto gris, no el value real),
  // asi que si alguien clickeaba "Guardar" sin volver a escribirlo, se
  // mandaba metaLocal="" y la meta quedaba en null sin que nadie lo pidiera.
  useEffect(() => {
    setMetaLocal(metaPropia?.meta_evangelismo != null ? String(metaPropia.meta_evangelismo) : '');
  }, [cdpActiva, metaPropia?.meta_evangelismo]);
  const {
    data: evangelizados = [],
    isLoading: cargandoLista,
    isFetching: actualizandoLista,
  } = useEvangelizados(cdpActiva, desde, hasta);
  const { data: tiposEvangelismo = [] } = useTiposEvangelismo(iglesiaActivaId);
  const crear = useCrearEvangelizado(cdpActiva);
  const actualizarMeta = useActualizarMetaPropia(cdpActiva);

  function irMesAnterior() {
    const f = new Date(anio, mes - 1, 1);
    setAnio(f.getFullYear());
    setMes(f.getMonth());
    setPaginaMes(0);
    seleccionarDia(null);
  }

  function irMesSiguiente() {
    const f = new Date(anio, mes + 1, 1);
    setAnio(f.getFullYear());
    setMes(f.getMonth());
    setPaginaMes(0);
    seleccionarDia(null);
  }

  const evangelizadosDelDiaSeleccionado = useMemo(() => {
    if (!diaSeleccionado) return [];
    return evangelizados.filter((e) => e.fecha === diaSeleccionado);
  }, [evangelizados, diaSeleccionado]);

  const tiposDelDia = new Map<string, number>();
  for (const persona of evangelizadosDelDiaSeleccionado) {
    const tipo = persona.tipo_evangelismo_nombre || "Sin tipo";
    tiposDelDia.set(tipo, (tiposDelDia.get(tipo) ?? 0) + 1);
  }

  const mesVisible = Math.min(paginaMes, Math.max(0, Math.ceil(evangelizados.length / POR_PAGINA) - 1));
  const diaVisible = Math.min(paginaDia, Math.max(0, Math.ceil(evangelizadosDelDiaSeleccionado.length / POR_PAGINA) - 1));
  const personasMes = bannerMovilCdp ? evangelizados.slice(mesVisible * POR_PAGINA, (mesVisible + 1) * POR_PAGINA) : evangelizados;
  const personasDia = bannerMovilCdp ? evangelizadosDelDiaSeleccionado.slice(diaVisible * POR_PAGINA, (diaVisible + 1) * POR_PAGINA) : evangelizadosDelDiaSeleccionado;

  // El día con más evangelizados del mes (para la card de resumen junto al calendario).
  const mejorDia = useMemo(() => {
    const conteos = new Map<string, number>();
    for (const e of evangelizados) conteos.set(e.fecha, (conteos.get(e.fecha) ?? 0) + 1);
    let mejor: { fecha: string; cantidad: number } | undefined;
    for (const [fecha, cantidad] of conteos) {
      if (!mejor || cantidad > mejor.cantidad) mejor = { fecha, cantidad };
    }
    return mejor;
  }, [evangelizados]);

  // Racha de días consecutivos con al menos un evangelizado, contando hacia atrás
  // desde el día más reciente con actividad este mes (no cruza a meses anteriores).
  const rachaDias = useMemo(() => {
    const diasConActividad = new Set(evangelizados.map((e) => e.fecha));
    if (diasConActividad.size === 0) return 0;
    const masReciente = Array.from(diasConActividad).sort().at(-1) as string;
    let racha = 1;
    const cursor = new Date(`${masReciente}T00:00:00`);
    for (;;) {
      cursor.setDate(cursor.getDate() - 1);
      if (!diasConActividad.has(aISO(cursor))) break;
      racha += 1;
    }
    return racha;
  }, [evangelizados]);

  // Desglose por tipo de evangelismo (1+1, Elite, Semilla...) para este mes.
  // Se arma siempre a partir del catálogo completo (tamaño fijo, 3 tipos) y
  // no solo de los tipos que ya tienen datos: así la card no crece ni se
  // achica según qué se haya cargado, el conteo simplemente se acumula.
  const porTipoEvangelismo = useMemo(() => {
    const conteos = new Map<string, number>();
    for (const e of evangelizados) {
      if (!e.tipo_evangelismo_nombre) continue;
      conteos.set(e.tipo_evangelismo_nombre, (conteos.get(e.tipo_evangelismo_nombre) ?? 0) + 1);
    }
    return tiposEvangelismo.map((t) => ({ nombre: t.nombre, color: t.color, cantidad: conteos.get(t.nombre) ?? 0 }));
  }, [evangelizados, tiposEvangelismo]);

  // Variación vs. mes anterior: si el mes anterior tuvo 0, un % no dice nada,
  // así que ese caso se muestra como "nuevo" en vez de un porcentaje engañoso.
  const evangelizadosActual = tasa?.evangelizados ?? 0;
  const evangelizadosAnterior = tasaAnterior?.evangelizados ?? 0;
  const variacionAbsoluta = evangelizadosActual - evangelizadosAnterior;
  const variacionPct = evangelizadosAnterior > 0 ? Math.round((variacionAbsoluta / evangelizadosAnterior) * 100) : null;

  // Mientras la meta de la Red esté vigente y todavía no se haya alcanzado,
  // la meta propia queda bloqueada (pedido del owner, 2026-08-03) -- el
  // backend ya lo hace cumplir (trg_bloquear_meta_propia_bajo_asignada,
  // migración 93), esto solo refleja la misma regla en la UI. KAN-290: el
  // backend exime de este bloqueo a quien ya es rol superior de la CdP
  // (Pastor, Supervisor, Líder/Sublíder de Red) -- sin este chequeo la UI
  // bloqueaba el campo con solo mirar el origen, aunque quien mira sea en
  // realidad superior a quien asignó la meta (ej. una Pastora viendo su
  // propia CdP con una meta puesta por el Líder de su Red).
  const metaAsignadaCumplida = esMetaAsignada(tasa?.origen) && tasa?.meta != null && evangelizadosActual >= tasa.meta;
  const metaAsignadaBloqueando = esMetaAsignada(tasa?.origen) && !metaAsignadaCumplida && !esRolSuperior;

  async function guardarMeta() {
    const valor = metaLocal.trim() === '' ? null : Number(metaLocal);
    try {
      await actualizarMeta.mutateAsync(valor);
      toast.success(valor != null ? `Meta propia actualizada a ${valor}` : 'Meta propia borrada');
    } catch {
      toast.error('No se pudo guardar la meta propia');
    }
  }

  // Mismo motivo que en Calendario.tsx: un Líder de Red puro no tiene CdP
  // propia (misCasas vacío), así que sin esta rama caía siempre en el
  // placeholder de abajo pese a tener "Evangelismo" en su menú.
  const cargandoVista = useCargaInicialCdp(bannerMovilCdp, cargandoCasas || cargandoTasa || cargandoLista, '/evangelismo-banner.png', '/icono-evangelismo.svg');
  if (cargandoVista) return <CargandoVistaCdp />;

  if (rolUI === 'LIDER_RED' && !cdpInspeccionada) {
    if (contextoActivo?.alcance !== 'RED') {
      return (
        <ProximamentePlaceholder
          titulo="Evangelismo"
          descripcion="Todavía no tenés una Red asignada como líder, así que no hay evangelismo que mostrar."
        />
      );
    }
    return <EvangelismoRed redId={contextoActivo.redId} />;
  }

  // El Supervisor no lidera/sublidera ninguna Casa de Paz ni Red propia --
  // ve el mismo diseño que el Líder de Red pero pudiendo elegir cualquier
  // Red de la iglesia, y con el poder extra de asignarle una meta propia a
  // la Red (pedido del owner, 2026-08-06, ver EvangelismoRed.tsx).
  // Pastor sumado acá (2026-09-06, bug real encontrado en vivo): "paridad
  // completa con Supervisor" (KAN-86) ya es la regla en TODO el resto del
  // sistema (Calendario.tsx, ConstructorResumen.tsx, EstructuraOrganizacional.tsx
  // chequean ambos roles juntos) -- acá faltaba, así que un Pastor caía en el
  // placeholder de "no tenés Casa de Paz asignada" en vez de ver el panel
  // iglesia-completa, porque el Pastor tampoco lidera/sublidera ninguna CdP propia.
  if ((rolUI === 'SUPERVISOR' || rolUI === 'PASTOR') && !cdpInspeccionada) return <EvangelismoSupervisorVista />;

  // Departamento de Evangelismo (KAN-281): mismo panel iglesia-completa que
  // el Supervisor -- rol independiente, no depende de rol_sistema_enum
  // (contextoActivo.alcance === 'DEPARTAMENTO', igual que Afirmación).
  if (contextoActivo?.rolUI === 'LIDER_DEPARTAMENTO' && contextoActivo.departamentoCodigo === 'EVANGELISMO' && !cdpInspeccionada) {
    return <EvangelismoSupervisorVista />;
  }

  if (cargandoCasas && !cdpInspeccionada) return <Skeleton className="h-96 w-full rounded-2xl" />;

  if (!cdpInspeccionada && (!cdpActiva || !misCasas?.some((c) => c.casa_de_paz_id === cdpActiva))) {
    return (
      <ProximamentePlaceholder
        titulo="Evangelismo"
        descripcion="Todavía no tenés una Casa de Paz asignada como líder o sublíder, así que no hay evangelismo que mostrar."
      />
    );
  }

  const cdpNombreActiva = cdpInspeccionada ? estadoNav?.casaDePazEtiqueta : misCasas?.find((c) => c.casa_de_paz_id === cdpActiva)?.nombre;
  // Variación de la card "Evangelizados este mes" -- mismo criterio que
  // variacionPct de arriba (null si el mes pasado tuvo 0, para no mostrar un
  // % engañoso), solo que acá se traduce a la forma que espera CardIndicadorPastel.
  const tendenciaCard: 'positiva' | 'negativa' | 'neutral' = variacionAbsoluta > 0 ? 'positiva' : variacionAbsoluta < 0 ? 'negativa' : 'neutral';
  const variacionCard =
    variacionPct != null
      ? { texto: `${variacionPct > 0 ? '+' : ''}${variacionPct}% vs. mes pasado`, tendencia: tendenciaCard }
      : null;

  const accionNuevoEvangelizado = (
    <Button
      onClick={() => setDialogoAbierto(true)}
      className="h-10 shrink-0 gap-2 rounded-xl border border-white/25 bg-white/10 px-4 text-white backdrop-blur-sm hover:bg-white/20"
    >
      <CdpEmblem icon={Plus} label="Nuevo evangelizado" size={28} fallback={<Plus className="h-4 w-4" />} />
      Nuevo evangelizado
    </Button>
  );
  const puedeAgregarEvangelizado = !cdpInspeccionada || puedeRegistrarInspeccionando;
  const datosBanner = (
    <div className="grid grid-cols-2 gap-x-4 gap-y-5 border-t border-white/10 pt-5 sm:grid-cols-3">
      <HeroDato icon={CalendarRange} label="Mes" valor={nombreMes(anio, mes)} />
      <HeroDato icon={Target} label="Evangelizados" valor={String(evangelizadosActual)} />
      <HeroDato
        icon={Flag}
        label="Meta"
        valor={
          tasa?.meta != null ? (
            <span className="flex items-center gap-2">
              {tasa.meta}
              {/* Antes esto solo se distinguía en una nota chica más abajo -- el
                  owner reportó que a simple vista no se notaba que la meta no era
                  propia (2026-08-03). Este badge la hace visible de un vistazo. */}
              {esMetaAsignada(tasa.origen) && (
                <span className="rounded-full bg-white/15 px-2 py-0.5 text-[10px] font-bold tracking-wide text-white/90 uppercase backdrop-blur-sm">
                  {quienAsignoMeta(tasa.origen)}
                </span>
              )}
            </span>
          ) : (
            'Sin definir'
          )
        }
        dot={tasa?.meta != null ? 'var(--chart-4)' : undefined}
        valorClase={tasa?.meta != null ? 'text-[var(--chart-4)]' : 'text-white/70'}
      />
    </div>
  );

  const desglosePorTipo = (
        <section className="cdp-evangelismo-types overflow-hidden rounded-2xl border border-border/60 bg-card">
          {!bannerMovilCdp && <TarjetaHeader icon={Users} color={CELESTE} titulo="Por tipo de persona" descripcion="Desglose de este mes" />}
          <div className="flex flex-col gap-2 p-5">
            {tiposEvangelismo.length === 0 ? (
              <p className="text-sm text-muted-foreground">Sin tipos configurados.</p>
            ) : (
              porTipoEvangelismo.map((t, index) => (
                <div key={t.nombre} className="cdp-evangelismo-type-row flex items-center gap-3 rounded-xl px-2 py-2 hover:bg-muted/40">
                  <span
                    className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full"
                    style={{ background: `color-mix(in oklab, ${t.color} 14%, transparent)` }}
                  >
                    <CdpEmblem icon={[Sprout, HandHeart, UserRoundPlus][index % 3]} size={36} />
                  </span>
                  <div className="flex min-w-0 flex-1 items-center justify-between gap-2">
                    <span className="truncate text-sm font-medium text-foreground">{t.nombre}</span>
                    <span className="text-lg font-bold tabular-nums text-foreground">{t.cantidad}</span>
                  </div>
                </div>
              ))
            )}
          </div>
        </section>
  );

  const editorMetas = (
      <div className="cdp-evangelismo-goals flex flex-col gap-2">
        {!bannerMovilCdp && <p className="px-1 text-[11px] font-semibold tracking-wider text-muted-foreground uppercase">Ajustá tu meta</p>}
        {cargandoTasa ? (
          <Skeleton className="h-24 w-full rounded-xl" />
        ) : (
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div
                className="flex flex-col gap-2.5 rounded-xl border px-4 py-3"
                style={
                  tasa?.origen === 'PROPIA'
                    ? { borderColor: 'color-mix(in oklab, var(--chart-4) 40%, transparent)', background: 'color-mix(in oklab, var(--chart-4) 6%, transparent)' }
                    : undefined
                }
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-1.5 text-[12px] font-semibold text-muted-foreground">
                    <Flag className="h-3.5 w-3.5 shrink-0" /> Meta propia
                  </span>
                  {tasa?.origen === 'PROPIA' && (
                    <span className="rounded-full px-2 py-0.5 text-[10px] font-bold tracking-wide uppercase" style={{ background: 'color-mix(in oklab, var(--chart-4) 16%, transparent)', color: 'var(--chart-4)' }}>
                      Vigente
                    </span>
                  )}
                </div>
                <div className="flex items-center gap-2">
                  <Input
                    aria-label="Meta propia"
                    id="meta_propia"
                    type="number"
                    min={1}
                    className="h-8 w-20 rounded-lg text-sm"
                    placeholder="Sin definir"
                    value={metaLocal}
                    onChange={(e) => setMetaLocal(e.target.value)}
                    disabled={esSublider || metaAsignadaBloqueando}
                  />
                  {!esSublider && (
                    <Button variant="outline" size="sm" className="h-8 gap-1.5 rounded-lg" onClick={guardarMeta} disabled={actualizarMeta.isPending || metaAsignadaBloqueando}>
                      {actualizarMeta.isPending && <Spinner className="h-3.5 w-3.5" />}
                      Guardar
                    </Button>
                  )}
                </div>
                <p className="text-[11px] text-muted-foreground">
                  {metaAsignadaBloqueando
                    ? 'Bloqueada hasta cumplir la meta de la Red (mirá la card de al lado).'
                    : 'La que vos definiste para tu Casa de Paz.'}
                </p>
              </div>

              <div
                className="flex flex-col gap-2.5 rounded-xl border px-4 py-3"
                style={
                  esMetaAsignada(tasa?.origen)
                    ? { borderColor: 'color-mix(in oklab, var(--chart-4) 40%, transparent)', background: 'color-mix(in oklab, var(--chart-4) 6%, transparent)' }
                    : undefined
                }
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="flex items-center gap-1.5 text-[12px] font-semibold text-muted-foreground">
                    <Network className="h-3.5 w-3.5 shrink-0" /> Meta de la Red
                  </span>
                  {esMetaAsignada(tasa?.origen) && (
                    <span className="rounded-full px-2 py-0.5 text-[10px] font-bold tracking-wide uppercase" style={{ background: 'color-mix(in oklab, var(--chart-4) 16%, transparent)', color: 'var(--chart-4)' }}>
                      Vigente
                    </span>
                  )}
                </div>
                <p className="text-2xl font-bold tracking-tight text-foreground">
                  {esMetaAsignada(tasa?.origen) ? tasa?.meta : '—'}
                </p>
                {esMetaAsignada(tasa?.origen) && tasa?.meta != null ? (
                  <>
                    <div className="h-1.5 w-full overflow-hidden rounded-full bg-muted">
                      <div
                        className="h-full rounded-full transition-[width]"
                        style={{ width: `${Math.min(100, Math.round((evangelizadosActual / tasa.meta) * 100))}%`, background: metaAsignadaCumplida ? VERDE : 'var(--chart-4)' }}
                      />
                    </div>
                    <p className="text-[11px] font-medium" style={{ color: metaAsignadaCumplida ? VERDE : 'var(--chart-4)' }}>
                      {metaAsignadaCumplida
                        ? '¡Meta cumplida! Ya podés editar tu meta propia.'
                        : `${evangelizadosActual} de ${tasa.meta} -- faltan ${tasa.meta - evangelizadosActual} para poder editar la propia.`}
                    </p>
                  </>
                ) : (
                  <p className="text-[11px] text-muted-foreground">Tu líder de red no asignó una meta para este período.</p>
                )}
              </div>
            </div>
          )}
      </div>
  );

  return (
    <div ref={contenedorRef} className="flex flex-col gap-6" data-cdp-evangelismo={bannerMovilCdp || undefined}>
      <VolverAlDashboard />
      {bannerMovilCdp ? (
        <EvangelismoBanner movilCdp subtitulo={cdpNombreActiva ?? "Casa de Paz"} />
      ) : (
        <div
          className="relative overflow-hidden rounded-3xl p-6 text-white shadow-xl shadow-[var(--brand-navy)]/25 sm:p-8"
          style={{ background: colorRed ? gradienteHeroColor(colorRed) : GRADIENTE_HERO }}
        >
          <div className="pointer-events-none absolute -top-16 -right-10 h-52 w-52 rounded-full bg-white/15 blur-3xl" />
          <div className="relative flex flex-col gap-6">
            <div className="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
              <div className="flex items-start gap-4">
                <div className="flex h-16 w-16 shrink-0 items-center justify-center rounded-2xl shadow-lg shadow-black/25" style={{ background: colorRed ? degradadoIdentidadColor(colorRed) : DEGRADADO_IDENTIDAD }}>
                  <HeartHandshake className="h-8 w-8 text-white" />
                </div>
                <div className="flex flex-col gap-1.5">
                  <span className="text-[13px] font-medium text-white/60">Evangelismo</span>
                  <h1 className="text-2xl font-bold tracking-tight sm:text-3xl">{cdpNombreActiva ?? 'Casa de Paz'}</h1>
                </div>
              </div>
              {/* Oculto para Líder/Sublíder de Red inspeccionando una CdP ajena --
                  fn_puede_reportar_cdp no los incluye, el INSERT rebotaría por RLS. */}
              {puedeAgregarEvangelizado && accionNuevoEvangelizado}
            </div>

            {datosBanner}
          </div>
        </div>
      )}

      {/* Barra combinada: intro chica del módulo + navegador de mes + PDF, en
          una sola fila (2026-09-09, pedido explícito de Matías: eran 2
          bloques separados y sumaban scroll sin aportar información nueva --
          se fusionan para bajar la altura total de la pantalla). La cita
          bíblica (Marcos 16:15) volvió el 2026-09-10 pero oculta en celular;
          el owner reportó que en mobile no se veía nada -- se integra ahora
          como una 3ra línea truncada bajo el subtítulo, visible en toda
          pantalla, en vez de un bloque aparte de 2 líneas solo en desktop:
          agrega una sola línea de alto en vez del bloque completo. */}
      <div className="cdp-evangelismo-toolbar flex flex-col gap-3 rounded-2xl border border-border/60 bg-muted/20 p-3 sm:flex-row sm:items-center sm:gap-4 sm:p-2 sm:pl-4">
        <div className="flex min-w-0 items-center gap-2.5">
          {/* NARANJA acá, no MORADO -- el morado del módulo se reserva para
              la card "Meta vigente" únicamente (2026-09-10, regla del owner:
              un color por sección, esta pantalla se había pasado de morado). */}
          <span
            className="hidden h-9 w-9 shrink-0 items-center justify-center rounded-xl sm:flex"
            style={{ background: `color-mix(in oklab, ${NARANJA} 12%, white)` }}
          >
            <Users className="h-4 w-4" style={{ color: NARANJA }} />
          </span>
          <div className="min-w-0">
            {!bannerMovilCdp && <p className="truncate text-sm font-bold tracking-tight text-foreground">Evangelismo</p>}
            <p className="cdp-evangelismo-intro truncate text-[11px] text-muted-foreground">Llevando el mensaje de esperanza a más personas</p>
            <p className="cdp-evangelismo-quote truncate text-[11px] text-muted-foreground/80 italic">
              "Id por todo el mundo y predicad el evangelio a toda criatura." — Marcos 16:15
            </p>
          </div>
        </div>
        <div className="cdp-evangelismo-period flex items-center gap-2 sm:ml-auto">
          <Button variant="ghost" size="icon" className="rounded-xl" onClick={irMesAnterior} aria-label="Mes anterior">
            <ChevronLeft className="h-4 w-4" />
          </Button>
          <span aria-live={bannerMovilCdp ? "polite" : undefined} className="flex w-32 items-center justify-center gap-1.5 text-center text-sm font-semibold tracking-tight capitalize">
            {nombreMes(anio, mes)}
            {actualizandoLista && !cargandoLista && <Spinner className="h-3 w-3 text-muted-foreground" />}
          </span>
          <Button variant="ghost" size="icon" className="rounded-xl" onClick={irMesSiguiente} aria-label="Mes siguiente">
            <ChevronRight className="h-4 w-4" />
          </Button>
          {!bannerMovilCdp && <DescargarPdfButton contenedorRef={contenedorRef} nombreArchivo="evangelismo" />}
        </div>
        {bannerMovilCdp && (
          <div className="cdp-evangelismo-controls">
            {puedeAgregarEvangelizado && accionNuevoEvangelizado}
            <DescargarPdfButton contenedorRef={contenedorRef} nombreArchivo="evangelismo" />
          </div>
        )}
      </div>

      {/* Pestañas (2026-09-09, pedido de Matías: seguía siendo mucho scroll,
          sobre todo en móvil) -- mismo patrón que ya usa el Dashboard de CdP
          (Tabs de shadcn/radix) para el mismo problema. "Resumen" agrupa
          métricas/meta/tipo/gráfico; "Calendario" queda solo, es el bloque
          más alto de la pantalla y ahora no compite con el resto. */}
      <Tabs defaultValue="resumen">
        {/* min-w-0 + truncate en cada trigger (2026-09-10, mismo fix ya usado
            en DashboardLiderCdp.tsx para este mismo problema): un grid-item
            sin min-w-0 no se achica más allá del ancho de su contenido
            (whitespace-nowrap de TabsTrigger), así que en mobile "Testimonios
            Elite" se salía de su columna y se solapaba con las otras 2
            pestañas ("atropellada"). Con min-w-0 el trigger se achica al
            ancho real de la columna y el texto se corta con "…" en vez de
            desbordar. */}
        <TabsList aria-label="Secciones de Evangelismo" className="grid w-full grid-cols-3">
          <TabsTrigger value="resumen" className="min-w-0 gap-1.5">
            <LayoutGrid /> <span className="truncate">Resumen</span>
          </TabsTrigger>
          <TabsTrigger value="calendario" className="min-w-0 gap-1.5">
            <CalendarRange /> <span className="truncate">Calendario</span>
          </TabsTrigger>
          <TabsTrigger value="elite" className="min-w-0 gap-1.5">
            <Sparkles /> <span className="truncate">{bannerMovilCdp ? "Testimonios" : "Testimonios Elite"}</span>
          </TabsTrigger>
        </TabsList>

        <TabsContent value="resumen">
      {/* 3 métricas protagonistas -- reemplaza el KpiCard+DonutRing de antes
          por el mismo lenguaje "SaaS pastel" que ya usa el Dashboard de CdP
          (CardIndicadorPastel, 2026-09-08). Un solo número grande por card,
          sin competir entre sí por atención. */}
      <div className="cdp-evangelismo-metrics grid grid-cols-1 gap-3 sm:grid-cols-3">
        {cargandoTasa ? (
          <>
            <Skeleton className="h-[164px] w-full rounded-2xl" />
            <Skeleton className="h-[164px] w-full rounded-2xl" />
            <Skeleton className="h-[164px] w-full rounded-2xl" />
          </>
        ) : (
          <>
            <CardIndicadorPastel compacto={bannerMovilCdp}
              icon={UserPlus}
              label={bannerMovilCdp ? "Personas registradas" : "Evangelizados este mes"}
              color={AZUL}
              valor={evangelizadosActual}
              descripcion={tasa?.meta != null ? `${tasa.tasa}% de la meta de ${tasa.meta}` : `${evangelizadosAnterior} el mes pasado`}
              variacion={variacionCard}
            />
            <CardIndicadorPastel compacto={bannerMovilCdp}
              icon={Target}
              label="Meta vigente"
              color={MORADO}
              valor={tasa?.meta ?? '—'}
              descripcion={
                tasa?.meta == null
                  ? 'Todavía sin definir'
                  : esMetaAsignada(tasa.origen)
                    ? metaAsignadaCumplida
                      ? '¡Meta cumplida!'
                      : `Faltan ${tasa.meta - evangelizadosActual} · asignada por ${quienAsignoMeta(tasa.origen)}`
                    : 'Meta propia de tu Casa de Paz'
              }
            />
            <CardIndicadorPastel compacto={bannerMovilCdp}
              icon={Flame}
              label="Racha actual"
              color={NARANJA}
              valor={rachaDias}
              descripcion={
                rachaDias > 0
                  ? `día${rachaDias === 1 ? '' : 's'} seguidos con evangelismo`
                  : mejorDia
                    ? `Mejor día: ${mejorDia.cantidad} el ${fechaLegible(mejorDia.fecha)}`
                    : 'Sin actividad este mes'
              }
            />
          </>
        )}
      </div>

      {/* Editor de meta: mismo control de siempre (Input + Guardar de la meta
          propia, estado de la meta de Red), solo reubicado -- ya no hace
          falta que compita visualmente con las 3 cards de arriba. */}
      {!bannerMovilCdp && editorMetas}
      <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
        {!bannerMovilCdp && desglosePorTipo}
        <section className="overflow-hidden rounded-2xl border border-border/60 bg-card lg:col-span-2" data-evangelizados-mes={bannerMovilCdp || undefined}>
          <TarjetaHeader
            icon={HeartHandshake}
            color={bannerMovilCdp ? "#ffb600" : VERDE}
            titulo="Evangelizados del mes"
            descripcion={`${evangelizados.length} en ${nombreMes(anio, mes)}`}
          />
          <div className="flex flex-col gap-3 p-5">
            {cargandoLista && <Skeleton className="h-40 w-full rounded-xl" />}
            {!cargandoLista && evangelizados.length === 0 && (
              <p className="text-sm text-muted-foreground">Nadie registrado todavía este mes.</p>
            )}
            {!bannerMovilCdp && !cargandoLista && evangelizados.length > 0 && (
              <Suspense fallback={<Skeleton className="h-56 w-full rounded-xl" />}>
                <EvangelismoTrendChart anio={anio} mes={mes} evangelizados={evangelizados} />
              </Suspense>
            )}
            {/* Alto fijo con scroll propio: la lista no debe estirar la card entera
                cuando hay muchos evangelizados -- el resto del layout no se entera. */}
            {evangelizados.length > 0 && (
              <div className="cdp-evangelismo-people flex max-h-48 flex-col gap-1 overflow-y-auto pr-1">
                {personasMes.map((e) => (
                  <div key={e.id} className="flex items-center justify-between gap-2 rounded-xl px-1 py-1.5 text-sm hover:bg-muted/50">
                    <PersonaNombreLink personaId={e.persona_id} className="min-w-0 truncate font-medium">{e.nombre_completo}</PersonaNombreLink>
                    <span className="shrink-0 text-xs text-muted-foreground">{fechaLegible(e.fecha)}</span>
                  </div>
                ))}
              </div>
            )}
            {bannerMovilCdp && <Paginas pagina={mesVisible} total={evangelizados.length} cambiar={setPaginaMes} />}
          </div>
        </section>
      </div>
      {bannerMovilCdp && (
        <div className="cdp-evangelismo-disclosures">
          <DetalleEvangelismo titulo="Ver y ajustar las metas">{editorMetas}</DetalleEvangelismo>
          <DetalleEvangelismo titulo="Ver por tipo de persona">{desglosePorTipo}</DetalleEvangelismo>
          {!cargandoLista && evangelizados.length > 0 && (
            <DetalleEvangelismo titulo="Ver gráfico del mes">
              <div className="cdp-evangelismo-chart">
                <div className="cdp-evangelismo-chart-key" aria-label="Series del gráfico">
                  <span>Personas por día</span>
                </div>
                <Suspense fallback={<Skeleton className="h-56 w-full rounded-xl" />}>
                <EvangelismoTrendChart anio={anio} mes={mes} evangelizados={evangelizados} ondas />
                </Suspense>
              </div>
            </DetalleEvangelismo>
          )}
        </div>
      )}
        </TabsContent>

        <TabsContent value="calendario">
      {/* Calendario: qué días se salió a evangelizar, con el detalle de a quién se ganó ese día */}
      <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
        <section data-cdp-calendar-card={bannerMovilCdp || undefined} className="overflow-hidden rounded-2xl border border-border/60 bg-card lg:col-span-2">
          <TarjetaHeader
            icon={CalendarRange}
            color={bannerMovilCdp ? "#ff9826" : AZUL}
            titulo="Calendario de evangelismo"
            descripcion={bannerMovilCdp ? "Tocá un día para ver su actividad" : "Días en los que se registró al menos un evangelizado"}
          />
          <div className="cdp-evangelismo-calendar p-4">
            {cargandoLista ? (
              <Skeleton className="h-80 w-full rounded-2xl" />
            ) : (
              <CalendarioEvangelismo
                anio={anio}
                mes={mes}
                evangelizados={evangelizados}
                diaSeleccionado={diaSeleccionado}
                onSeleccionarDia={seleccionarDia}
              />
            )}
            {bannerMovilCdp && !cargandoLista && (
              <p className="cdp-evangelismo-legend"><span aria-hidden="true" />Hubo evangelismo</p>
            )}
          </div>
        </section>

        <section data-cdp-calendar-card={bannerMovilCdp || undefined} className="overflow-hidden rounded-2xl border border-border/60 bg-card">
          <TarjetaHeader
            icon={HeartHandshake}
            color={bannerMovilCdp ? "#ffb600" : AZUL}
            titulo={diaSeleccionado ? fechaLegible(diaSeleccionado) : 'Resumen del mes'}
            descripcion={
              diaSeleccionado
                ? `${evangelizadosDelDiaSeleccionado.length} evangelizado${evangelizadosDelDiaSeleccionado.length === 1 ? '' : 's'}`
                : 'Lo más destacado y lo más reciente'
            }
            accion={
              diaSeleccionado && (
                <Button variant="ghost" size="sm" className="shrink-0 gap-1 text-xs" onClick={() => seleccionarDia(null)}>
                  <ChevronLeft className="h-3.5 w-3.5" />
                  Resumen
                </Button>
              )
            }
          />

          <div className="p-5">
          {diaSeleccionado ? (
            <div className="flex flex-col gap-2.5">
              {bannerMovilCdp && tiposDelDia.size > 0 && (
                <p className="text-sm text-muted-foreground">
                  {Array.from(tiposDelDia, ([tipo, cantidad]) => `${cantidad} · ${tipo}`).join(" / ")}
                </p>
              )}
              {evangelizadosDelDiaSeleccionado.length === 0 ? (
                <p className="text-sm text-muted-foreground">Nadie registrado este día.</p>
              ) : (
                personasDia.map((e) => (
                  <div key={e.id} className="flex items-start gap-2 text-sm">
                    <div className="mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full" style={{ backgroundColor: `color-mix(in oklab, ${AZUL} 15%, transparent)` }}>
                      <HeartHandshake className="h-3.5 w-3.5" style={{ color: AZUL }} />
                    </div>
                    <div className="min-w-0">
                      <PersonaNombreLink personaId={e.persona_id} className="font-medium">{e.nombre_completo}</PersonaNombreLink>
                      {e.domicilio && (
                        <p className="flex items-center gap-1 text-xs text-muted-foreground">
                          <MapPin className="h-3 w-3 shrink-0" />
                          {e.domicilio}
                        </p>
                      )}
                    </div>
                  </div>
                ))
              )}
              {bannerMovilCdp && <Paginas pagina={diaVisible} total={evangelizadosDelDiaSeleccionado.length} cambiar={setPaginaDia} />}
            </div>
          ) : (
            <div className="flex flex-col gap-4">
              <div className="grid grid-cols-2 gap-2">
                <button
                  type="button"
                  disabled={!mejorDia}
                  onClick={() => mejorDia && setDiaSeleccionado(mejorDia.fecha)}
                  className="flex flex-col gap-2 rounded-xl border border-border/60 bg-muted/20 p-3 text-left transition-colors enabled:hover:bg-accent/60 disabled:cursor-default"
                >
                  <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg" style={{ backgroundColor: `color-mix(in oklab, ${AZUL} 12%, transparent)` }}>
                    <Trophy className="h-4 w-4" style={{ color: AZUL }} />
                  </div>
                  <div className="flex min-w-0 flex-col gap-0.5">
                    <p className="text-[10px] font-semibold tracking-wider text-muted-foreground uppercase">Mejor día</p>
                    {mejorDia ? (
                      <>
                        <span className="text-lg font-bold text-foreground">{mejorDia.cantidad}</span>
                        <span className="truncate text-[11px] text-muted-foreground">
                          evangelizado{mejorDia.cantidad === 1 ? '' : 's'} · {fechaLegible(mejorDia.fecha)}
                        </span>
                      </>
                    ) : (
                      <span className="text-sm text-muted-foreground">—</span>
                    )}
                  </div>
                </button>
                <div className="flex flex-col gap-2 rounded-xl border border-border/60 bg-muted/20 p-3">
                  <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg" style={{ backgroundColor: `color-mix(in oklab, ${NARANJA} 12%, transparent)` }}>
                    <Flame className="h-4 w-4" style={{ color: NARANJA }} />
                  </div>
                  <div className="flex min-w-0 flex-col gap-0.5">
                    <p className="text-[10px] font-semibold tracking-wider text-muted-foreground uppercase">Racha este mes</p>
                    {rachaDias > 0 ? (
                      <>
                        <span className="text-lg font-bold text-foreground">
                          {rachaDias} día{rachaDias === 1 ? '' : 's'}
                        </span>
                        <span className="truncate text-[11px] text-muted-foreground">seguidos con evangelismo</span>
                      </>
                    ) : (
                      <span className="text-sm text-muted-foreground">—</span>
                    )}
                  </div>
                </div>
              </div>

              <div>
                <p className="mb-2 text-[11px] font-semibold tracking-wider text-muted-foreground uppercase">Actividad reciente</p>
                {evangelizados.length === 0 ? (
                  <p className="text-sm text-muted-foreground">Nadie registrado todavía este mes.</p>
                ) : (
                  <div className="flex flex-col gap-1">
                    {evangelizados.slice(0, 4).map((e) => (
                      <button
                        key={e.id}
                        type="button"
                        onClick={() => setDiaSeleccionado(e.fecha)}
                        className="flex items-center justify-between gap-2 rounded-lg px-1.5 py-1.5 text-left text-sm transition-colors hover:bg-muted/50"
                      >
                        <span className="min-w-0 truncate font-medium">{e.nombre_completo}</span>
                        <span className="shrink-0 text-xs text-muted-foreground">{fechaLegible(e.fecha)}</span>
                      </button>
                    ))}
                  </div>
                )}
              </div>
            </div>
          )}
          </div>
        </section>
      </div>
        </TabsContent>

        <TabsContent value="elite">
          <TestimoniosElite casaDePazId={cdpActiva as string} movil={bannerMovilCdp} />
        </TabsContent>
      </Tabs>

      {/* Tarjeta motivacional -- puramente emocional, sin dato ni lógica.
          Achicada a una tira de una sola línea (2026-09-09, pedido de
          Matías: "muchos cuadros, mucho scroll" -- ya no es una card con su
          propio borde/ícono circular, solo un renglón discreto de cierre). */}
      {!bannerMovilCdp && (
        <div className="flex items-center gap-2 rounded-xl px-4 py-2.5" style={{ background: `color-mix(in oklab, ${ROSA} 6%, white)` }}>
          <Heart className="h-3.5 w-3.5 shrink-0" style={{ color: ROSA }} />
          <p className="truncate text-[12.5px] text-muted-foreground">
            <span className="font-semibold text-foreground">Cada persona cuenta</span> — tu obediencia hoy puede transformar una vida para siempre.
          </p>
        </div>
      )}

      {cdpActiva && (
        <NuevoEvangelizadoDialog
          open={dialogoAbierto}
          onOpenChange={setDialogoAbierto}
          iglesiaId={iglesiaActivaId}
          cdpId={cdpActiva}
          fechaInicial={aISO(hoy)}
          onCrear={(valores) =>
            crear.mutateAsync({
              casa_de_paz_id: cdpActiva,
              iglesia_id: iglesiaActivaId as string,
              // KAN-407: si el usuario confirmó "sí, es esta persona" en el
              // aviso de posible duplicado, viene con persona_id -- vincula
              // a la persona existente en vez de crear una ficha nueva.
              persona_id: valores.persona_id,
              fecha: valores.fecha,
              primer_nombre: valores.primer_nombre,
              segundo_nombre: valores.segundo_nombre || undefined,
              primer_apellido: valores.primer_apellido,
              segundo_apellido: valores.segundo_apellido || undefined,
              sexo: valores.sexo,
              fecha_nacimiento: valores.fecha_nacimiento || undefined,
              domicilio: valores.domicilio || undefined,
              telefono: valores.telefono || undefined,
              tipo_evangelismo_id: valores.tipo_evangelismo_id,
              evangelizado_por_id: valores.evangelizado_por_id,
              testimonio: valores.testimonio || undefined,
            })
          }
        />
      )}
    </div>
  );
}
