import type { ReactNode } from 'react'
import { CircularProgress, Typography } from '@mui/material'
import { WorkspaceIcon } from './WorkspaceNavigation'

export function WorkspaceLoading({ children, compact = false }: { children: ReactNode; compact?: boolean }) {
  return <div role="status" className={compact ? 'workspace-loading compact' : 'workspace-loading'}>
    <CircularProgress size={compact ? 18 : 25} thickness={4} aria-hidden="true" />
    <Typography variant="body2">{children}</Typography>
  </div>
}

export function WorkspaceEmpty({ children }: { children: ReactNode }) {
  return <div className="workspace-empty">
    <span className="workspace-empty-icon"><WorkspaceIcon name="search" /></span>
    <Typography variant="body2">{children}</Typography>
  </div>
}
