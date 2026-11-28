import { usaDisenoCasaDePaz } from '@/preview-ui/cdp-presentation';
import { usePersonasDeCdp } from '@/hooks/usePersonas';
import { CargandoVistaCdp, useCargaInicialCdp } from '@/preview-ui/mobile-cdp/CargandoVistaCdp';
import '@/preview-ui/mobile-cdp/personas-cdp.css';
import useMediaQuery from '@mui/material/useMediaQuery';
import { LEADER_SHARED_DESIGN_QUERY } from '@/preview-ui/mobile-cdp/menu-context';
import { EMBLEMAS_CDP } from '@/preview-ui/mobile-cdp/emblemas';
import { withBasePath } from '@/utils/base-path';
import { lazy, Suspense, useEffect, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { ChevronLeft, ChevronRight, EyeOff, Plus, Search, UserRound } from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button, ButtonScope } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Skeleton } from '@/components/ui/skeleton';
import { Switch } from '@/components/ui/switch';
import { useAuthStore } from '@/store/auth.store';
import { useContextoActivo } from '@/hooks/useContextoActivo';
import { useBuscarPersonas } from '@/hooks/usePersonas';
import type { RolUI } from '@/utils/permisos';
import { CrearPersonaDialog } from '@/components/personas/CrearPersonaDialog';
import { FichaPersonaSheet } from '@/components/personas/FichaPersonaSheet';
import { PersonasDeCdpVista } from '@/components/personas/PersonasDeCdpVista';
import { PersonasDeRedVista } from '@/components/personas/PersonasDeRedVista';

const MembresiaCdp = lazy(() => import('@/pages/MembresiaCdp').then((modulo) => ({ default: modulo.MembresiaCdp })));

function CargandoPersonas() {
  return (
    <div className="flex flex-col gap-4">
      <Skeleton className="h-10 w-48 rounded-xl" />
      <Skeleton className="h-64 w-full rounded-2xl" />
    </div>
  );
}

/**
 * Líder de Red: no administra personas, solo las visualiza. Ve el roster de las
 * Casas de Paz de su Red (con procedencia y marca de fusión), no la búsqueda
 * global de toda la iglesia. La Red visible proviene del ContextoActivo.
 */
function PersonasDeRed({ redId }: { redId: string }) {
  return <PersonasDeRedVista key={redId} redId={redId} />;
}

/**
 * Líder o Sublíder de CdP: ve el roster de solo lectura de los miembros
 * vigentes de su propia Casa de Paz (2026-09-07: se sumó Sublíder, backend
 * ya lo permitía -- fn_personas_de_cdp ya incluía fn_es_sublider_cdp en su
 * chequeo de permiso). La CdP visible proviene del ContextoActivo, igual
 * que Personas de Red.
 */
function PersonasDeCdp({ casaDePazId, compacto = false }: { casaDePazId: string; compacto?: boolean }) {
  return <PersonasDeCdpVista key={casaDePazId} casaDePazId={casaDePazId} compacto={compacto} />;
}

/** Búsqueda global de personas de la iglesia (Supervisor, Pastor). */
function BusquedaPersonas({ rolUI }: { rolUI: RolUI | null }) {
  const iglesiaActivaId = useAuthStore((s) => s.iglesiaActivaId) ?? undefined;
  const [textoInput, setTextoInput] = useState('');
  const [texto, setTexto] = useState('');
  const [incluirOcultas, setIncluirOcultas] = useState(false);
  const [mostrarCrear, setMostrarCrear] = useState(false);
  const [personaSeleccionadaId, setPersonaSeleccionadaId] = useState<string>();
  const [pagina, setPagina] = useState(1);
  // El Supervisor no debe ver los registros de evangelismo tipo "Semilla"
  // (persona real sin datos reales, solo cuenta -- identificados por tener un
  // evangelismo de tipo 'SEMILLA' vigente, no por membresía) mezclados con el
  // resto -- pedido del owner, 2026-08-04/05. El resto de los roles siguen
  // viendo la lista completa, como siempre.
  const excluirSemillas = rolUI === 'SUPERVISOR';

  useEffect(() => { const t = setTimeout(() => setTexto(textoInput), 300); return () => clearTimeout(t); }, [textoInput]);
  useEffect(() => { setPagina(1); }, [texto, incluirOcultas]);
  const { data, isLoading, isFetching } = useBuscarPersonas(iglesiaActivaId, texto, incluirOcultas, excluirSemillas, pagina);
  const resultados = data?.resultados ?? [];
  const total = data?.total ?? 0;
  const totalPaginas = Math.max(1, Math.ceil(total / 20));

  return (
    <div className="flex flex-col gap-5">
      <div className="flex justify-end">
        <Button onClick={() => setMostrarCrear(true)} className="gap-2 rounded-2xl bg-primary text-primary-foreground font-semibold shadow-md shadow-primary/20 hover:bg-primary/90">
          <Plus className="h-4 w-4" /> Nueva persona
        </Button>
      </div>

      <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
        <div className="relative flex-1">
          <Search className="pointer-events-none absolute top-1/2 left-3.5 h-4 w-4 -translate-y-1/2 text-muted-foreground/60" />
          <Input className="h-11 rounded-2xl border-border bg-muted/50 pl-10 text-[14px] text-foreground placeholder:text-muted-foreground/50 focus-visible:bg-background"
            placeholder="Buscar por nombre, CI o correo..." value={textoInput} onChange={(e) => setTextoInput(e.target.value)} />
        </div>
        <label className="flex items-center gap-2 text-[13px] text-muted-foreground">
          <Switch checked={incluirOcultas} onCheckedChange={setIncluirOcultas} /> Incluir ocultas
        </label>
      </div>

      {isLoading ? (
        <div className="flex flex-col gap-2">{Array.from({ length: 5 }).map((_, i) => <Skeleton key={i} className="h-[68px] w-full rounded-2xl" />)}</div>
      ) : resultados.length === 0 ? (
        <div className="flex flex-col items-center gap-3 rounded-3xl border border-border bg-card py-16 shadow-sm">
          <UserRound className="h-8 w-8 text-muted-foreground/50" />
          <p className="text-[13px] text-muted-foreground">{texto.trim() ? 'Sin resultados.' : 'No hay personas registradas.'}</p>
        </div>
      ) : (
        <div className={`flex flex-col gap-1.5 transition-opacity duration-200 ${isFetching ? 'opacity-50' : ''}`}>
          {resultados.map((p) => (
            <button key={p.id} type="button"
              className="group flex items-center justify-between gap-3 rounded-2xl border border-border bg-card px-4 py-3.5 text-left shadow-sm transition-all hover:bg-muted/60 active:scale-[0.998]"
              onClick={() => setPersonaSeleccionadaId(p.id)}>
              <div className="flex min-w-0 items-center gap-3">
                <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-primary/10">
                  <UserRound className="h-4 w-4 text-primary" />
                </div>
                <div className="min-w-0">
                  <p className="flex items-center gap-1.5 truncate text-[13px] font-semibold text-foreground">
                    <span className="truncate">{p.nombre_completo}</span>
                    {p.oculto && <EyeOff className="h-3 w-3 shrink-0 text-muted-foreground/60" />}
                  </p>
                  <p className="truncate text-[11px] text-muted-foreground">
                    {p.edad !== null ? `${p.edad} años` : 'Edad no registrada'}{p.ci && ` · CI ${p.ci}`}{p.casa_de_paz_etiqueta && ` · ${p.casa_de_paz_etiqueta}`}
                  </p>
                </div>
              </div>
              <div className="flex shrink-0 items-center gap-2">
                {p.telefono_principal && <span className="hidden text-[11px] text-muted-foreground sm:inline">{p.telefono_principal}</span>}
                {p.estado_sigla && <Badge variant="secondary" className="rounded-full text-[10px]">{p.estado_sigla}</Badge>}
              </div>
            </button>
          ))}
        </div>
      )}

      {!isLoading && resultados.length > 0 && totalPaginas > 1 && (
        <div className="flex items-center justify-center gap-3 text-[13px]">
          <Button
            variant="outline"
            size="icon"
            className="rounded-xl"
            disabled={pagina <= 1}
            onClick={() => setPagina((p) => Math.max(1, p - 1))}
            aria-label="Página anterior"
          >
            <ChevronLeft className="h-4 w-4" />
          </Button>
          <span className="font-medium text-muted-foreground">
            {pagina} <span className="text-muted-foreground/60">de {totalPaginas}</span>
          </span>
          <Button
            variant="outline"
            size="icon"
            className="rounded-xl"
            disabled={pagina >= totalPaginas}
            onClick={() => setPagina((p) => Math.min(totalPaginas, p + 1))}
            aria-label="Página siguiente"
          >
            <ChevronRight className="h-4 w-4" />
          </Button>
        </div>
      )}

      <CrearPersonaDialog open={mostrarCrear} onOpenChange={setMostrarCrear} iglesiaId={iglesiaActivaId} onCreada={(id) => setPersonaSeleccionadaId(id)} />
      <FichaPersonaSheet personaId={personaSeleccionadaId} onOpenChange={(open) => !open && setPersonaSeleccionadaId(undefined)} />
    </div>
  );
}

/**
 * El Líder de Red visualiza el roster de su Red y el Líder/Sublíder de CdP
 * el de su propia Casa de Paz (todos solo lectura); el resto de los roles
 * con acceso usan la búsqueda global de la iglesia. Cada vista maneja sus
 * propios hooks, igual que pages/CasasDePaz.tsx.
 */
export function Personas() {
  const { contextoActivo, cargando } = useContextoActivo();
  const location = useLocation();
  const movil = useMediaQuery(LEADER_SHARED_DESIGN_QUERY);
  // Acceso directo desde el Dashboard de un Líder/Supervisor de Red (o
  // Pastor/Supervisor) que está "inspeccionando" una Casa de Paz ajena
  // (2026-09-11, DashboardLiderCdp.tsx dentro de pages/Dashboard.tsx) --
  // sin esto, esta página mira contextoActivo (toda la Red del usuario
  // real) en vez de la CdP puntual que se estaba mirando en el dashboard.
  // El backend (fn_es_rol_superior_de_cdp) ya permite ver el roster de
  // cualquier CdP de la propia Red/iglesia, no hacía falta tocar nada ahí.
  const cdpInspeccionada = (location.state as { casaDePazId?: string } | null)?.casaDePazId;
  const cdpMovil = movil && usaDisenoCasaDePaz(contextoActivo?.rolUI) && contextoActivo?.alcance === 'CDP'
    && (!cdpInspeccionada || cdpInspeccionada === contextoActivo.cdpId) ? contextoActivo.cdpId : undefined;
  const { isLoading: cargandoMiembros } = usePersonasDeCdp(cdpMovil);
  const cargandoVista = useCargaInicialCdp(!!cdpMovil, cargando || cargandoMiembros, EMBLEMAS_CDP.personas);
  if (cargandoVista) return <CargandoVistaCdp />;

  if (cargando || !contextoActivo) return <CargandoPersonas />;
  if (cdpMovil) {
    return (
      <ButtonScope.Provider value="cdp-personas">
        <div data-cdp-personas="true">
          <div className="cdp-personas-identidad">
            <img src={withBasePath(EMBLEMAS_CDP.personas)} width={46} height={46} alt="" />
            <h1>Personas de mi Casa de Paz</h1>
          </div>
          <PersonasDeCdpVista key={cdpMovil} casaDePazId={cdpMovil} compacto
            membresia={(
              <Suspense fallback={<CargandoPersonas />}>
                <MembresiaCdp casaDePazId={cdpMovil} compacto />
              </Suspense>
            )}
          />
        </div>
      </ButtonScope.Provider>
    );
  }
  if (cdpInspeccionada) return <PersonasDeCdp casaDePazId={cdpInspeccionada} />;
  if (contextoActivo.alcance === 'RED') return <PersonasDeRed redId={contextoActivo.redId} />;
  if (contextoActivo.alcance === 'CDP') {
    return <PersonasDeCdp casaDePazId={contextoActivo.cdpId} />;
  }
  return <BusquedaPersonas rolUI={contextoActivo.rolUI} />;
}
