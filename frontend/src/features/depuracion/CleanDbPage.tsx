import { useEffect, useState } from 'react';
import { useLocation, useParams } from 'react-router-dom';
import { useAuthStore } from '@/store/auth.store';
import { supabase } from '@/services/supabase';
import { CleanDbContent, CleanDbScope } from './components/CleanDbContent';
import { useCleanDbAccess } from './hooks/useCleanDbAccess';
import { useCleanDbSession } from './CleanDbBridge';
import { cleanDbSections } from './components/WorkspaceNavigation';

export default function CleanDbPage() {
  const session = useCleanDbSession();
  if (session === undefined) return <p role="status">Comprobando sesión…</p>;
  if (!session) return null;
  return <CleanDbPageContent key={session.user.id} userId={session.user.id} accessToken={session.access_token} />;
}

function CleanDbPageContent({ userId, accessToken }: { userId: string; accessToken: string }) {
  const { state } = useLocation();
  const correoInicial = typeof state?.correoDepuracion === 'string' ? state.correoDepuracion : undefined;
  const { section: routeSection } = useParams();
  const { access, error, reload } = useCleanDbAccess(supabase, accessToken);
  const [selectedScope, setSelectedScope] = useState('');
  const [auditScope, setAuditScope] = useState('');
  const section = cleanDbSections(access).find(item => item === routeSection);
  const scopes = access?.scopes ?? [];
  const wholeChurch = (item: typeof scopes[number]) => !item.red_id && !item.casa_de_paz_id;
  const churchIds = new Set(scopes.filter(wholeChurch).map(item => item.iglesia_id));
  const auditScopes = [...scopes.filter(wholeChurch), ...scopes.filter(item => !churchIds.has(item.iglesia_id))];
  const scopeOptions = section === 'auditoria' ? auditScopes : scopes;
  const scope = scopeOptions.find(item => item.id === (section === 'auditoria' ? auditScope : selectedScope)) ?? scopeOptions[0];
  const setRutaDepuracion = useAuthStore((s) => s.setRutaDepuracion);

  useEffect(() => {
    if (section) setRutaDepuracion('/depuracion/' + section);
    else if (access) setRutaDepuracion(null);
  }, [access, section, setRutaDepuracion]);

  if (access && !section) return <p role="alert">No tienes acceso a esta sección de depuración.</p>;
  return <section id="workspace-content" className="cleandb-embedded">
    <div className="workspace-main">
      <CleanDbContent client={supabase} userId={userId} access={access} error={error}
        reload={reload} activeScope={scope} section={section} correoInicial={correoInicial}
        selectorAlcance={(section === 'personas' || section === 'duplicados' || section === 'auditoria') &&
          <CleanDbScope scopes={scopeOptions} activeScope={scope} onSelect={section === 'auditoria' ? setAuditScope : setSelectedScope} />} />
    </div>
  </section>;
}
