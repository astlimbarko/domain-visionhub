import '../styles/cleandb-content.css'
import type { ReactNode } from 'react'
import type { SupabaseClient } from '@supabase/supabase-js'
import { Alert, Button, MenuItem, Paper, TextField, Typography } from '@mui/material'
import { AuditoriaFichas } from './AuditoriaFichas'
import { AccessAdministration } from './AccessAdministration'
import { CleanupWorkspace } from './CleanupWorkspace'
import { WorkspaceLoading } from './WorkspaceFeedback'
import { WorkspaceIcon, workspaceSections } from './WorkspaceNavigation'
import type { Section } from './WorkspaceNavigation'
import { WorkspaceTour } from './WorkspaceTour'
import { scopeLabel } from '../types/scope'
import type { AccessContext } from '../types/scope'

type ActiveScope = AccessContext['scopes'][number] | undefined

export function CleanDbScope({ scopes, activeScope, onSelect }: {
  scopes: AccessContext['scopes']
  activeScope: ActiveScope
  onSelect: (id: string) => void
}) {
  if (!activeScope) return null
  return <TextField className="workspace-scope" data-tour="scope" label="Alcance" select size="small" value={activeScope.id}
    onChange={event => onSelect(event.target.value)}>
    {scopes.map(scope => <MenuItem key={scope.id} value={scope.id} sx={{ whiteSpace: 'normal', overflowWrap: 'anywhere' }}>{scopeLabel(scope)}</MenuItem>)}
  </TextField>
}

export function CleanDbContent({ client, userId, access, error, reload, activeScope, section, correoInicial, selectorAlcance, tourDisabled = false }: {
  client: SupabaseClient
  userId: string
  access: AccessContext | null
  error: string
  reload: () => void
  activeScope: ActiveScope
  section?: Section
  correoInicial?: string
  selectorAlcance?: ReactNode
  tourDisabled?: boolean
}) {
  return <>
    {error && <Alert severity="error" action={<Button color="inherit" onClick={() => reload()}>Reintentar</Button>}>{error}</Alert>}
    {!access && !error && <WorkspaceLoading>Consultando permisos…</WorkspaceLoading>}
    {section && <header className="workspace-overview">
      <div className="workspace-page-title">
        <span className="workspace-section-icon"><WorkspaceIcon name={section} /></span>
        <h1>{workspaceSections[section].label}</h1>
      </div>
      {selectorAlcance}
    </header>}
    {section && section !== 'auditoria' && <WorkspaceTour key={section} client={client} section={section} userId={userId}
      disabled={tourDisabled} />}
    {access && !section && <Paper variant="outlined" className="access-panel">
      <Typography component="h1" variant="h5">Sin asignación operativa</Typography>
      <Typography color="text.secondary">Solicita a un administrador acceso a una iglesia o red para empezar a trabajar.</Typography>
    </Paper>}
    {activeScope && (section === 'personas' || section === 'duplicados') && <CleanupWorkspace key={activeScope.id + section} client={client} userId={userId} scope={activeScope} section={section} />}
    {section === 'auditoria' && activeScope && <AuditoriaFichas key={activeScope.id} client={client} scope={activeScope.id} church={!activeScope.red_id && !activeScope.casa_de_paz_id} />}
    {section === 'accesos' && access?.admin === true && <AccessAdministration key={correoInicial} initialEmail={correoInicial} canDelegate={access.superadmin === true} client={client} onChange={() => reload()} />}
  </>
}
