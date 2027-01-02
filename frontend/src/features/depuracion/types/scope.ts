export type Scope = {
  iglesia_id: string
  iglesia_nombre: string
  red_id: string | null
  red_nombre: string | null
  casa_de_paz_id?: string | null
  casa_de_paz_nombre?: string | null
}

export type AccessContext = { admin: boolean; superadmin?: boolean; scopes: (Scope & { id: string })[] }
export type Account = { usuario_id: string; email: string }
export type Assignment = { id: string; iglesia_id: string; red_id: string | null; casa_de_paz_id?: string | null }

export function scopeLabel(scope: Scope) {
  const church = scope.iglesia_nombre?.trim() || 'Iglesia'
  if (scope.casa_de_paz_id) return `${church} · ${scope.casa_de_paz_nombre || 'Casa de Paz'}`
  const red = scope.red_nombre?.trim()
  return scope.red_id ? `${church} / ${red || 'Red'}` : `${church} · Toda la iglesia`
}
