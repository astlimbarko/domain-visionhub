import type { SupabaseClient } from '@supabase/supabase-js'
import { useQuery } from '@tanstack/react-query'
import { Chip, Stack, Typography } from '@mui/material'
import { FILA_ROL_VISUAL } from '@/utils/seleccionar-rol-visual'

const titulos: Record<string, string> = Object.fromEntries(
  Object.entries(FILA_ROL_VISUAL).map(([codigo, visual]) => [codigo, visual.titulo]),
)
titulos.SUBLIDER_RED = 'Sublíder de Red'
titulos.SUPERVISOR_RED = 'Supervisor de Red'

export function useRolesFichas(client: SupabaseClient, scope: string, personIds: string[]) {
  const ids = [...new Set(personIds)].sort()
  return useQuery({
    queryKey: ['depuracion', 'roles-fichas', scope, ids],
    enabled: ids.length > 0,
    retry: false,
    queryFn: async () => {
      const results = await Promise.all(Array.from({ length: Math.ceil(ids.length / 50) }, async (_, index) => {
        const { data, error } = await client.rpc('cleandb_roles_fichas', {
          p_scope: scope, p_people: ids.slice(index * 50, (index + 1) * 50),
        })
        if (error) throw error
        return (data ?? []) as { persona_id: string; roles: string[] }[]
      }))
      return new Map(results.flat().map(row => [row.persona_id, row.roles]))
    },
  })
}

export function FichaRoles({ roles, loading }: { roles?: string[]; loading?: boolean }) {
  if (!roles?.length) return <Typography component="span" variant="body2" color="text.secondary">
    {loading ? 'Consultando roles…' : roles ? 'Sin roles vigentes registrados' : 'Roles no disponibles'}
  </Typography>

  return <Stack component="span" direction="row" gap={.5} flexWrap="wrap">
    {roles.map(rol => <Chip key={rol} size="small" component="span"
      sx={{ maxWidth: '100%', height: 'auto', minHeight: 24, '& .MuiChip-label': { whiteSpace: 'normal' } }}
      label={titulos[rol] ?? rol.toLowerCase().replaceAll('_', ' ')} />)}
  </Stack>
}
