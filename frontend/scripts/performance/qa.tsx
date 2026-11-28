import { lazy, Suspense } from 'react';
import { Dialog, DialogContent, DialogTitle, DialogTrigger } from '../../src/components/ui/dialog';
import { createRoot } from 'react-dom/client';
import { BrowserRouter, Link, Route, Routes } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { useAuthStore } from '../../src/store/auth.store';
import { DashboardLiderCdp } from '../../src/components/dashboard/DashboardLiderCdp';
import { construirContextosDisponibles } from '../../src/utils/contextos-disponibles';
import { CargandoVistaCdp } from '../../src/preview-ui/mobile-cdp/CargandoVistaCdp';
import '../../src/index.css';
import '../../src/preview-ui/appearance.css';
import '../../src/preview-ui/leader-landing.css';
import '../../src/preview-ui/desktop-cdp.css';

const Personas = lazy(() => import('../../src/pages/Personas').then(m => ({ default: m.Personas })));
const Reportes = lazy(() => import('../../src/pages/Reportes').then(m => ({ default: m.Reportes })));
const Calendario = lazy(() => import('../../src/pages/Calendario').then(m => ({ default: m.Calendario })));
const AppShell = lazy(() => import('../../src/components/layout/AppShell').then(m => ({ default: m.AppShell })));
const iglesia = { id: 'iglesia-qa', nombre: 'Iglesia QA', ciudad: 'QA', es_operativo: false, es_pastor: false,
  es_lider_afirmacion: false, es_lider_evangelismo: false, es_lider_jovenes: false, es_encargado_matrimonios: false, iglesia_padre_id: null };
const roles = { es_operativo: false, redes_lider: [], cdp_lider: [{ id: 'casa-qa', etiqueta: 'Casa QA', red_id: 'red-qa', anfitrion_nombre: 'QA', direccion: 'QA' }], cdp_sublider: [] };
if (!(window as unknown as { __VISIONHUB_PERF_QA__?: boolean }).__VISIONHUB_PERF_QA__) {
  throw new Error('This isolated fixture requires the network-intercepting performance runner.');
}
useAuthStore.setState({ personaId: 'persona-qa', iglesiaActivaId: iglesia.id, iglesias: [iglesia],
  contextoActivo: construirContextosDisponibles({ esSuperAdmin: false, iglesia, roles })[0], rolActivo: 'LIDER_CDP', isAuthenticated: true });
const client = new QueryClient({ defaultOptions: { queries: { retry: false, staleTime: 30_000, refetchOnWindowFocus: false } } });
client.setQueryData(['dashboard', 'mis-roles', iglesia.id], roles);
Object.assign(window, { __performanceQa: { pending: () => client.isFetching() } });
const prefix = '/v2/scripts/performance/qa.html';
function QaContent() {
  const content = <div data-preview-panel="lider-cdp">
    <nav aria-label="QA navigation">{['Dashboard', 'Personas', 'Reportes', 'Calendario'].map(name => <Link key={name} style={{ margin: 12 }} to={`${prefix}/${name.toLowerCase()}`}>{name}</Link>)}</nav>
    <main className="cdp-content" style={{ minHeight: 2000 }}><h1>Prueba de navegación</h1>
      <div style={{ marginTop: 600 }}><Dialog><DialogTrigger>Probar modal</DialogTrigger>
        <DialogContent><DialogTitle>Prueba modal</DialogTitle><input aria-label="Campo de prueba" /></DialogContent>
      </Dialog></div>
    </main>
  </div>;
  return <AppShell>{content}</AppShell>;
}
createRoot(document.getElementById('root')!).render(
  <QueryClientProvider client={client}><BrowserRouter>
    {new URLSearchParams(location.search).has('shell') ? <Suspense fallback={<CargandoVistaCdp />}><QaContent /></Suspense> : <div data-preview-panel="lider-cdp">
      <nav aria-label="QA navigation">{['Dashboard', 'Personas', 'Reportes', 'Calendario'].map(name => <Link key={name} style={{ margin: 12 }} to={`${prefix}/${name.toLowerCase()}`}>{name}</Link>)}</nav>
      <main className="cdp-content"><Suspense fallback={<CargandoVistaCdp />}><Routes>
        <Route path={`${prefix}/personas`} element={<Personas />} />
        <Route path={`${prefix}/reportes`} element={<Reportes />} />
        <Route path={`${prefix}/calendario`} element={<Calendario />} />
        <Route path="*" element={<DashboardLiderCdp casaDePazId="casa-qa" indicadoresLider />} />
      </Routes></Suspense></main>
    </div>}
  </BrowserRouter></QueryClientProvider>,
);
