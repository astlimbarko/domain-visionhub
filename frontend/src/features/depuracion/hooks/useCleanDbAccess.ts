import { useEffect, useState } from 'react'
import type { SupabaseClient } from '@supabase/supabase-js'
import type { AccessContext } from '../types/scope'

export function useCleanDbAccess(client: SupabaseClient, sessionKey: string) {
  const [state, setState] = useState<{ client: SupabaseClient; sessionKey: string; access: AccessContext | null; error: string }>()
  const [revision, setRevision] = useState(0)

  useEffect(() => {
    if (!sessionKey) return
    let closed = false
    let request = 0

    async function load() {
      const version = ++request
      const result = await client.rpc('cleandb_access_context')
      if (closed || version !== request) return
      if (result.error) {
        setState({ client, sessionKey, access: null, error: 'No se pudieron comprobar tus permisos de CleanDB.' })
      } else {
        setState({ client, sessionKey, access: result.data as AccessContext, error: '' })
      }
    }

    void load()
    window.addEventListener('focus', load)
    return () => {
      closed = true
      window.removeEventListener('focus', load)
    }
  }, [client, sessionKey, revision])

  const current = state?.client === client && state.sessionKey === sessionKey ? state : undefined
  return {
    access: current?.access ?? null,
    error: current?.error ?? '',
    reload: () => setRevision(value => value + 1),
  }
}
