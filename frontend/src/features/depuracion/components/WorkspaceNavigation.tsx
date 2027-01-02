import type { AccessContext } from "../types/scope"

export const workspaceSections = {
  personas: { label: 'Personas', icon: 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2m18 0v-2a4 4 0 0 0-2-3.46 M9 3a4 4 0 1 0 0 8 4 4 0 0 0 0-8m7 0a4 4 0 0 1 0 8' },
  duplicados: { label: 'Duplicados', icon: 'M9 9h12v12H9zM15 5V3H3v12h2' },
  auditoria: { label: 'Auditoría', icon: 'M3 11a9 9 0 1 0 4-7.5L3 7m0-5v5h5m4 1v5l3 2' },
  accesos: { label: 'Accesos', icon: 'M6 10h12v11H6zM9 10V6a3 3 0 0 1 6 0v4m-3 4v3' },
}

export type Section = keyof typeof workspaceSections

export function cleanDbSections(access: AccessContext | null): Section[] {
  const sections: Section[] = access?.scopes.length ? ['personas', 'duplicados', 'auditoria'] : []
  if (access?.admin === true) sections.push('accesos')
  return sections
}

const symbols = {
  account: 'M4 21v-2a4 4 0 0 1 4-4h8a4 4 0 0 1 4 4v2M12 3a4 4 0 1 0 0 8 4 4 0 0 0 0-8',
  brand: 'M7 7h13v13H7zM16 4H4v12m6-2 2 2 4-5',
  search: 'm20 20-4.5-4.5M17 10.5a6.5 6.5 0 1 1-13 0 6.5 6.5 0 0 1 13 0Z',
  history: 'M3 11a9 9 0 1 1 2.4 6.1M3 5v6h6m3-4v5l3 2',
  edit: 'm14 5 5 5M4 20l1-5L16 4a2 2 0 0 1 3 0l1 1a2 2 0 0 1 0 3L9 19l-5 1Z',
  state: 'M3 12h5l2.5-6 3.5 12 2.5-6H21',
  archive: 'M5 8v12h14V8M4 4h16v4H4zm6 8h4',
  previous: 'm14 6-6 6 6 6',
  next: 'm10 6 6 6-6 6',
  compare: 'M3 5h7v14H3zm11 0h7v14h-7zM6 9h1m10 0h1M6 13h1m10 0h1',
  check: 'm5 12 4 4L19 6',
  eye: 'M2 12s3.6-6 10-6 10 6 10 6-3.6 6-10 6-10-6-10-6Zm13 0a3 3 0 1 0-6 0 3 3 0 0 0 6 0Z',
  eyeOff: 'm3 3 18 18M10.5 10.5a2.1 2.1 0 0 0 3 3M7 7.1C3.9 8.8 2 12 2 12s3.6 6 10 6c1.8 0 3.4-.5 4.7-1.1M10 6.2c.6-.1 1.3-.2 2-.2 6.4 0 10 6 10 6s-.8 1.4-2.5 2.8',
  logout: 'M10 3H4v18h6m5-14 5 5-5 5m-7-5h12',
}

export function WorkspaceIcon({ name }: { name: Section | keyof typeof symbols }) {
  const path = name in workspaceSections ? workspaceSections[name as Section].icon : symbols[name as keyof typeof symbols]
  return <svg aria-hidden="true" width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round"><path d={path} /></svg>
}

export function WorkspaceBrand() {
  return <span className="access-brand"><span className="workspace-mark"><WorkspaceIcon name="brand" /></span>CleanDB</span>
}

export function WorkspaceNavigation({ sections, current, onSelect }: {
  sections: Section[]
  current: Section | undefined
  onSelect: (section: Section) => void
}) {
  return <nav className="workspace-nav" aria-label="Secciones de CleanDB">
    {sections.map(section => <button key={section} type="button" aria-current={current === section ? 'page' : undefined}
      className="workspace-nav-item" onClick={() => onSelect(section)}>
      <span className="workspace-nav-icon"><WorkspaceIcon name={section} /></span><span>{workspaceSections[section].label}</span>
    </button>)}
  </nav>
}
