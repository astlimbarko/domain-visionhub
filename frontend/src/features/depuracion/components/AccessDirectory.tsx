import { useEffect, useState } from 'react'
import type { SupabaseClient } from '@supabase/supabase-js'
import { Alert, Button, Chip, MenuItem, Paper, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, TextField, Typography } from '@mui/material'
import type { Scope } from '../types/scope'
import { WorkspaceEmpty, WorkspaceLoading } from './WorkspaceFeedback'
import { WorkspaceIcon } from './WorkspaceNavigation'

const accessLabels = {
  active: 'Vigente',
  global: 'Superadmin · Global',
  blocked: 'Cuenta bloqueada',
  church_via_assignment: 'Toda la iglesia por otra asignación',
  church_inactive: 'Iglesia inactiva',
  network_inactive: 'Red inactiva',
  house_inactive: 'Casa de Paz inactiva',
  role_inactive: 'Sin cargo vigente en la red',
}

type Row = Scope & {
  id: string
  email: string | null
  person_name: string | null
  assigned_at: string
  access_state: keyof typeof accessLabels
  has_more: boolean
}

export function AccessDirectory({ client, catalog, revision, onManage }: {
  client: SupabaseClient
  catalog: Scope[]
  revision: number
  onManage: (email: string) => void
}) {
  const [input, setInput] = useState('')
  const [query, setQuery] = useState('')
  const [church, setChurch] = useState('')
  const [level, setLevel] = useState('')
  const [pages, setPages] = useState<(Pick<Row, 'assigned_at' | 'id'> | null)[]>([null])
  const cursor = pages[pages.length - 1]
  const [rows, setRows] = useState<Row[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(false)

  useEffect(() => {
    let active = true
    setLoading(true)
    setError(false)
    void client.rpc('cleandb_access_directory_v2', {
      p_query: query || null, p_church: church || null, p_level: level || null,
      p_before_date: cursor?.assigned_at ?? null, p_before_id: cursor?.id ?? null,
    }).then(({ data, error }) => {
      if (!active) return
      setLoading(false)
      setError(Boolean(error))
      setRows(error ? [] : (data ?? []) as Row[])
    })
    return () => { active = false }
  }, [client, query, church, level, cursor, revision])

  const churches = catalog.filter(scope => !scope.red_id)
  const next = rows.at(-1)
  return <Paper component="section" variant="outlined" className="access-panel" aria-labelledby="access-directory-title" data-tour="access-directory">
    <Typography component="h2" variant="h6" id="access-directory-title">Personas con acceso asignado</Typography>
    <form className="access-directory-filters" onSubmit={event => {
      event.preventDefault()
      setQuery(input.trim())
      setPages([null])
    }}>
      <TextField size="small" label="Nombre o correo" value={input} onChange={event => setInput(event.target.value)} />
      <Button type="submit" variant="outlined" startIcon={<WorkspaceIcon name="search" />}>Buscar</Button>
      <TextField select size="small" label="Iglesia asignada" value={church} onChange={event => { setChurch(event.target.value); setPages([null]) }}>
        <MenuItem value="">Todas las iglesias</MenuItem>
        {churches.map(scope => <MenuItem key={scope.iglesia_id} value={scope.iglesia_id}>{scope.iglesia_nombre}</MenuItem>)}
      </TextField>
      <TextField select size="small" label="Alcance asignado" value={level} onChange={event => { setLevel(event.target.value); setPages([null]) }}>
        <MenuItem value="">Todos los alcances</MenuItem>
        <MenuItem value="church">Toda la iglesia</MenuItem>
        <MenuItem value="network">Solo una red</MenuItem>
        <MenuItem value="house">Solo una Casa de Paz</MenuItem>
      </TextField>
    </form>
    {error && <Alert severity="error">No se pudo consultar el listado de asignaciones.</Alert>}
    {loading && <WorkspaceLoading>Consultando asignaciones…</WorkspaceLoading>}
    {!loading && !error && rows.length === 0 && <WorkspaceEmpty>No hay asignaciones con estos filtros.</WorkspaceEmpty>}
    {!loading && rows.length > 0 && <TableContainer className="queue-table responsive-table access-directory-table">
      <Table size="small" aria-label="Asignaciones de acceso">
        <TableHead><TableRow>
          <TableCell>Persona</TableCell><TableCell>Iglesia</TableCell><TableCell>Alcance</TableCell><TableCell>Acceso efectivo</TableCell><TableCell>Acción</TableCell>
        </TableRow></TableHead>
        <TableBody>{rows.map(row => <TableRow key={row.id}>
          <TableCell data-primary>
            <div className="access-directory-identity">
              <strong>{row.person_name || row.email || 'Cuenta sin correo'}</strong>
              {row.person_name && row.email && <Typography component="span" variant="body2" color="text.secondary">{row.email}</Typography>}
            </div>
          </TableCell>
          <TableCell data-label="Iglesia">{row.iglesia_nombre}</TableCell>
          <TableCell data-label="Alcance">{row.casa_de_paz_id ? 'Casa de Paz · ' + (row.casa_de_paz_nombre || 'Sin nombre') : row.red_id ? 'Solo red · ' + (row.red_nombre || 'Sin nombre') : 'Toda la iglesia'}</TableCell>
          <TableCell data-label="Acceso efectivo"><Chip size="small" color={row.access_state === 'active' ? 'success' : 'default'} variant="outlined" label={accessLabels[row.access_state]} /></TableCell>
          <TableCell data-action>{row.email && <Button size="small" variant="outlined" onClick={() => onManage(row.email!)}>Administrar</Button>}</TableCell>
        </TableRow>)}</TableBody>
      </Table>
    </TableContainer>}
    {!loading && (rows.length > 0 || pages.length > 1) && <div className="pager">
      <Typography variant="body2" color="text.secondary">Página {pages.length}</Typography>
      <div className="pager-actions">
        <Button startIcon={<WorkspaceIcon name="previous" />} disabled={pages.length === 1} onClick={() => setPages(current => current.slice(0, -1))}>Anterior</Button>
        <Button endIcon={<WorkspaceIcon name="next" />} disabled={!next?.has_more} onClick={() => {
          if (next?.has_more) setPages(current => [...current, { id: next.id, assigned_at: next.assigned_at }])
        }}>Siguiente</Button>
      </div>
    </div>}
  </Paper>
}
