import { lazy, Suspense, useEffect, useState } from 'react';
import type { Session } from '@supabase/supabase-js';
import { useCleanDbAccess } from './hooks/useCleanDbAccess';
import { supabase } from '@/services/supabase';
import { workspaceSections } from './components/WorkspaceNavigation';

const CleanDbPage = lazy(() => import('./CleanDbPage'));
const basePath = '/depuracion';

export function isCleanDbPath(pathname: string) {
  const path = pathname.replace(/\/$/, '');
  return Object.keys(workspaceSections).some(section => path === basePath + '/' + section);
}

export function useCleanDbSession() {
  const [session, setSession] = useState<Session | null | undefined>();
  useEffect(() => {
    const { data } = supabase.auth.onAuthStateChange((_event, next) => setSession(next));
    return () => data.subscription.unsubscribe();
  }, []);
  return session;
}

export function useDepuracionDisponible() {
  const session = useCleanDbSession();
  const { access, error, reload } = useCleanDbAccess(supabase, session?.access_token ?? '');
  return {
    disponible: Boolean(access?.scopes.length || access?.admin),
    administradorDelegado: access?.admin === true && access.superadmin !== true,
    ruta: access?.scopes.length ? '/depuracion/personas' : '/depuracion/accesos',
    iglesias: [...new Set(access?.scopes.map(scope => scope.iglesia_nombre).filter(Boolean) ?? [])],
    error,
    reintentar: reload,
    cargando: session === undefined || (Boolean(session) && !access && !error),
  };
}

export function CleanDbRoute() {
  return <Suspense fallback={<p role="status">Cargando depuración…</p>}><CleanDbPage /></Suspense>;
}
