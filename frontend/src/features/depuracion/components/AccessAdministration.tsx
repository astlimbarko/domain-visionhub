import { useEffect, useState } from 'react'
import type { SupabaseClient } from '@supabase/supabase-js'
import { Alert, Autocomplete, Button, Divider, MenuItem, Paper, TextField, Typography } from '@mui/material'
import type { Account, Assignment, Scope } from '../types/scope'
import { scopeLabel } from '../types/scope'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import { AccessDirectory } from './AccessDirectory'

export function AccessAdministration({ client, onChange, canDelegate = false, initialEmail = '' }: { client: SupabaseClient; onChange: () => void; canDelegate?: boolean; initialEmail?: string }) {
  const queryClient = useQueryClient()
  const [email, setEmail] = useState(initialEmail)
  const [suggestions, setSuggestions] = useState<string[]>([])
  const [account, setAccount] = useState<Account | null>(null)
  const [assignments, setAssignments] = useState<Assignment[]>([])
  const [managedChurches, setManagedChurches] = useState<string[]>([])
  const [church, setChurch] = useState('')
  const [pending, setPending] = useState<Record<string, string[]>>({})
  const levels = pending[church] ?? []
  const targets = Object.entries(pending).flatMap(([iglesia, scopes]) => scopes.map(level => ({ iglesia, level })))
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [message, setMessage] = useState('')
  const [catalog, setCatalog] = useState<Scope[]>([])
  const [houses, setHouses] = useState<{ iglesia_id: string; casa_de_paz_id: string; nombre: string }[]>([])
  const [directoryRevision, setDirectoryRevision] = useState(0)
  const { data: lideres, isFetching: cargandoLideres, isError: errorLideres } = useQuery({
    queryKey: ['depuracion', 'lideres-casas', church],
    enabled: Boolean(church),
    queryFn: async () => {
      const { data, error } = await client.from('casa_de_paz_cargo')
        .select('casa_de_paz_id, cargo:cargo_id!inner(codigo), persona:persona_id!inner(primer_nombre, segundo_nombre, primer_apellido, segundo_apellido)')
        .eq('iglesia_id', church)
        .eq('cargo.codigo', 'LIDER_CDP')
        .is('fecha_fin', null)
        .is('fecha_eliminacion', null)
        .is('persona.fecha_eliminacion', null)
        .order('fecha_inicio', { ascending: true })
      if (error) throw error
      return new Map((data ?? []).map(fila => {
        const persona = Array.isArray(fila.persona) ? fila.persona[0] : fila.persona
        const nombre = [persona?.primer_nombre, persona?.segundo_nombre, persona?.primer_apellido, persona?.segundo_apellido]
          .filter(Boolean).join(' ').trim()
        return [fila.casa_de_paz_id, nombre]
      }))
    },
  })

  function houseLabel(houseId: string) {
    const house = houses.find(item => item.casa_de_paz_id === houseId)
    if (!house) return 'Alcance no disponible'
    const storedLeaders = house.iglesia_id === church ? lideres
      : queryClient.getQueryData<Map<string, string>>(['depuracion', 'lideres-casas', house.iglesia_id])
    const leader = storedLeaders?.get(houseId) || 'Líder sin asignar'
    const name = house.nombre.trim()
    const generatedName = new RegExp('^Casa de Paz ' + houseId.slice(-5) + '$', 'i').test(name)
    return !name || generatedName || name === leader ? leader : leader + ' · ' + name
  }

  useEffect(() => {
    client.rpc('cleandb_access_catalog').then(({ data, error: rpcError }) => {
      if (rpcError) setError('No se pudo cargar el catálogo de iglesias.')
      else setCatalog((data ?? []) as Scope[])
    })
    void client.rpc('cleandb_house_catalog').then(({ data, error: rpcError }) => {
      if (rpcError) setError('No se pudo cargar el catálogo de Casas de Paz.')
      else setHouses(data ?? [])
    })
  }, [client])

  useEffect(() => {
    const query = email.trim()
    if (query.length < 2) { setSuggestions([]); return }
    const timer = setTimeout(() => {
      void client.rpc('cleandb_access_suggest_accounts', { p_query: query }).then(({ data }) => {
        setSuggestions(((data ?? []) as Array<{ email: string }>).map(item => item.email).filter(Boolean))
      })
    }, 250)
    return () => clearTimeout(timer)
  }, [client, email])

  const loadAssignments = async (userId: string) => {
    const [general, byHouse, managers] = await Promise.all([
      client.from('cleandb_access_assignments').select('id, iglesia_id, red_id, assigned_at')
        .eq('usuario_id', userId).is('revoked_at', null),
      client.from('cleandb_house_access_assignments').select('id, iglesia_id, casa_de_paz_id, assigned_at')
        .eq('usuario_id', userId).is('revoked_at', null),
      canDelegate ? client.from('cleandb_access_managers').select('iglesia_id').eq('usuario_id', userId).is('revoked_at', null)
        : Promise.resolve({ data: [], error: null }),
    ])
    setManagedChurches((managers.data ?? []).map(item => item.iglesia_id))
    if (general.error || byHouse.error || managers.error) setError('No se pudieron cargar todas las asignaciones de esta cuenta.')
    setAssignments([...(general.data ?? []), ...(byHouse.data ?? []).map(row => ({ ...row, red_id: null }))]
      .sort((a, b) => b.assigned_at.localeCompare(a.assigned_at)))
  }

  const alreadyAssigned = (level: string) => assignments.some(item => item.iglesia_id === church
    && (level.startsWith('house:') ? item.casa_de_paz_id === level.slice(6)
      : !item.casa_de_paz_id && item.red_id === (level === '__church__' ? null : level)))

  const levelLabel = (level: string) => {
    if (level === '__church__') return 'Toda la iglesia'
    if (level.startsWith('house:')) return houseLabel(level.slice(6))
    return catalog.find(scope => scope.red_id === level)?.red_nombre || 'Red'
  }

  const find = async (targetEmail = email) => {
    setBusy(true); setError(''); setMessage(''); setAccount(null); setAssignments([]); setManagedChurches([]); setPending({}); setChurch('')
    const { data, error: rpcError } = await client.rpc('cleandb_access_find_account', { p_email: targetEmail })
    setBusy(false)
    if (rpcError) return setError(rpcError.message)
    const found = (data?.[0] as Account | undefined) ?? null
    setAccount(found)
    if (found) await loadAssignments(found.usuario_id)
    else { setAssignments([]); setMessage('No se encontró una cuenta con ese correo.') }
  }

  const changeAssignment = async (revoking?: Assignment) => {
    if (!account || busy) return
    setBusy(true); setError(''); setMessage('')
    if (revoking) {
      const { error: rpcError } = await client.rpc(revoking.casa_de_paz_id ? 'cleandb_house_access_revoke' : 'cleandb_access_revoke', { p_assignment_id: revoking.id })
      setBusy(false)
      if (rpcError) return setError(rpcError.message)
      setMessage('Asignación revocada.')
    } else {
      let saved = 0
      try {
        for (const { iglesia, level } of targets) {
          const identity = { p_usuario_id: account.usuario_id, p_iglesia_id: iglesia }
          const { error: rpcError } = level.startsWith('house:')
            ? await client.rpc('cleandb_house_access_grant', { ...identity, p_casa_de_paz_id: level.slice(6) })
            : await client.rpc('cleandb_access_grant', { ...identity, p_red_id: level === '__church__' ? null : level })
          if (rpcError) throw rpcError
          saved += 1
          setPending(current => ({ ...current, [iglesia]: current[iglesia].filter(value => value !== level) }))
        }
        setMessage(saved === 1 ? 'Asignación guardada.' : `${saved} asignaciones guardadas.`)
      } catch (failure) {
        const detail = failure && typeof failure === 'object' && 'message' in failure ? String(failure.message) : ''
        setError(`${saved ? `Se guardaron ${saved} asignaciones. ` : ''}Las asignaciones pendientes siguen seleccionadas. ${detail}`)
      } finally {
        setBusy(false)
      }
    }
    await loadAssignments(account.usuario_id)
    setDirectoryRevision(value => value + 1)
    onChange()
  }

  async function changeManager(iglesia: string, active: boolean) {
    if (!account || !canDelegate || busy || !iglesia) return
    setBusy(true)
    setError('')
    setMessage('')
    try {
      const result = await client.rpc('cleandb_access_manager_set', {
        p_usuario_id: account.usuario_id, p_iglesia_id: iglesia, p_active: active,
      })
      if (result.error) { setError(result.error.message); return }
      await loadAssignments(account.usuario_id)
      setMessage(active ? 'Administración de Depuración habilitada.' : 'Administración de Depuración revocada.')
      onChange()
    } finally {
      setBusy(false)
    }
  }

  return <>
    <Paper id="access-assignment-form" variant="outlined" className="access-panel">
    <Typography component="h2" variant="h6">Asignar acceso a una cuenta</Typography>
    <form className="access-form" data-tour="access-search" onSubmit={event => { event.preventDefault(); if (!busy && email.trim()) void find() }}>
      <Autocomplete
        freeSolo
        options={suggestions}
        filterOptions={(x) => x}
        inputValue={email}
        onInputChange={(_event, value) => setEmail(value)}
        onChange={(_event, value) => { if (typeof value === 'string') { setEmail(value); void find(value) } }}
        disabled={busy}
        renderInput={(params) => <TextField {...params} type="email" label="Correo de la cuenta" helperText="Busca a la persona por el correo de su cuenta." placeholder="persona@ejemplo.com" />}
      />
      <Button type="submit" variant="contained" loading={busy && !account} disabled={busy || !email.trim()}>Buscar cuenta</Button>
    </form>
    {error && <Alert severity="error">{error}</Alert>}
    {message && <Alert severity={message.includes('No se encontró') ? 'warning' : 'success'} role="status">{message}</Alert>}
    {account && <>
      <Divider />
      <div className="account-card">
        <div>
          <Typography variant="subtitle1"><strong>{account.email}</strong></Typography>
          <Typography variant="body2" color="text.secondary">Elige los alcances de una iglesia y cambia de iglesia para añadir más a esta misma cuenta.</Typography>
        </div>
      </div>
      <div className="access-form">
        <TextField select label="Iglesia" value={church} disabled={busy}
          onChange={event => setChurch(event.target.value)}>
          <MenuItem value="">Seleccionar iglesia</MenuItem>
          {catalog.filter(scope => !scope.red_id).map(scope => <MenuItem key={scope.iglesia_id} value={scope.iglesia_id}>{scope.iglesia_nombre}</MenuItem>)}
        </TextField>
        <TextField select label="Alcance (puedes elegir varios)" value={levels} disabled={busy || !church}
          slotProps={{ select: { multiple: true, renderValue: (selected) => {
            const values = selected as string[]
            if (!values.length) return 'Seleccionar alcance'
            return values.map(levelLabel).join(', ')
          } } }}
          onChange={event => {
            const value = event.target.value
            const next = typeof value === 'string' ? value.split(',') : value
            setPending(current => ({
              ...current,
              [church]: next.includes('__church__') ? ['__church__'] : next,
            }))
          }}>
          <MenuItem value="__church__" disabled={alreadyAssigned('__church__')}>Toda la iglesia</MenuItem>
          {catalog.filter(scope => scope.iglesia_id === church && scope.red_id).map(scope => <MenuItem key={scope.red_id} value={scope.red_id ?? ''} disabled={alreadyAssigned(scope.red_id ?? '')}>{scope.red_nombre}</MenuItem>)}
          {cargandoLideres && <MenuItem disabled>Cargando líderes de Casas de Paz…</MenuItem>}
          {errorLideres && <MenuItem disabled>No se pudieron cargar los líderes</MenuItem>}
          {!cargandoLideres && !errorLideres && houses.filter(house => house.iglesia_id === church).map(house =>
            <MenuItem key={house.casa_de_paz_id} value={'house:' + house.casa_de_paz_id} disabled={alreadyAssigned('house:' + house.casa_de_paz_id)}>Casa de Paz · {houseLabel(house.casa_de_paz_id)}</MenuItem>)}
        </TextField>
      </div>
      {targets.length > 0 && <div className="assignments-block">
        <Typography variant="subtitle2">Accesos por guardar</Typography>
        <ul className="access-list">{targets.map(({ iglesia, level }) => <li key={iglesia + ':' + level}>
          <span>{catalog.find(item => item.iglesia_id === iglesia)?.iglesia_nombre} · {levelLabel(level)}</span>
          <Button size="small" disabled={busy} onClick={() => setPending(current => ({
            ...current, [iglesia]: current[iglesia].filter(value => value !== level),
          }))}>Quitar</Button>
        </li>)}</ul>
      </div>}
      <div>
        <Button data-tour="access-assign" variant="contained" loading={busy} onClick={() => void changeAssignment()}
          disabled={busy || !targets.length}>Guardar accesos{targets.length ? ` (${targets.length})` : ''}</Button>
      </div>
      {canDelegate && <div className="assignments-block">
        <Typography variant="subtitle2">Administrar accesos de Depuración</Typography>
        <Typography variant="body2" color="text.secondary">
          La cuenta podrá asignar y revocar accesos de Depuración en las iglesias que habilites aquí.
        </Typography>
        {church && !managedChurches.includes(church) && <Button variant="outlined" disabled={busy}
          onClick={() => void changeManager(church, true)}>Habilitar administración en la iglesia seleccionada</Button>}
        {managedChurches.length > 0 && <ul className="access-list">
          {managedChurches.map(iglesia => <li key={iglesia}>
            <span>{catalog.find(item => item.iglesia_id === iglesia)?.iglesia_nombre ?? 'Iglesia'}</span>
            <Button color="warning" size="small" disabled={busy}
              onClick={() => void changeManager(iglesia, false)}>Revocar administración</Button>
          </li>)}
        </ul>}
      </div>}
      <div className="assignments-block">
        <Typography variant="subtitle2" color="text.secondary">Asignaciones actuales</Typography>
        {assignments.length
          ? <ul className="access-list">{assignments.map(assignment => {
            const scope = catalog.find(item => item.iglesia_id === assignment.iglesia_id && item.red_id === assignment.red_id)
            const label = assignment.casa_de_paz_id ? `${catalog.find(item => item.iglesia_id === assignment.iglesia_id)?.iglesia_nombre ?? 'Iglesia'} · Casa de Paz · ${houseLabel(assignment.casa_de_paz_id)}`
              : scope ? scopeLabel(scope) : 'Alcance no disponible'
            return <li key={assignment.id} className="assignment-row">
              <div>
                <span className="assignment-name">{label}</span>
                <small className="assignment-meta">Asignación activa</small>
              </div>
              <Button color="warning" size="small" disabled={busy} onClick={() => void changeAssignment(assignment)}>Revocar</Button>
            </li>
          })}</ul>
          : <div className="empty-inline">Esta cuenta no tiene asignaciones registradas.</div>}
      </div>
    </>}
    </Paper>
    <AccessDirectory client={client} catalog={catalog} revision={directoryRevision} onManage={targetEmail => {
      if (busy) return
      setEmail(targetEmail)
      document.getElementById('access-assignment-form')?.scrollIntoView({ block: 'center' })
      void find(targetEmail)
    }} />
  </>
}
