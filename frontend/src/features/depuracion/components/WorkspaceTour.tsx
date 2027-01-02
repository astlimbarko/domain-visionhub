import { useEffect, useId, useRef, useState } from 'react'
import { Button, Modal, Paper } from '@mui/material'
import type { SupabaseClient } from '@supabase/supabase-js'
import type { Section } from './WorkspaceNavigation'

type Step = { target: string; fallback?: string; title: string; message: string }
const contactoLider = {
  title: 'Consulta al líder de Casa de Paz',
  message: 'Pulsa el ícono de información de la ficha y elige WhatsApp del líder. Si hay un celular registrado, se abrirá un borrador con el nombre de la persona, quién la invitó si figura en la ficha y los datos que faltan. Puedes editarlo antes de enviarlo.',
}
const stepsBySection: Record<Exclude<Section,'auditoria'>, Step[]> = {
  personas: [
    { target: 'scope', title: 'Alcance de trabajo', message: 'Elige dónde vas a trabajar. El buscador solo muestra fichas de ese alcance.' },
    { target: 'people-search', title: 'Buscador de personas', message: 'Escribe un nombre o CI. Selecciona una sugerencia o pulsa Buscar para ver todas las coincidencias.' },
    { target: 'person-edit', fallback: 'people-directory', title: 'Editar y revisar una ficha', message: 'En cada fila puedes corregir datos, cambiar el estado SSVA y revisar el historial.' },
    { ...contactoLider, target: 'person-contact', fallback: 'people-directory' },
    { target: 'cleanup-batch', title: 'Cambios por lote', message: 'Marca varias fichas para cambiar su estado en una operación. Con acceso de iglesia también puedes dar de baja o comparar dos fichas.' },
  ],
  duplicados: [
    { target: 'match-search', title: 'Encuentra nombres similares', message: 'Las coincidencias se sugieren por nombre y CI. Usa el buscador para acotar los pares.' },
    { target: 'match-compare', fallback: 'duplicate-panel', title: 'Compara antes de unir', message: 'Verifica los datos y el estado de ambas fichas. Con acceso de iglesia puedes elegir la ficha que quieres conservar.' },
    { ...contactoLider, target: 'match-compare', fallback: 'duplicate-panel' },
  ],
  accesos: [
    { target: 'access-directory', title: 'Accesos asignados', message: 'Consulta quién tiene acceso a toda una iglesia, a una red o a una Casa de Paz, y qué asignaciones dejaron de estar vigentes.' },
    { target: 'access-search', title: 'Busca una cuenta existente', message: 'Escribe el correo completo de Vision Hub y pulsa Buscar cuenta.' },
    { target: 'access-assign', fallback: 'access-search', title: 'Asignar acceso', message: 'Cuando encuentres la cuenta, elige una iglesia y el nivel de acceso antes de guardar.' },
  ],
}

const pasosGrupo: Step[] = [
  { target: 'group-compare', title: 'Revisa las fichas', message: 'Compara el nombre, el CI y la fecha de nacimiento. Los nombres parecidos pueden pertenecer a personas distintas.' },
  { ...contactoLider, target: 'person-contact', fallback: 'group-compare' },
  { target: 'group-distinct-choice', title: 'Marca dos si son personas distintas', message: 'Marca solo las dos fichas que quieras distinguir. La tercera casilla se bloquea. Marcar las casillas todavía no guarda la decisión.' },
  { target: 'group-distinct-confirm', title: 'Confirma el par', message: 'Pulsa Confirmar personas distintas para guardar la decisión. Ambas fichas siguen activas.' },
]
const pasoRevisarUnion: Step = {
  target: 'group-merge-review', title: 'Revisa la unión', message: 'Si todas las fichas son de la misma persona, deja las casillas vacías y pulsa Revisar unión.',
}
const pasosUnion: Step[] = [
  { target: 'group-merge-destination', title: 'Elige qué ficha conservar', message: 'Marca la ficha que seguirá activa. Puedes volver a comparar para revisar los datos antes de decidir.' },
  { target: 'group-merge-consent', title: 'Confirma que es la misma persona', message: 'Marca la casilla solo cuando hayas comprobado que todas las fichas corresponden a la misma persona.' },
  { target: 'group-merge-confirm', title: 'Guarda la unión', message: 'Pulsa Confirmar unión cuando estés listo. Se conservará la ficha elegida y se reunirán los historiales.' },
]
const pasosGrupoConUnion = [...pasosGrupo, pasoRevisarUnion]

function tourSeen(key: string) {
  try { return localStorage.getItem(key) === '1' } catch { return false }
}

type Highlight = { top: number; left: number; width: number; height: number }

type WorkspaceTourProps = { userId: string; disabled?: boolean } & (
  { client: SupabaseClient; section: Exclude<Section,'auditoria'>; contexto?: never }
  | { client?: never; section?: never; contexto: 'grupo' | 'union'; permiteUnir?: boolean }
)

export function WorkspaceTour(props: WorkspaceTourProps) {
  const { client, section, userId, disabled, contexto } = props
  const storageKey = 'cleandb-tour-v2:' + userId + ':' + (section ?? 'duplicados-' + contexto)
  const tituloId = useId()
  const [index, setIndex] = useState<number | null>(null)
  const visit = useRef<Promise<boolean> | null>(null)
  const [highlight, setHighlight] = useState<Highlight | null>(null)
  const titleRef = useRef<HTMLHeadingElement>(null)
  const cardRef = useRef<HTMLDivElement>(null)
  const steps = section ? stepsBySection[section]
    : contexto === 'union' ? pasosUnion
    : props.permiteUnir ? pasosGrupoConUnion : pasosGrupo
  const step = index === null || disabled ? undefined : steps[index]

  useEffect(() => {
    if (disabled) return
    let active = true
    visit.current ??= client && section
      ? Promise.resolve(client.rpc('cleandb_tour_first_visit', {
        p_section: section, p_already_seen: tourSeen(storageKey),
      })).then(({ data, error }) => !error && data === true, () => false)
      : Promise.resolve(!tourSeen(storageKey))
    void visit.current.then(show => {
      if (active && show) setIndex(0)
    })
    return () => { active = false }
  }, [client, disabled, section, storageKey])

  useEffect(() => {
    if (!step) return
    const workspace = contexto ? document.body : document.getElementById('workspace-content')
    let target: HTMLElement | null = null

    function update() {
      const bounds = target?.getBoundingClientRect()
      if (!bounds) { setHighlight(null); return }
      const left = Math.max(3, bounds.left - 4)
      const top = Math.max(3, bounds.top - 4)
      const width = Math.min(innerWidth - 3, bounds.right + 4) - left
      const height = Math.min(innerHeight - 3, bounds.bottom + 4) - top
      setHighlight(width > 0 && height > 0 ? { top, left, width, height } : null)
    }

    function findTarget() {
      if (!step) return
      const next = document.querySelector<HTMLElement>('[data-tour="' + step.target + '"]')
        ?? document.querySelector<HTMLElement>('[data-tour="' + step.fallback + '"]')
      if (target === next) return
      target = next
      target?.scrollIntoView({ block: 'center', inline: 'nearest', behavior: 'instant' })
      update()
    }

    setHighlight(null)
    findTarget()
    const observer = new MutationObserver(findTarget)
    if (workspace) observer.observe(workspace, { childList: true, subtree: true })
    const layout = new ResizeObserver(update)
    if (workspace) layout.observe(workspace)
    if (cardRef.current) layout.observe(cardRef.current)
    window.addEventListener('resize', update)
    window.addEventListener('scroll', update, { capture: true, passive: true })
    return () => {
      observer.disconnect()
      layout.disconnect()
      window.removeEventListener('resize', update)
      window.removeEventListener('scroll', update, true)
    }
  }, [step, contexto])

  useEffect(() => {
    if (step) titleRef.current?.focus({ preventScroll: true })
  }, [step])

  function finish() {
    try { localStorage.setItem(storageKey, '1') } catch { /* The tour still closes when storage is unavailable. */ }
    visit.current = Promise.resolve(false)
    setIndex(null)
  }

  const cardHeight = cardRef.current?.offsetHeight ?? 220
  const fitsBelow = highlight && highlight.top + highlight.height + cardHeight + 18 < window.innerHeight
  const fitsAbove = highlight && highlight.top > cardHeight + 18
  const top = fitsBelow ? highlight.top + highlight.height + 13 : fitsAbove ? highlight.top - cardHeight - 13 : undefined
  const stickToTop = highlight && highlight.top > window.innerHeight / 2

  return <Modal open={Boolean(step)} onClose={finish} hideBackdrop disableScrollLock>
      <div className="cleandb-workspace-tour-overlay" role="dialog" aria-modal="true" aria-labelledby={tituloId}>
        {step && <>
          {highlight && section !== 'duplicados' ? <div className="cleandb-workspace-tour-highlight" style={highlight} aria-hidden="true" /> :
            <div className="cleandb-workspace-tour-shade" aria-hidden="true" />}
          <Paper ref={cardRef} className="cleandb-workspace-tour-card" style={top !== undefined ? { top } : stickToTop ? { top: 12 } : { bottom: 12 }}>
            <div className="cleandb-workspace-tour-step">Paso {(index ?? 0) + 1} de {steps.length}</div>
            <h2 id={tituloId} tabIndex={-1} ref={titleRef}>{step.title}</h2>
            <p>{step.message}</p>
            <div className="cleandb-workspace-tour-actions">
              <Button onClick={finish}>Omitir</Button>
              {index !== null && index > 0 && <Button onClick={() => setIndex(index - 1)}>Atrás</Button>}
              <Button variant="contained" onClick={() => index === steps.length - 1 ? finish() : setIndex((index ?? 0) + 1)}>
                {index === steps.length - 1 ? 'Finalizar' : 'Siguiente'}
              </Button>
            </div>
          </Paper>
        </>}
      </div>
    </Modal>
}
