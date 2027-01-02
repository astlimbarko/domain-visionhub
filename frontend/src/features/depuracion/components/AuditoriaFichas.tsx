import { useEffect, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import type { SupabaseClient } from '@supabase/supabase-js'
import { Alert, Autocomplete, Button, Chip, MenuItem, Paper, Stack, TextField, Typography } from '@mui/material'
import { AuditFichaEditor } from './CleanupWorkspace'
import { WorkspaceIcon } from './WorkspaceNavigation'
import { WorkspaceEmpty, WorkspaceLoading } from './WorkspaceFeedback'

type Event = {
  id: string
  occurred_at: string
  action: string
  autor: string
  persona_id: string
  destination_id: string | null
  nombre_ficha: string | null
  nombre_destino: string | null
  cambios: { campo: string; anterior: string | boolean | null; nuevo: string | boolean | null }[]
  telefono_historico: boolean
}
type Suggestion = { id: string; nombre_completo: string }
type Cursor = Pick<Event, 'id' | 'occurred_at'>
const actions: Record<string,string> = { edit: 'Edición', state: 'Cambio SSVA', archive: 'Baja', merge: 'Unión' }
const fields: Record<string,string> = {
  first_name: 'Primer nombre', middle_name: 'Segundo nombre', surname: 'Primer apellido', second_surname: 'Segundo apellido',
  ci: 'CI', birth: 'Fecha de nacimiento', email: 'Correo', telefono: 'Celular', membership: 'Membresía completa',
  primary_house: 'Casa de Paz principal', state: 'Estado SSVA', archived_at: 'Fecha de baja',
  lugar_nacimiento: 'Lugar de nacimiento', estado_civil: 'Estado civil', grado_instruccion: 'Grado de instrucción',
  ocupacion: 'Ocupación', bautizado: 'Bautismo', bautizado_en_nuestra_iglesia: 'Bautismo en nuestra iglesia',
  fecha_bautizo: 'Fecha de bautismo', bautismo_anio: 'Año de bautismo', bautismo_mes: 'Mes de bautismo',
  bautismo_dia: 'Día de bautismo', bautismo_precision_fecha: 'Precisión de la fecha de bautismo',
  fecha_retiro: 'Fecha de retiro', discipulado_nivel: 'Nivel de discipulado',
}
const date = new Intl.DateTimeFormat('es-BO',{dateStyle:'medium',timeStyle:'short',timeZone:'America/La_Paz'})

function label(value: string | boolean | null) {
  if (value === true) return 'Sí'
  if (value === false) return 'No'
  return value || 'Sin dato'
}

export function AuditoriaFichas({ client, scope, church }: { client: SupabaseClient; scope: string; church: boolean }) {
  const [input, setInput] = useState('')
  const [selected, setSelected] = useState<Suggestion | null>(null)
  const [red, setRed] = useState('')
  const [leader, setLeader] = useState('')
  const [editing, setEditing] = useState<string>()
  const [saved, setSaved] = useState(false)
  const [search, setSearch] = useState('')
  const [pages, setPages] = useState<(Cursor | null)[]>([null])
  useEffect(() => {
    const timer = setTimeout(() => {
      setSearch(input.trim())
      setPages([null])
    }, 250)
    return () => clearTimeout(timer)
  }, [input])

  const networks = useQuery({
    queryKey: ['depuracion','auditoria-redes',scope],
    enabled: church,
    queryFn: async () => {
      const { data, error } = await client.rpc('cleandb_scope_redes', { p_scope: scope })
      if (error) throw error
      return (data ?? []) as { id: string; nombre: string }[]
    },
  })
  const leaders = useQuery({
    queryKey: ['depuracion','auditoria-lideres',scope,red],
    enabled: church,
    queryFn: async () => {
      const { data, error } = await client.rpc('cleandb_scope_leaders', { p_scope: scope, p_red: red || null })
      if (error) throw error
      const rows = (data ?? []) as { persona_id: string; nombre: string }[]
      return [...new Map(rows.map(row => [row.persona_id,row])).values()]
        .sort((a,b) => a.nombre.localeCompare(b.nombre,'es'))
    },
  })
  const suggestions = useQuery({
    queryKey: ['depuracion','auditoria-sugerencias',scope,search,red,leader],
    enabled: !selected && search.length >= 2,
    queryFn: async () => {
      const { data, error } = await client.rpc('cleandb_auditoria_sugerencias', {
        p_scope: scope, p_search: search, p_red: red || null, p_leader: leader || null,
      })
      if (error) throw error
      return (data ?? []) as Suggestion[]
    },
  })
  const cursor = pages.at(-1)
  const query = useQuery({
    queryKey: ['depuracion','auditoria',scope,search,selected?.id,red,leader,cursor],
    queryFn: async () => {
      const { data,error } = await client.rpc('cleandb_auditoria_fichas_v2',{
        p_scope: scope, p_search: selected ? null : search || null,
        p_person: selected?.id ?? null, p_red: red || null, p_leader: leader || null,
        p_before_at: cursor?.occurred_at ?? null, p_before_id: cursor?.id ?? null,
      })
      if (error) throw error
      return data as { eventos: Event[]; hay_mas: boolean }
    },
  })
  const rows = query.data?.eventos ?? []
  return <Paper component="section" variant="outlined" className="access-panel cleandb-audit-panel" aria-label="Cambios en fichas">
    <div className="cleandb-audit-filters" data-tour="audit-search">
      <Autocomplete fullWidth freeSolo
        loadingText="Buscando fichas…"
        noOptionsText="No hay fichas que coincidan"
        clearText="Limpiar búsqueda"
        slotProps={{ listbox: { sx: { '& .MuiAutocomplete-option': { overflowWrap: 'anywhere', whiteSpace: 'normal' } } } }} options={suggestions.data ?? []} value={selected}
        inputValue={input} loading={suggestions.isFetching} filterOptions={items => items}
        getOptionLabel={item => typeof item === 'string' ? item : item.nombre_completo}
        getOptionKey={item => typeof item === 'string' ? item : item.id}
        isOptionEqualToValue={(item, value) => item.id === value.id}
        onInputChange={(_event,value,reason) => { setInput(value); if (reason === 'input' || reason === 'clear') setSelected(null) }}
        onChange={(_event,value) => { setSelected(typeof value === 'object' ? value : null); setPages([null]) }}
        renderInput={params => <TextField {...params} size="small" label="Buscar ficha o autor"
          slotProps={{ htmlInput: { ...params.inputProps, maxLength: 160 } }} />}
      />
      {church && <>
        <TextField select size="small" label="Red" value={red} onChange={event => {
          setRed(event.target.value); setLeader(''); setPages([null])
        }}>
          <MenuItem value="">Todas las redes</MenuItem>
          {networks.data?.map(item => <MenuItem key={item.id} value={item.id}>{item.nombre}</MenuItem>)}
        </TextField>
        <TextField select size="small" label="Líder de Casa de Paz" value={leader} onChange={event => {
          setLeader(event.target.value); setPages([null])
        }}>
          <MenuItem value="">Todos los líderes</MenuItem>
          {leaders.data?.map(item => <MenuItem key={item.persona_id} value={item.persona_id}>{item.nombre}</MenuItem>)}
        </TextField>
      </>}
    </div>
    {(networks.isError || leaders.isError) && <Alert severity="warning">No se pudieron cargar todos los filtros.</Alert>}
    {saved && <Alert severity="success" role="status">Ficha actualizada. El cambio quedó registrado en Auditoría.</Alert>}
    {editing && <AuditFichaEditor client={client} scope={scope} person={editing} church={church}
      close={() => setEditing(undefined)} saved={() => {
        setEditing(undefined); setSaved(true); setPages([null]); void query.refetch()
      }} />}
    {query.isPending && <WorkspaceLoading>Consultando cambios…</WorkspaceLoading>}
    {query.isError && <Alert severity="error" action={<Button onClick={() => void query.refetch()}>Reintentar</Button>}>
      No se pudo cargar la auditoría.
    </Alert>}
    {query.isSuccess && !rows.length && <WorkspaceEmpty>No hay cambios registrados para esta búsqueda.</WorkspaceEmpty>}
    {rows.map(row => <Paper key={row.id} component="article" variant="outlined" className="cleandb-audit-event">
      <div className="cleandb-audit-event-header">
        <div className="cleandb-audit-event-identity">
          <Stack direction="row" alignItems="center" flexWrap="wrap" gap={.75}>
            <Typography component="h2" variant="subtitle1" fontWeight={700}>{row.nombre_ficha || 'Ficha'}</Typography>
            <Chip size="small" variant="outlined" label={actions[row.action] ?? row.action}
              color={row.action === 'merge' ? 'info' : row.action === 'archive' ? 'warning' : 'default'} />
          </Stack>
          <Typography variant="body2" color="text.secondary">
            {row.autor} · <time dateTime={row.occurred_at}>{date.format(new Date(row.occurred_at))}</time>
          </Typography>
          <Typography variant="caption" color="text.secondary">Ficha {row.persona_id.slice(-8)}</Typography>
        </div>
        {row.action !== 'archive' && <Button className="cleandb-audit-edit" variant="outlined" size="small"
          startIcon={<WorkspaceIcon name="edit" />} onClick={() => {
            setSaved(false); setEditing(row.destination_id ?? row.persona_id)
          }}>Editar ficha actual</Button>}
      </div>
      {row.destination_id && <Typography className="cleandb-audit-destination" variant="body2">
        <strong>Ficha conservada</strong> · {row.nombre_destino ?? 'Ficha'} · {row.destination_id.slice(-8)}
      </Typography>}
      {row.cambios.length > 0 ? <details className="identity-history cleandb-audit-details">
        <summary>Ver cambios ({row.cambios.length})</summary>
        {row.cambios.map(change => <div className="cleandb-audit-values" key={change.campo}>
          <Typography component="h3" variant="subtitle2">{fields[change.campo] ?? change.campo}</Typography>
          <div><Typography variant="caption" color="text.secondary">Antes</Typography><div>{label(change.anterior)}</div></div>
          <div><Typography variant="caption" color="text.secondary">Después</Typography><div>{label(change.nuevo)}</div></div>
        </div>)}
      </details> : <Typography variant="body2" color="text.secondary">
        Este registro no incluye valores para comparar.
      </Typography>}
      {row.telefono_historico && <Typography variant="body2" color="text.secondary">
        Se añadió un celular. El registro no guardó el número de ese momento.
      </Typography>}
    </Paper>)}
    {query.isSuccess && (rows.length > 0 || pages.length > 1) && <div className="pager">
      <Typography variant="body2" color="text.secondary">Página {pages.length}</Typography>
      <div className="pager-actions">
        <Button disabled={pages.length===1} onClick={() => setPages(current => current.slice(0,-1))}>Anterior</Button>
        <Button disabled={!query.data.hay_mas || !rows.length} onClick={() => {
          const last=rows.at(-1)
          if (last) setPages(current => [...current,{id:last.id,occurred_at:last.occurred_at}])
        }}>Siguiente</Button>
      </div>
    </div>}
  </Paper>
}
