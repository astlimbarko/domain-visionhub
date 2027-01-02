import { useQuery } from '@tanstack/react-query'
import type { SupabaseClient } from '@supabase/supabase-js'

type DetalleFicha = {
  membresia_completada: boolean
  bautizado: boolean | null
  lugar_nacimiento?: string | null
  estado_civil?: string | null
  ocupacion?: string | null
  grado_instruccion?: string | null
  version_detalle?: string | null
  celular?: string | null
  roles: string[]
}

export function useDetalleFicha(client: SupabaseClient, scope: string, personId: string, enabled: boolean) {
  return useQuery({
    queryKey: ['depuracion', 'detalle-ficha', scope, personId],
    enabled,
    gcTime: 0,
    retry: false,
    queryFn: async () => {
      const { data, error } = await client.rpc('cleandb_detalle_ficha', { p_scope: scope, p_person: personId })
      if (error) throw error
      return data as DetalleFicha | null
    },
  })
}
