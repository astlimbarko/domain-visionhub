import { useQuery } from '@tanstack/react-query'
import { RevisionUnion, explicarErrorUnion, type VistaUnion } from './RevisionUnion'
import { ESTADO_CIVIL_LABELS, GRADO_INSTRUCCION_LABELS } from '@/types/persona.types'
import { useDetalleFicha } from '../hooks/useDetalleFicha'
import { isPlaceholderCi } from '../ficha'
import { useEffect, useRef, useState } from 'react'
import type { FormEvent } from 'react'
import type { SupabaseClient } from '@supabase/supabase-js'
import {
  Alert, Autocomplete, Button, Checkbox, Chip, Dialog, DialogActions, DialogContent, DialogTitle, IconButton,
  FormControlLabel, MenuItem, Paper, Radio, RadioGroup, Stack, Table, TableBody, TableCell,
  TableContainer, TableHead, TableRow, TextField, Typography,
} from '@mui/material'
import { X } from 'lucide-react'
import type { Scope } from '../types/scope'
import { WorkspaceEmpty, WorkspaceLoading } from './WorkspaceFeedback'
import { ContactoCasaDePaz } from './ContactoCasaDePaz'
import { FichaRoles, useRolesFichas } from './FichaRoles'
import { WorkspaceTour } from './WorkspaceTour'
import { WorkspaceIcon } from './WorkspaceNavigation'

type Person = {
  id: string
  name: string
  first_name: string
  middle_name: string | null
  surname: string
  second_surname: string | null
  ci: string | null
  birth: string | null
  email: string | null
  membership: boolean
  primary_house?: string | null
  state: string | null
  state_name: string | null
  state_since: string | null
  da_roles?: string[]
  version: string | null
  state_version: string | null
}
type State = { code: string; label: string }
type Suggestion = { id: string; nombre_completo: string; ci: string | null }
type Match = { person_a: string; person_a_name: string; person_b: string; person_b_name: string; reason: string }
type Action = 'edit' | 'state' | 'archive' | 'merge' | 'da'
type Operation = { action: Action; people: Person[]; note?: string; groupKey?: string; membership?: boolean }
type DuplicateGroup = { name_key: string; display_name: string; size: number }
type History = {
  states: { id: string; state: string; label: string; started: string; ended: string | null; reason: string | null; merged: boolean; ficha: string }[]
  changes: { id: string; action: Action; reason: string; occurred_at: string }[]
  attendance_count: number | null
  memberships: { id: string; house: string | null; started: string; ended: string | null; principal: boolean }[] | null
  evangelism: { id: string; fecha: string; kind: string; place: string | null; notes: string | null; consolidated: boolean; followups: number; testimonies: number }[] | null
}

const fieldLabels = {
  first_name: 'Primer nombre', middle_name: 'Segundo nombre', surname: 'Primer apellido',
  second_surname: 'Segundo apellido', email: 'Correo de la ficha', ci: 'CI', birth: 'Fecha de nacimiento',
}
const editFields = Object.entries(fieldLabels) as [keyof typeof fieldLabels, string][]
const actionLabel: Record<Action, string> = {
  edit: 'Editar ficha', state: 'Cambiar estado SSVA', archive: 'Dar de baja', merge: 'Unir fichas', da: 'Aplicar DA por cargo',
}
const membershipFields = {
  lugar_nacimiento: { label: 'Lugar de nacimiento', maxLength: 100, options: null },
  estado_civil: { label: 'Estado civil', maxLength: 30, options: ESTADO_CIVIL_LABELS },
  grado_instruccion: { label: 'Grado de instrucción', maxLength: 30, options: GRADO_INSTRUCCION_LABELS },
  ocupacion: { label: 'Ocupación', maxLength: 150, options: null },
}

const stateClasses = new Set(['SIM', 'NC', 'NC_CDP', 'CRE', 'RE', 'RE_CDP', 'ABANDONO', 'DA'])

function StateChip({ code, label }: { code: string | null; label: string | null }) {
  return <Chip size="small" label={code ? label ? `${code} · ${label}` : code : 'Sin estado'} className="cleandb-ssva-chip"
    data-state={code && stateClasses.has(code) ? code : undefined} />
}

export function CleanupWorkspace({ client, scope, section, userId }: {
  client: SupabaseClient
  scope: Scope & { id: string }
  section: 'personas' | 'duplicados'
  userId: string
}) {
  const [stateOptions, setStateOptions] = useState<State[]>([])
  const [operation, setOperation] = useState<Operation>()
  const [revision, reload] = useState(0)
  const [notice, setNotice] = useState('')
  const [stateError, setStateError] = useState('')
  const church = scope.red_id === null && !scope.casa_de_paz_id

  useEffect(() => {
    let active = true
    void client.rpc('cleandb_cleanup_states', { p_scope: scope.id }).then(result => {
      if (!active) return
      if (result.error) setStateError('No se pudo consultar el catálogo SSVA.')
      else { setStateOptions((result.data ?? []) as State[]); setStateError('') }
    })
    return () => { active = false }
  }, [client, scope.id, revision])

  function open(next: Operation) {
    setNotice('')
    setOperation(next)
  }

  return <>
    {stateError && <Alert severity="error">{stateError}</Alert>}
    {notice && <Alert severity="success" role="status">{notice}</Alert>}
    {section === 'personas'
      ? <CleanupDirectory key={revision} client={client} scope={scope.id} houseScope={Boolean(scope.casa_de_paz_id)} church={church} states={stateOptions} onOperation={open} />
      : <CleanupMatches userId={userId} operationActive={Boolean(operation)} dataRevision={revision} client={client} scope={scope.id} church={church} onOperation={open} />}
    {operation && <CleanupDialog client={client} userId={userId} scope={scope.id} church={church} states={stateOptions}
      operation={operation} fromComparison={section === 'duplicados'} close={() => setOperation(undefined)} saved={count => {
        setOperation(undefined)
        setNotice(operation.action === 'merge'
          ? `Unión completada. Se conservó una ficha y se retiraron ${count} del listado activo.`
          : count === 1 ? 'Se guardó la operación.' : `Se actualizaron ${count} fichas.`)
        reload(value => value + 1)
      }} />}
  </>
}

function CleanupDirectory({ client, scope, houseScope, church, states, onOperation }: {
  client: SupabaseClient; scope: string; houseScope: boolean; church: boolean; states: State[]; onOperation: (operation: Operation) => void
}) {
  const [input, setInput] = useState('')
  const [query, setQuery] = useState('')
  const [options, setOptions] = useState<Suggestion[]>([])
  const [suggesting, setSuggesting] = useState(false)
  const [state, setState] = useState('')
  const [daOnly, setDaOnly] = useState(false)
  const [red, setRed] = useState('')
  const [leader, setLeader] = useState('')
  const [redes, setRedes] = useState<{ id: string; nombre: string }[]>([])
  const [leaders, setLeaders] = useState<{ persona_id: string; nombre: string; red_id: string }[]>([])
  const [cursors, setCursors] = useState<(Pick<Person, 'id' | 'surname' | 'first_name'> | null)[]>([null])
  const cursor = cursors[cursors.length - 1]
  const [rows, setRows] = useState<Person[]>([])
  const roles = useRolesFichas(client, scope, rows.map(person => person.id))
  const [hasMore, setHasMore] = useState(false)
  const [selection, setSelection] = useState<Person[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [history, setHistory] = useState<Person>()

  useEffect(() => {
    let active = true
    setOptions([])
    setSuggesting(input.trim().length >= 2)
    if (input.trim().length < 2) return
    const timer = setTimeout(() => {
      void client.rpc('cleandb_person_suggest', { p_scope: scope, p_search: input.trim(), p_limit: 8 }).then(result => {
        if (!active) return
        setSuggesting(false)
        if (!result.error) setOptions((result.data ?? []) as Suggestion[])
      })
    }, 250)
    return () => { active = false; clearTimeout(timer) }
  }, [client, scope, input])

  useEffect(() => {
    let active = true
    void client.rpc('cleandb_scope_redes', { p_scope: scope }).then(result => {
      if (active && !result.error) setRedes((result.data ?? []) as { id: string; nombre: string }[])
    })
    return () => { active = false }
  }, [client, scope])

  useEffect(() => {
    let active = true
    void client.rpc('cleandb_scope_leaders', { p_scope: scope, p_red: red || null }).then(result => {
      if (active && !result.error) setLeaders((result.data ?? []) as { persona_id: string; nombre: string; red_id: string }[])
    })
    return () => { active = false }
  }, [client, scope, red])

  useEffect(() => {
    let active = true
    setLoading(true)
    setError('')
    const base = {
      p_scope: scope, p_query: query, p_state: state || null,
      p_after_surname: cursor?.surname ?? null, p_after_name: cursor?.first_name ?? null, p_after_id: cursor?.id ?? null,
    }
    void client.rpc(daOnly ? 'cleandb_ssva_da_page' : 'cleandb_cleanup_page_v2',
      daOnly ? base : { ...base, p_red: red || null, p_leader: leader || null, p_house: null }
    ).then(result => {
      if (!active) return
      setLoading(false)
      if (result.error) { setRows([]); setHasMore(false); setError(result.error.message); return }
      const page = (result.data ?? []) as { person: Person; has_more: boolean }[]
      setRows(page.map(row => row.person))
      setHasMore(page[0]?.has_more ?? false)
    })
    return () => { active = false }
  }, [client, scope, query, state, cursor, daOnly, red, leader])

  function search(value: string) {
    setInput(value)
    setQuery(value.trim())
    setCursors([null])
    setSelection([])
  }

  function toggle(person: Person, checked: boolean) {
    setSelection(current => checked ? current.length < 50 ? [...current, person] : current : current.filter(item => item.id !== person.id))
  }

  return <Paper component="section" variant="outlined" className="access-panel cleanup-directory" data-tour="people-directory">
    <div className="cleanup-filters">
      <Typography component="h2" variant="h6">Buscar una ficha</Typography>
      <div className="cleanup-search">
      <Autocomplete freeSolo fullWidth size="small" value={null} inputValue={input}
        options={options} loading={suggesting} loadingText={<WorkspaceLoading compact>Buscando fichas…</WorkspaceLoading>} filterOptions={items => items}
        onInputChange={(_, value, reason) => { if (reason === 'input') setInput(value); if (reason === 'clear') search('') }}
        onChange={(_, value) => search(typeof value === 'string' ? value : value?.ci || value?.nombre_completo || '')}
        getOptionKey={option => typeof option === 'string' ? option : option.id}
        getOptionLabel={option => typeof option === 'string' ? option : option.nombre_completo}
        renderOption={({ key, ...props }, option) => <li key={key} {...props}>
          <div><strong>{option.nombre_completo}</strong>{option.ci && <div className="table-secondary">CI {option.ci}</div>}</div>
        </li>}
        renderInput={params => <TextField {...params} data-tour="people-search" label="Buscar por nombre o CI" />} />
      <Button variant="contained" startIcon={<WorkspaceIcon name="search" />} onClick={() => search(input)}>Buscar</Button>
      </div>
      <div className="cleanup-filter-fields">
      <TextField data-tour="state-filter" select fullWidth size="small" label="Estado SSVA" value={state}
        onChange={event => { setState(event.target.value); setCursors([null]); setSelection([]) }}>
        <MenuItem value="">Todos los estados</MenuItem>
        {states.map(option => <MenuItem key={option.code} value={option.code}>{option.code} · {option.label}</MenuItem>)}
      </TextField>
      {church && <TextField select fullWidth size="small" label="Red" value={red} disabled={daOnly}
        onChange={event => { setRed(event.target.value); setLeader(''); setCursors([null]); setSelection([]) }}>
        <MenuItem value="">Todas las redes</MenuItem>
        {redes.map(option => <MenuItem key={option.id} value={option.id}>{option.nombre}</MenuItem>)}
      </TextField>}
      {!houseScope && <TextField select fullWidth size="small" label="Líder de casa de paz" value={leader} disabled={daOnly}
        onChange={event => { setLeader(event.target.value); setCursors([null]); setSelection([]) }}>
        <MenuItem value="">Todos los líderes</MenuItem>
        {leaders.map(option => <MenuItem key={option.persona_id + '-' + option.red_id} value={option.persona_id}>{option.nombre}</MenuItem>)}
      </TextField>}
      </div>
    </div>
    <FormControlLabel control={<Checkbox checked={daOnly} onChange={(_, checked) => {
      setDaOnly(checked)
      setState('')
      setRed('')
      setLeader('')
      setCursors([null])
      setSelection([])
    }} />} label="Solo cargos vigentes pendientes de DA" />
    {daOnly && !states.some(option => option.code === 'DA') && <Alert severity="info">
      Puedes revisar quién cumple la regla. Discípulo activo (DA) sigue deshabilitado en el catálogo compartido.
    </Alert>}
    <div className="cleanup-batch" data-selected={selection.length > 0} data-tour="cleanup-batch">
      <Typography variant="body2">{selection.length ? selection.length === 1 ? '1 ficha seleccionada' : `${selection.length} fichas seleccionadas` : 'Marca las fichas que quieras modificar juntas.'}</Typography>
      {!loading && rows.length > 0 && <FormControlLabel
        control={<Checkbox checked={rows.every(row => selection.some(item => item.id === row.id))}
          indeterminate={rows.some(row => selection.some(item => item.id === row.id)) && !rows.every(row => selection.some(item => item.id === row.id))}
          onChange={(_, checked) => setSelection(current => {
            const outsidePage = current.filter(item => !rows.some(row => row.id === item.id))
            return checked ? [...outsidePage, ...rows].slice(0, 50) : outsidePage
          })} />}
        label="Seleccionar fichas de esta página" />}

      {selection.length > 0 && <Stack direction="row" flexWrap="wrap" gap={.5}>
        {daOnly && church && <Button variant="contained" disabled={!states.some(option => option.code === 'DA')}
          onClick={() => onOperation({ action: 'da', people: selection })}>Aplicar DA por cargo</Button>}
        <Button onClick={() => onOperation({ action: 'state', people: selection })}>Cambiar estado</Button>
        {church && <Button disabled={selection.length !== 2} onClick={() => onOperation({ action: 'merge', people: selection })}>Comparar y unir</Button>}
        {church && <Button onClick={() => onOperation({ action: 'archive', people: selection })}>Dar de baja</Button>}
        <Button onClick={() => setSelection([])}>Limpiar selección</Button>
      </Stack>}
    </div>
    {error && <Alert severity="error">{error}</Alert>}
    {loading && <WorkspaceLoading>Cargando fichas…</WorkspaceLoading>}
    {!loading && !error && !rows.length && <WorkspaceEmpty>No hay fichas que coincidan con el filtro.</WorkspaceEmpty>}
    {!loading && rows.length > 0 && <>
      <TableContainer className="queue-table responsive-table cleanup-directory-table">
        <Table size="small" aria-label="Fichas para depurar">
          <TableHead><TableRow>
            <TableCell>Seleccionar</TableCell><TableCell>Persona</TableCell><TableCell>CI</TableCell><TableCell>Nacimiento</TableCell>
            <TableCell>Estado SSVA</TableCell><TableCell>Rol en la plataforma</TableCell><TableCell>Gestionar ficha</TableCell>
          </TableRow></TableHead>
          <TableBody>{rows.map(person => {
            const checked = selection.some(item => item.id === person.id)
            return <TableRow key={person.id} selected={checked} hover>
              <TableCell data-select><Checkbox checked={checked} disabled={!checked && selection.length >= 50}
                slotProps={{ input: { 'aria-label': 'Seleccionar a ' + person.name } }}
                onChange={(_, selected) => toggle(person, selected)} /></TableCell>
              <TableCell data-primary><span className="cleandb-person-contact">
                <strong>{person.name}</strong><ContactoCasaDePaz client={client} scope={scope} person={person}
                  onEdit={() => onOperation({ action: 'edit', people: [person], membership: true })} />
              </span>
                <Typography variant="caption" color="text.secondary" display="block">
                  Membresía {person.membership ? 'completa' : 'sin completar'}
                </Typography>
                {daOnly && person.da_roles?.length ? <div className="table-secondary">{person.da_roles.join(' · ')}</div> : null}
              </TableCell>
              <TableCell data-label="CI">{person.ci || '—'}</TableCell>
              <TableCell data-label="Nacimiento">{person.birth || '—'}</TableCell>
              <TableCell data-label="SSVA"><StateChip code={person.state} label={person.state_name} /></TableCell>
              <TableCell data-label="Rol en la plataforma" className="cleanup-directory-roles">
                <FichaRoles roles={roles.data?.get(person.id)} loading={roles.isPending} />
              </TableCell>
              <TableCell data-action>
                <Stack className="cleanup-row-actions" direction="row" flexWrap="wrap" gap={.25}>
                  <Button data-tour="person-edit" size="small" startIcon={<WorkspaceIcon name="edit" />} onClick={() => onOperation({ action: 'edit', people: [person] })}>Editar</Button>
                  <Button size="small" startIcon={<WorkspaceIcon name="state" />} onClick={() => onOperation({ action: 'state', people: [person] })}>Cambiar estado</Button>
                  <Button size="small" startIcon={<WorkspaceIcon name="history" />} onClick={() => setHistory(person)}>Ver historial</Button>
                  {church && <Button size="small" startIcon={<WorkspaceIcon name="archive" />} onClick={() => onOperation({ action: 'archive', people: [person] })}>Dar de baja</Button>}
                </Stack>
              </TableCell>
            </TableRow>
          })}</TableBody>
        </Table>
      </TableContainer>
    </>}
    {!loading && (rows.length > 0 || cursors.length > 1) && <div className="pager">
      <Typography variant="body2" color="text.secondary">Página {cursors.length} · {rows.length} fichas</Typography>
      <div className="pager-actions">
        <Button size="small" startIcon={<WorkspaceIcon name="previous" />} disabled={cursors.length === 1} onClick={() => setCursors(current => current.slice(0, -1))}>Anterior</Button>
        <Button size="small" endIcon={<WorkspaceIcon name="next" />} disabled={!hasMore || rows.length === 0} onClick={() => {
          const { id, surname, first_name } = rows[rows.length - 1]
          setCursors(current => [...current, { id, surname, first_name }])
        }}>Siguiente</Button>
      </div>
    </div>}
    {history && <PersonHistory client={client} scope={scope} person={history} close={() => setHistory(undefined)} />}
  </Paper>
}

function CleanupMatches({ client, scope, church, dataRevision, operationActive, onOperation, userId }: {
  client: SupabaseClient; scope: string; church: boolean; dataRevision: number; operationActive: boolean; userId: string; onOperation: (operation: Operation) => void
}) {
  const [query, setQuery] = useState('')
  const [red, setRed] = useState('')
  const [leader, setLeader] = useState('')
  const [networks, setNetworks] = useState<{ id: string; nombre: string }[]>([])
  const [leaders, setLeaders] = useState<{ id: string; nombre: string }[]>([])
  const [filterError, setFilterError] = useState('')
  const [rows, setRows] = useState<Match[]>([])
  const [groups, setGroups] = useState<DuplicateGroup[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [opening, setOpening] = useState<string | null>(null)
  const [comparison, setComparison] = useState<{ people: Person[]; groupKey?: string; revision: number }>()
  const [feedback, setFeedback] = useState('')
  const [decisionError, setDecisionError] = useState('')
  const [note, setNote] = useState('')
  const [saving, setSaving] = useState(false)
  const [distinctIds, setDistinctIds] = useState<string[]>([])
  const [revision, refresh] = useState(0)

  useEffect(() => {
    if (!church) return
    let active = true
    void client.rpc('cleandb_scope_redes', { p_scope: scope }).then(result => {
      if (!active) return
      if (result.error) setFilterError('No se pudieron cargar las redes.')
      else setNetworks(result.data ?? [])
    })
    return () => { active = false }
  }, [church, client, scope])

  useEffect(() => {
    if (!church) return
    let active = true
    void client.rpc('cleandb_scope_leaders', { p_scope: scope, p_red: red || null }).then(result => {
      if (!active) return
      if (result.error) setFilterError('No se pudieron cargar los líderes de Casa de Paz.')
      else {
        const options = (result.data ?? []) as { persona_id: string; nombre: string }[]
        setLeaders([...new Map(options.map(item => [item.persona_id, { id: item.persona_id, nombre: item.nombre }])).values()]
          .sort((a, b) => a.nombre.localeCompare(b.nombre, 'es')))
      }
    })
    return () => { active = false }
  }, [church, client, scope, red])

  useEffect(() => {
    let active = true
    setLoading(true)
    setError('')
    const timer = setTimeout(() => {
      const search = query.trim() || null
      const args = { p_scope: scope, p_search: search }
      const filters = { ...args, p_red: red || null, p_leader: leader || null }
      const filtered = church && Boolean(red || leader)
      void Promise.all([
        client.rpc(filtered ? 'cleandb_duplicate_groups_by_leader' : 'cleandb_duplicate_groups', filtered ? filters : args),
        client.rpc(filtered ? 'cleandb_duplicate_suggestions_by_leader' : 'cleandb_duplicate_suggestions',
          { ...(filtered ? filters : args), p_limit: 30 }),
      ]).then(([groupResult, pairResult]) => {
        if (!active) return
        setLoading(false)
        setGroups((groupResult.data ?? []) as DuplicateGroup[])
        setRows((pairResult.data ?? []) as Match[])
        const failure = groupResult.error ?? pairResult.error
        if (failure) setError(failure.message)
      })
    }, 250)
    return () => { active = false; clearTimeout(timer) }
  }, [client, scope, query, revision, dataRevision, church, red, leader])

  async function compare(match: Match) {
    setOpening(match.person_a + match.person_b)
    setError('')
    setFeedback('')
    setDecisionError('')
    setNote('')
    setDistinctIds([])
    try {
      const results = await Promise.all([match.person_a, match.person_b].map(id =>
        client.rpc('cleandb_cleanup_list', { p_scope: scope, p_person: id })))
      const people = results.map(result => result.error ? null : result.data?.[0]?.person as Person | undefined)
      if (!people[0] || !people[1]) {
        const unavailable = people.flatMap((person, index) => person ? [] : [index === 0 ? 'A' : 'B'])
        setError(`No se pudo cargar la ficha ${unavailable.join(' ni la ficha ')}. Puede haber cambiado o estar fuera del alcance actual. Actualiza la búsqueda.`)
        return
      }
      setComparison({ people: [people[0], people[1]], revision: dataRevision })
    } finally {
      setOpening(null)
    }
  }

  async function compareGroup(group: DuplicateGroup) {
    setOpening(group.name_key)
    setError('')
    setFeedback('')
    setDecisionError('')
    setNote('')
    setDistinctIds([])
    try {
      const result = await client.rpc('cleandb_duplicate_group_people', { p_scope: scope, p_key: group.name_key })
      const people = (result.data ?? []) as Person[]
      if (result.error || people.length < 2) {
        setError(result.error?.message ?? 'El grupo cambió. Actualiza la búsqueda.')
        return
      }
      setComparison({ people, groupKey: group.name_key, revision: dataRevision })
    } finally {
      setOpening(null)
    }
  }

  async function markDistinct() {
    if (!comparison || saving) return
    const ids = comparison.groupKey ? distinctIds : comparison.people.map(person => person.id)
    if (ids.length !== 2) return
    setSaving(true)
    setDecisionError('')
    try {
      const result = await client.rpc('cleandb_duplicate_mark_distinct', {
        p_scope: scope, p_person_a: ids[0], p_person_b: ids[1], p_note: note.trim() || null,
      })
      if (result.error) { setDecisionError(result.error.message); return }
      setComparison(undefined)
      setFeedback('Marcadas como personas distintas. Ambas fichas siguen activas.')
      refresh(value => value + 1)
    } catch {
      setDecisionError('No se pudo confirmar la decisión. Intenta de nuevo.')
    } finally {
      setSaving(false)
    }
  }

  function openOperation(action: 'edit' | 'merge', people: Person[], membership = false) {
    onOperation({ action, people, membership, note: action === 'merge' ? note.trim() : undefined, groupKey: action === 'merge' ? comparison?.groupKey : undefined })
  }

  return <Paper component="section" variant="outlined" className="access-panel cleandb-duplicate-panel" data-tour="duplicate-panel">
    <Typography component="h2" variant="h6">Coincidencias sugeridas</Typography>
    <TextField data-tour="match-search" size="small" label="Buscar coincidencias por nombre o CI" value={query}
      onChange={event => setQuery(event.target.value)} />
    {church && <div className="access-form">
      <TextField select size="small" label="Red" value={red}
        onChange={event => { setRed(event.target.value); setLeader(''); setLeaders([]) }}>
        <MenuItem value="">Todas las redes</MenuItem>
        {networks.map(item => <MenuItem key={item.id} value={item.id}>{item.nombre}</MenuItem>)}
      </TextField>
      <TextField select size="small" label="Líder de Casa de Paz" value={leader}
        onChange={event => setLeader(event.target.value)}>
        <MenuItem value="">Todos los líderes</MenuItem>
        {leaders.map(item => <MenuItem key={item.id} value={item.id}>{item.nombre}</MenuItem>)}
      </TextField>
    </div>}
    {filterError && <Alert severity="warning">{filterError}</Alert>}
    {church && (red || leader) && <Typography variant="body2" color="text.secondary">
      Se muestran coincidencias con al menos una ficha vinculada a la selección.
    </Typography>}
    {feedback && <Alert severity="success" role="status">{feedback}</Alert>}
    {error && <Alert severity="error">{error}</Alert>}
    {loading && <WorkspaceLoading>Buscando coincidencias…</WorkspaceLoading>}
    {!loading && !error && !rows.length && !groups.length && <WorkspaceEmpty>No hay coincidencias con este filtro.</WorkspaceEmpty>}
    {!loading && groups.length > 0 && <ul className="access-list duplicate-group-list" aria-label="Grupos de fichas con el mismo nombre">
      {groups.map(group => <li key={group.name_key}>
        <div className="duplicate-group-title"><span className="duplicate-group-icon"><WorkspaceIcon name="duplicados" /></span>
          <div><strong>{group.display_name}</strong><Typography variant="body2" color="text.secondary">{group.size} fichas con el mismo nombre</Typography></div>
        </div>
        <Button data-tour="match-compare" startIcon={<WorkspaceIcon name="compare" />} disabled={Boolean(opening)} loading={opening === group.name_key} onClick={() => void compareGroup(group)}>Comparar grupo</Button>
      </li>)}
    </ul>}
    {!loading && rows.length > 0 && <TableContainer className="queue-table responsive-table">
      <Table size="small" aria-label="Coincidencias sugeridas">
        <TableHead><TableRow><TableCell>Ficha A</TableCell><TableCell>Ficha B</TableCell><TableCell>Motivo</TableCell><TableCell>Acción</TableCell></TableRow></TableHead>
        <TableBody>{rows.map(row => <TableRow key={row.person_a + row.person_b}>
          <TableCell data-label="Ficha A">{row.person_a_name}</TableCell>
          <TableCell data-label="Ficha B">{row.person_b_name}</TableCell>
          <TableCell data-label="Coincidencia">{row.reason}</TableCell>
          <TableCell data-action><Button data-tour="match-compare" startIcon={<WorkspaceIcon name="compare" />} disabled={Boolean(opening)} loading={opening === row.person_a + row.person_b} onClick={() => void compare(row)}>Comparar fichas</Button></TableCell>
        </TableRow>)}</TableBody>
      </Table>
    </TableContainer>}
    {comparison && !operationActive && comparison.revision === dataRevision && <Dialog className="cleandb-workspace-dialog cleandb-duplicates-dialog" open fullWidth maxWidth="md"
      onClose={() => { if (!saving) setComparison(undefined) }} aria-labelledby="duplicate-comparison-title">
      <DialogTitle id="duplicate-comparison-header">
        <span id="duplicate-comparison-title">{comparison.groupKey ? `Comparar grupo · ${comparison.people.length} fichas` : 'Comparar fichas'}</span>
        <DialogClose disabled={saving} onClick={() => setComparison(undefined)} />
      </DialogTitle>
      <DialogContent className="decision-fields">
        {decisionError && <Alert severity="error">{decisionError}</Alert>}
        {!church && <Alert severity="info">Para revisar o confirmar una unión necesitas un alcance de toda la iglesia. Puedes comparar las fichas con tu alcance actual.</Alert>}
        <ComparePeople client={client} scope={scope} people={comparison.people} onEdit={(person, membership) => openOperation('edit', [person], membership)} disabled={saving}
          distinctIds={comparison.groupKey ? distinctIds : undefined}
          onToggleDistinct={id => setDistinctIds(current => current.includes(id) ? current.filter(item => item !== id) : [...current, id])} />
        {comparison.groupKey && distinctIds.length > 0 && <Typography variant="body2" role="status">
          {distinctIds.length === 2 ? '2 de 2 fichas marcadas.' : '1 de 2 fichas marcadas.'}
        </Typography>}
        <TextField label="Motivo (opcional)" multiline minRows={2} value={note}
          onChange={event => setNote(event.target.value)} disabled={saving}
          slotProps={{ htmlInput: { maxLength: 200 } }} />
      </DialogContent>
      <DialogActions sx={{ flexWrap: 'wrap', gap: .5 }}>
        <Button data-tour="group-distinct-confirm" disabled={saving || Boolean(comparison.groupKey && distinctIds.length !== 2)} variant="outlined" loading={saving} onClick={() => void markDistinct()}>{comparison.groupKey ? 'Confirmar personas distintas' : 'Personas distintas'}</Button>
        {church && <Button data-tour="group-merge-review" disabled={saving || distinctIds.length > 0} variant="contained" onClick={() => openOperation('merge', comparison.people)}>Revisar unión</Button>}
      </DialogActions>
      {comparison.groupKey && <WorkspaceTour contexto="grupo" userId={userId} permiteUnir={church} />}
    </Dialog>}
  </Paper>
}

function ComparePeople({ client, scope, people, onEdit, disabled, distinctIds, onToggleDistinct }: {
  client: SupabaseClient; scope: string; people: Person[]; onEdit?: (person: Person, membership?: boolean) => void; disabled?: boolean
  distinctIds?: string[]; onToggleDistinct?: (id: string) => void
}) {
  const roles = useRolesFichas(client, scope, people.map(person => person.id))
  return <div className="cleandb-cleanup-compare" data-tour={distinctIds ? 'group-compare' : undefined}>
    {people.map((person, index) => <dl className="cleandb-cleanup-person-card" key={person.id}>
      <dt>Ficha {people.length === 2 ? (index === 0 ? 'A' : 'B') : index + 1} · {person.id.slice(-8)}</dt><dd><span className="cleandb-person-contact"><strong>{person.name}</strong>
        <ContactoCasaDePaz client={client} scope={scope} person={person} disabled={disabled} onEdit={onEdit ? () => onEdit(person, true) : undefined} />
      </span></dd>
      <dt>CI</dt><dd>{isPlaceholderCi(person.ci) ? `${person.ci} (sin identificar)` : person.ci || 'Sin dato'}</dd>
      <dt>Nacimiento</dt><dd>{person.birth || 'Sin dato'}</dd>
      <dt>Correo</dt><dd>{person.email || 'Sin dato'}</dd>
      <dt>Roles en la plataforma</dt><dd><FichaRoles roles={roles.data?.get(person.id)} loading={roles.isPending} /></dd>
      <dt>Estado actual</dt><dd><StateChip code={person.state} label={person.state_name} /></dd>
      <dt>Membresía</dt><dd>{person.membership ? 'Completada' : 'Sin completar'}</dd>
      <dt>Casa de Paz principal</dt><dd>{person.primary_house || 'Sin principal registrada'}</dd>
      {distinctIds && onToggleDistinct && <dd className="cleandb-cleanup-card-action" data-tour="group-distinct-choice"><FormControlLabel
        control={<Checkbox checked={distinctIds.includes(person.id)}
          disabled={disabled || (distinctIds.length >= 2 && !distinctIds.includes(person.id))}
          onChange={() => onToggleDistinct(person.id)} />}
        label="Marcar como parte de un par distinto" /></dd>}
      {onEdit && <dd className="cleandb-cleanup-card-action"><Button disabled={disabled} size="small" aria-label={'Editar ficha de ' + person.name}
        onClick={() => onEdit(person)}>Editar ficha</Button></dd>}
    </dl>)}
  </div>
}

function DialogClose({ onClick, disabled }: { onClick: () => void; disabled?: boolean }) {
  return <IconButton aria-label="Cerrar ventana" onClick={onClick} disabled={disabled} edge="end">
    <X size={20} />
  </IconButton>
}

export function AuditFichaEditor({ client, scope, person, church, close, saved }: {
  client: SupabaseClient; scope: string; person: string; church: boolean
  close: () => void; saved: () => void
}) {
  const ficha = useQuery({
    queryKey: ['depuracion', 'editar-auditoria', scope, person],
    gcTime: 0,
    retry: false,
    queryFn: async () => {
      const { data, error } = await client.rpc('cleandb_cleanup_list', { p_scope: scope, p_person: person })
      if (error) throw error
      return (data?.[0]?.person ?? null) as Person | null
    },
  })
  if (ficha.data) return <CleanupDialog client={client} scope={scope} church={church} states={[]}
    userId="" operation={{ action: 'edit', people: [ficha.data], membership: true }} fromComparison={false}
    close={close} saved={saved} />

  return <Dialog open onClose={close} fullWidth maxWidth="xs" aria-labelledby="audit-ficha-title">
    <DialogTitle id="audit-ficha-title">Editar ficha</DialogTitle>
    <DialogContent>
      {ficha.isPending ? <WorkspaceLoading compact>Consultando ficha actual…</WorkspaceLoading>
        : <Alert severity="warning">La ficha ya no está activa o no se puede editar en este alcance.</Alert>}
    </DialogContent>
    <DialogActions><Button onClick={close}>Cerrar</Button></DialogActions>
  </Dialog>
}

function CleanupDialog({ client, scope, church, states, operation, fromComparison, close, saved, userId }: {
  client: SupabaseClient; scope: string; church: boolean; states: State[]; operation: Operation
  fromComparison: boolean
  userId: string
  close: () => void; saved: (count: number) => void
}) {
  const { action, people } = operation
  const first = people[0]
  const detalle = useDetalleFicha(client, scope, first.id, action === 'edit')
  const rolesUnion = useRolesFichas(client, scope, action === 'merge' ? people.map(person => person.id) : [])
  const [membershipDraft, setMembershipDraft] = useState<Partial<Record<keyof typeof membershipFields, string>>>({})
  const keepTitle = useRef<HTMLHeadingElement>(null)
  const mergeError = useRef<HTMLDivElement>(null)
  const [draft, setDraft] = useState<Partial<Record<keyof typeof fieldLabels, string>>>({})
  const [phone, setPhone] = useState('')
  const [state, setState] = useState('')
  const [destinationId, setDestination] = useState('')
  const [reason, setReason] = useState(operation.note ?? '')
  const [evidence, setEvidence] = useState('')
  const [confirmed, setConfirmed] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const changed: Record<string, string | null> = Object.fromEntries(Object.entries(draft).filter(([key, value]) =>
    value.trim() !== (first[key as keyof typeof fieldLabels] ?? '')))
  const newPhone = phone.trim()
  if (newPhone) changed.phone = newPhone
  if (detalle.data) {
    const updates = Object.entries(membershipDraft).filter(([key, value]) =>
      value.trim() !== (detalle.data?.[key as keyof typeof membershipFields] ?? ''))
    if (updates.length) {
      Object.assign(changed, Object.fromEntries(updates), { version_detalle: detalle.data.version_detalle ?? null })
    }
  }
  const sensitive = 'ci' in changed || 'birth' in changed
  const destination = people.find(person => person.id === destinationId)
  const [mergeChoices, setMergeChoices] = useState<Record<string,string>>({})
  const mergeTargets = people.map(({ id, version, state_version }) => ({ id, version, state_version }))
  const previewArgs = {
    p_scope: scope, p_people: mergeTargets, p_destination: destinationId,
    p_choices: mergeChoices, p_group: operation.groupKey ?? null,
  }
  const preview = useQuery({
    queryKey: ['depuracion','revision-union',previewArgs],
    enabled: action === 'merge' && Boolean(destination),
    retry: false,
    queryFn: async () => {
      const { data, error } = await client.rpc('cleandb_revisar_union', previewArgs)
      if (error) throw new Error(error.message)
      return data as VistaUnion
    },
  })
  useEffect(() => {
    if (action === 'merge' && error) mergeError.current?.focus()
  }, [action, error])
  const mergeReady = Boolean(preview.data && !preview.isFetching && !preview.isError
    && !preview.data.bloqueos.length && !preview.data.campos.some(field => field.conflicto && field.valor === null))
  const destructive = action === 'archive' || action === 'merge'
  const ready = (action === 'merge' || action === 'edit' || action === 'da' || Boolean(reason.trim())) && (!sensitive || Boolean(evidence.trim()))
    && (action !== 'edit' || Object.keys(changed).length > 0) && (action !== 'state' || Boolean(state))
    && (action !== 'merge' || mergeReady) && (!destructive || confirmed)

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (busy || !ready) return
    setBusy(true)
    setError('')
    const targets = destination ? people.filter(person => person.id !== destination.id) : people
    const changes = action === 'edit' ? changed : action === 'state' ? { state } : destination ? {
      destination: destination.id, destination_version: destination.version, destination_state_version: destination.state_version,
    } : {}
    try {
      if (action === 'merge') {
        if (!preview.data) return
        const result = await client.rpc('cleandb_revisar_union', { ...previewArgs, p_token: preview.data.token })
        if (result.error) setError(explicarErrorUnion(result.error.message))
        else saved(result.data.unificadas)
        return
      }
      const response = action === 'da'
        ? await client.rpc('cleandb_ssva_da_apply', {
          p_scope: scope, p_targets: targets.map(({ id, version, state_version }) => ({ id, version, state_version })),
        })
        : await client.rpc('cleandb_cleanup_apply', {
          p_scope: scope, p_action: action,
          p_targets: targets.map(({ id, version, state_version }) => ({ id, version, state_version })),
          p_changes: changes, p_reason: reason.trim() || 'Edición de ficha en Depuración.', p_evidence: evidence.trim() || null,
        })
      if (response.error) setError(response.error.message)
      else saved(response.data as number)
    } catch {
      setError('No se pudo verificar la operación. Cierra el formulario y comprueba el historial antes de reintentar.')
    } finally {
      setBusy(false)
    }
  }

  return <Dialog className={action === 'merge' ? 'cleandb-workspace-dialog cleandb-duplicates-dialog' : 'cleandb-workspace-dialog'} component="form" onSubmit={submit} open fullWidth maxWidth="sm" onClose={() => { if (!busy) close() }}
    aria-labelledby="cleanup-dialog-title" slotProps={{ transition: { onEntered: () => keepTitle.current?.focus() } }}>
    <DialogTitle id="cleanup-dialog-header" ref={action === 'merge' ? keepTitle : undefined} tabIndex={action === 'merge' ? -1 : undefined}>
      <span id="cleanup-dialog-title">{action === 'merge' ? '¿Qué ficha quieres conservar?' : operation.membership ? 'Editar membresía' : actionLabel[action]}</span>
      <DialogClose onClick={close} disabled={busy} />
    </DialogTitle>
    <DialogContent className="decision-fields">
      {action !== 'merge' && <div className="cleandb-person-contact">
        <Typography color="text.secondary">{people.length === 1 ? first.name : `${people.length} fichas seleccionadas`}</Typography>
        {people.length === 1 && <ContactoCasaDePaz client={client} scope={scope} person={first} disabled={busy} />}
      </div>}
      {error && action !== 'merge' && <Alert severity="error">{error}</Alert>}
      {action === 'da' && <Typography variant="body2">El estado vigente pasará a Discípulo Activo (DA). La ficha conservará el historial SSVA y se registrará el cargo vigente como motivo del cambio.</Typography>}
      {action === 'edit' && <section aria-label="Roles de la persona">
        <Typography variant="subtitle2">Roles de la persona</Typography>
        <FichaRoles roles={detalle.data?.roles} loading={detalle.isPending} />
      </section>}
      {action === 'edit' && <div className="cleanup-edit-grid">
        {editFields.filter(([key]) => church || (key !== 'ci' && key !== 'birth')).map(([key, label]) =>
          <TextField key={key} label={label} className={key === 'email' ? 'cleanup-edit-wide' : undefined} fullWidth size="small" type={key === 'birth' ? 'date' : key === 'email' ? 'email' : 'text'}
            required={key === 'first_name' || key === 'surname'} value={draft[key] ?? first[key] ?? ''}
            onChange={event => setDraft(current => ({ ...current, [key]: event.target.value }))}
            slotProps={{ inputLabel: key === 'birth' ? { shrink: true } : undefined }} />)}
        <TextField label="Celular" type="tel" size="small" fullWidth value={phone} disabled={busy}
          onChange={event => setPhone(event.target.value)}
          helperText="Completa este campo si la ficha todavía no tiene teléfono."
          slotProps={{ htmlInput: { maxLength: 25, autoComplete: 'off' } }} />
        {sensitive && <TextField required fullWidth className="cleanup-edit-wide" label="Referencia del respaldo" value={evidence}
          slotProps={{ htmlInput: { maxLength: 200 } }} onChange={event => setEvidence(event.target.value)} />}
      </div>}
      {action === 'edit' && detalle.data && <section aria-label="Datos de membresía" className="cleanup-edit-grid">
        <Typography className="cleanup-edit-wide" variant="subtitle2">Datos de membresía</Typography>
        {Object.entries(membershipFields).map(([key, { label, options, maxLength }]) => {
          const field = key as keyof typeof membershipFields
          const value = membershipDraft[field] ?? detalle.data?.[field] ?? ''
          return options
            ? <TextField key={key} select label={label} size="small" value={value} disabled={busy}
                onChange={event => setMembershipDraft(current => ({ ...current, [field]: event.target.value }))}>
                <MenuItem value="">Sin registrar</MenuItem>
                {Object.entries(options).map(([id, text]) => <MenuItem key={id} value={id}>{text}</MenuItem>)}
              </TextField>
            : <TextField key={key} label={label} size="small" value={value} disabled={busy}
                slotProps={{ htmlInput: { maxLength } }}
                onChange={event => setMembershipDraft(current => ({ ...current, [field]: event.target.value }))} />
        })}
      </section>}
      {action === 'edit' && detalle.isError && <Alert severity="warning">No se pudieron cargar los datos de membresía ni los roles.</Alert>}
      {action === 'state' && <>
        {people.length === 1 && <StateChip code={first.state} label={first.state_name} />}
        <TextField select required label="Nuevo estado SSVA" value={state} onChange={event => setState(event.target.value)}>
          {states.map(option => <MenuItem key={option.code} value={option.code} disabled={people.some(person => person.state === option.code)}>{option.code} · {option.label}</MenuItem>)}
        </TextField>
      </>}
      {action === 'merge' && <>
        <RadioGroup data-tour="group-merge-destination" className="cleandb-merge-destination-options" aria-labelledby="cleanup-dialog-title" value={destinationId}
          onChange={event => { setDestination(event.target.value); setMergeChoices({}); setConfirmed(false) }}>
          {people.map(person => <FormControlLabel className="cleandb-merge-destination-option" data-selected={person.id === destinationId}
            key={person.id} value={person.id} control={<Radio />} label={<>
              <Typography component="span" variant="body2" fontWeight={700}>{person.name}</Typography>
              <Typography component="span" variant="caption" color="text.secondary" display="block">
                {['Ficha ' + person.id.slice(-8), person.birth, person.ci && !isPlaceholderCi(person.ci) ? 'CI ' + person.ci : null,
                  person.state_name, person.primary_house].filter(Boolean).join(' · ')}
              </Typography>
              <FichaRoles roles={rolesUnion.data?.get(person.id)} loading={rolesUnion.isPending} />
            </>} />)}
        </RadioGroup>
        <details className="identity-history cleandb-merge-comparison-details">
          <summary>Volver a ver la comparación</summary>
          <ComparePeople client={client} scope={scope} people={people} />
        </details>
        {destination && preview.isPending && <WorkspaceLoading compact>Calculando ficha resultante…</WorkspaceLoading>}
        {preview.isError && <Alert severity="error">{explicarErrorUnion(preview.error.message)}</Alert>}
        {preview.data && <RevisionUnion preview={preview.data} choices={mergeChoices} busy={busy}
          choose={(field, id) => { setMergeChoices(current => ({ ...current, [field]: id })); setConfirmed(false) }} />}
      </>}
      {action === 'archive' && <Typography variant="body2">La baja retira las fichas del listado activo y conserva el registro de la operación. Las fichas con vínculos pendientes quedan protegidas.</Typography>}
      {(action === 'state' || action === 'archive') && <TextField label="Motivo" required multiline minRows={2} value={reason} onChange={event => setReason(event.target.value)}
        slotProps={{ htmlInput: { maxLength: 200 } }} />}
      {action === 'merge' && error && <Alert ref={mergeError} tabIndex={-1} severity="error">
        <strong>No se pudo guardar la unión.</strong> {error}
      </Alert>}
      {destructive && <FormControlLabel data-tour="group-merge-consent" control={<Checkbox checked={confirmed} onChange={(_, checked) => setConfirmed(checked)} />}
        label={action === 'merge' ? 'Confirmo que todas las fichas seleccionadas corresponden a la misma persona.' : 'Confirmo la baja de las fichas seleccionadas.'} />}
    </DialogContent>
    <DialogActions>
      <Button disabled={busy} onClick={close}>{fromComparison ? 'Volver a comparar' : 'Cancelar'}</Button>
      <Button data-tour="group-merge-confirm" disabled={!ready} loading={busy} variant="contained" color={destructive ? 'warning' : 'primary'} type="submit">{action === 'merge' ? 'Confirmar unión' : destructive ? actionLabel[action] : 'Guardar cambios'}</Button>
    </DialogActions>
    {action === 'merge' && operation.groupKey && <WorkspaceTour contexto="union" userId={userId} />}
  </Dialog>
}

function PersonHistory({ client, scope, person, close }: { client: SupabaseClient; scope: string; person: Person; close: () => void }) {
  const [history, setHistory] = useState<History>()
  const [error, setError] = useState('')
  useEffect(() => {
    let active = true
    void client.rpc('cleandb_cleanup_person_history', { p_scope: scope, p_person: person.id }).then(result => {
      if (!active) return
      if (result.error || !result.data) setError('No se pudo consultar el historial de esta ficha.')
      else setHistory(result.data as History)
    })
    return () => { active = false }
  }, [client, scope, person.id])

  return <Dialog className="cleandb-workspace-dialog" open fullWidth maxWidth="sm" onClose={close} aria-labelledby="cleanup-history-title">
    <DialogTitle id="cleanup-history-header">
      <span id="cleanup-history-title">Historial de {person.name}</span>
      <span className="cleandb-person-contact"><ContactoCasaDePaz client={client} scope={scope} person={person} /><DialogClose onClick={close} /></span>
    </DialogTitle>
    <DialogContent className="decision-fields">
      {error && <Alert severity="error">{error}</Alert>}
      {!error && !history && <WorkspaceLoading>Consultando historial…</WorkspaceLoading>}
      {history && <>
        <Typography component="h3" variant="subtitle1">Estados SSVA</Typography>
        {!history.states.length && <Typography color="text.secondary">No hay estados registrados.</Typography>}
        <ul className="cleandb-cleanup-history">{history.states.map(item => <li key={item.id}>
          <StateChip code={item.state} label={item.label} /> <span>{item.started} · {item.ended || (item.merged ? 'Ficha retirada' : 'Vigente')}</span>
          {item.merged && <Typography variant="body2" color="text.secondary">Ficha anterior {item.ficha}</Typography>}
          {item.reason && <Typography variant="body2">{item.reason}</Typography>}
        </li>)}</ul>
        {history.memberships && <>
          <Typography component="h3" variant="subtitle1">Casa de Paz</Typography>
          <Typography variant="body2" color="text.secondary">Reuniones con asistencia registrada: {history.attendance_count ?? 0}</Typography>
          {history.memberships.length > 0 && <ul className="cleandb-cleanup-history">{history.memberships.map(item => <li key={item.id}>
            <strong>{item.house || 'Casa de Paz'}</strong> · {item.principal ? 'Principal' : 'Secundaria'}
            <Typography variant="body2">{item.started} · {item.ended || 'Vigente'}</Typography>
          </li>)}</ul>}
        </>}
        {history.evangelism && <>
          <Typography component="h3" variant="subtitle1">Evangelismo</Typography>
          {history.evangelism.length === 0 && <Typography color="text.secondary">No hay registros de evangelismo.</Typography>}
          <ul className="cleandb-cleanup-history">{history.evangelism.map(item => <li key={item.kind + ':' + item.id}>
            <strong>{item.place || item.kind}</strong> · {item.fecha}
            {item.consolidated && <Typography variant="body2" color="text.secondary">Registro anterior consolidado</Typography>}
            {item.notes && <Typography variant="body2">{item.notes}</Typography>}
            {(item.followups > 0 || item.testimonies > 0) && <Typography variant="body2" color="text.secondary">
              {item.followups} seguimientos · {item.testimonies} testimonios
            </Typography>}
          </li>)}</ul>
        </>}
        <Typography component="h3" variant="subtitle1">Depuración</Typography>
        {!history.changes.length && <Typography color="text.secondary">No hay operaciones de depuración registradas.</Typography>}
        <ul className="cleandb-cleanup-history">{history.changes.map(item => <li key={item.id}>
          <strong>{actionLabel[item.action]}</strong> · {new Date(item.occurred_at).toLocaleDateString('es-BO')}
          <Typography variant="body2">{item.reason}</Typography>
        </li>)}</ul>
      </>}
    </DialogContent>
    <DialogActions><Button onClick={close}>Cerrar</Button></DialogActions>
  </Dialog>
}
