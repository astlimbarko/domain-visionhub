import { CargandoVistaCdp, useCargaInicialCdp } from "./mobile-cdp/CargandoVistaCdp";
import { Spinner } from "@/components/ui/spinner";
import useMediaQuery from "@mui/material/useMediaQuery";
import { LeaderMobileHome } from "./mobile-cdp/LeaderMobileHome";
import { LEADER_MOBILE_QUERY } from "./mobile-cdp/menu-context";
import { useDashboardLiderCdp, useDashboardSubliderCdp } from "@/hooks/useDashboard";
import { LeaderIdentity } from "./LeaderIdentity";
export function LeaderHome({ cdpId, esSublider = false }: { cdpId: string; esSublider?: boolean }) {
  const mobile = useMediaQuery(LEADER_MOBILE_QUERY);
  const lider = useDashboardLiderCdp(esSublider ? undefined : cdpId);
  const sublider = useDashboardSubliderCdp(esSublider ? cdpId : undefined);
  const { data, isLoading, isError, refetch } = esSublider ? sublider : lider;
  const esperandoDatos = isLoading || !data || data.casa_de_paz.id !== cdpId;
  const cargandoVista = useCargaInicialCdp(mobile, esperandoDatos,
    "/mobile-cdp/hero-ribbon-v3.png", "/mobile-cdp/network-emblem.png");
  if (isError)
    return (
      <div role="alert">
        No se pudo cargar tu Casa de Paz.{" "}
        <button type="button" onClick={() => refetch()}>
          Reintentar
        </button>
      </div>
    );
  if (cargandoVista) return <CargandoVistaCdp />;
  if (esperandoDatos || !data)
    return (
      <div className={mobile ? "grid min-h-svh place-items-center" : "grid min-h-40 place-items-center"}
        role="status" aria-label="Cargando tu Casa de Paz">
        <Spinner className="h-8 w-8 text-primary motion-reduce:animate-none" />
      </div>
    );
  if (mobile || esSublider)
    return (
      <LeaderMobileHome
        cdpId={cdpId}
        escritorio={esSublider && !mobile}
        esSublider={esSublider}
        networkColor={data.casa_de_paz.red_color}
        networkName={data.casa_de_paz.red}
      />
    );
  return (
    <div className="cdp-start">
      <LeaderIdentity
        cdpId={cdpId}
        color={data.casa_de_paz.red_color}
        red={data.casa_de_paz.red}
      />
    </div>
  );
}
