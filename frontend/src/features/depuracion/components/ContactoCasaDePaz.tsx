import { isPlaceholderCi } from '../ficha'
import { useId, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import type { SupabaseClient } from '@supabase/supabase-js'
import { Alert, Button, Dialog, DialogActions, DialogContent, DialogTitle, IconButton, Tooltip, Typography } from '@mui/material'
import { Info, MessageCircle, X } from 'lucide-react'
import { WorkspaceLoading } from './WorkspaceFeedback'

const origenVinculo = {
  historial: 'Historial de Casa de Paz',
  vinculo_vigente: 'Vínculo vigente sin marcar como principal',
  enlace: 'Registro de ingreso por enlace',
}

type Contacto = {
  origen_vinculo?: keyof typeof origenVinculo | null
  tiene_casa: boolean
  registro_afirmacion?: boolean
  registro_evangelismo?: boolean
  red_evangelismo?: string | null
  es_lider_propio?: boolean
  telefono_persona?: string | null
  casa_de_paz: string | null
  red: string | null
  lider: string | null
  telefono: string | null
  invitador: string | null
  telefono_invitador?: string | null
  red_invitador?: string | null
}

function numeroWhatsApp(telefono: string) {
  const digitos = telefono.replace(/\D/g, '')
  const numero = /^[67]\d{7}$/.test(digitos) ? '591' + digitos : digitos.replace(/^00/, '')
  return /^[1-9]\d{8,14}$/.test(numero) ? numero : null
}

function WhatsAppContacto({ telefono, mensaje, label, destacado = false }: {
  telefono: string | null | undefined
  mensaje: string
  label: string
  destacado?: boolean
}) {
  const numero = telefono ? numeroWhatsApp(telefono) : null
  if (!numero) return null

  return <Button component="a" size={destacado ? 'medium' : 'small'}
    variant={destacado ? 'contained' : 'outlined'} startIcon={<MessageCircle size={18} />}
    href={`https://wa.me/${numero}?text=${encodeURIComponent(mensaje)}`} target="_blank" rel="noopener noreferrer"
    sx={{ minHeight: 44, maxWidth: '100%', textAlign: 'start', textTransform: 'none' }}>
    {label}
  </Button>
}

type Props = {
  client: SupabaseClient
  scope: string
  person: { id: string; name: string; ci: string | null; birth: string | null; email: string | null }
  disabled?: boolean
  onEdit?: () => void
}

export function ContactoCasaDePaz(props: Props) {
  const { person, disabled } = props
  const [open, setOpen] = useState(false)
  return <>
    <Tooltip title="Ver contactos y abrir la membresía">
      <span>
        <IconButton data-tour="person-contact" type="button" size="small" color="primary" disabled={disabled}
          aria-label={`Información de Casa de Paz de ${person.name}`} onClick={() => setOpen(true)}>
          <Info size={19} />
        </IconButton>
      </span>
    </Tooltip>
    {open && <ContactoDialog {...props} close={() => setOpen(false)} />}
  </>
}

function ContactoDialog({ client, scope, person, close, onEdit }: Props & { close: () => void }) {
  const titleId = useId()
  const { data, isPending, isError, refetch } = useQuery({
    queryKey: ['depuracion', 'contacto-casa', scope, person.id],
    gcTime: 0,
    retry: false,
    queryFn: async () => {
      const { data, error } = await client.rpc('cleandb_contacto_lider_casa', { p_scope: scope, p_person: person.id })
      if (error) throw error
      return data as Contacto | null
    },
  })
  const telefonoLider = data?.tiene_casa && !data.es_lider_propio && data.lider ? data.telefono : null
  const invitador = data?.invitador?.trim()
  const faltantes = [
    (!person.ci?.trim() || isPlaceholderCi(person.ci)) && 'cédula de identidad (CI)',
    !person.birth?.trim() && 'fecha de nacimiento',
    !person.email?.trim() && 'correo electrónico',
  ].filter(Boolean)
  const mensaje = [
    `Bendiciones. Estoy revisando la ficha de ${person.name}.`,
    invitador && `En la ficha figura que ${invitador} invitó a esta persona.`,
    faltantes.length
      ? `Me faltan estos datos: ${faltantes.join(', ')}. ¿Podrías ayudarme a confirmarlos?`
      : '¿Podrías ayudarme a corroborar sus datos?',
    'Gracias.',
  ].filter(Boolean).join(' ')
  const mensajePersona = [
    `Bendiciones, ${person.name}. Estoy revisando tu ficha de Casa de Paz.`,
    faltantes.length
      ? `¿Podrías ayudarme a completar estos datos: ${faltantes.join(', ')}?`
      : '¿Podrías ayudarme a corroborar tus datos?',
    'Gracias.',
  ].join(' ')
  const mensajeInvitador = [
    invitador ? `Bendiciones, ${invitador}.` : 'Bendiciones.',
    `Estoy revisando la ficha de ${person.name}, a quien invitaste a Casa de Paz.`,
    faltantes.length
      ? `¿Podrías ayudarme a corroborar estos datos de su ficha: ${faltantes.join(', ')}?`
      : '¿Podrías ayudarme a corroborar sus datos?',
    'Gracias.',
  ].join(' ')

  return <Dialog className="cleandb-contact-dialog" open fullWidth maxWidth="xs" aria-labelledby={titleId} onClose={close}>
      <DialogTitle id={titleId + "-header"} sx={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 1.5 }}>
        <span id={titleId}>Contacto de Casa de Paz</span>
        <IconButton type="button" aria-label="Cerrar contacto" edge="end" onClick={close}><X size={20} /></IconButton>
      </DialogTitle>
      <DialogContent dividers>
        <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>{person.name}</Typography>
        {isPending && <WorkspaceLoading compact>Consultando contacto…</WorkspaceLoading>}
        {isError && <Alert severity="error" action={<Button type="button" onClick={() => void refetch()}>Reintentar</Button>}>
          No se pudo consultar el contacto de esta ficha.
        </Alert>}
        {!isPending && !isError && !data && <Alert severity="info">La ficha no está disponible en el alcance seleccionado.</Alert>}
        {data && !data.tiene_casa && !data.origen_vinculo && <Alert severity="info" sx={{ mb: 2 }}>
          Sin asignación visible de Casa de Paz o red en este alcance.
        </Alert>}
        {data?.origen_vinculo && <Alert severity="info" sx={{ mb: 2 }}>Sin Casa de Paz principal vigente. Se muestra el último vínculo visible.</Alert>}
        {data && <dl className="cleandb-contact-details">
          {data.casa_de_paz && <><dt>{data.origen_vinculo ? 'Última Casa de Paz' : 'Casa de Paz'}</dt><dd>{data.casa_de_paz}</dd></>}
          {data.red && <><dt>{data.origen_vinculo ? 'Red del vínculo' : 'Red'}</dt><dd>{data.red}</dd></>}
          {data.origen_vinculo && <><dt>Origen del vínculo</dt><dd>{origenVinculo[data.origen_vinculo]}</dd></>}
          {data.tiene_casa && !data.es_lider_propio && <>
            <dt>Líder</dt><dd>{data.lider ?? 'Líder sin asignar'}</dd>
            <dt>Celular del líder</dt><dd>{data.telefono ?? 'Sin número registrado'}</dd>
          </>}
          {data.es_lider_propio && <>
            <dt>Celular de la persona</dt>
            <dd>
              <div>{data.telefono_persona ?? 'Sin número registrado'}</div>
              <WhatsAppContacto telefono={data.telefono_persona} mensaje={mensajePersona} label="WhatsApp de la persona" />
            </dd>
          </>}
          <dt>Invitó</dt><dd>{data.invitador ?? 'Sin invitador registrado'}</dd>
          {(!data.tiene_casa || data.es_lider_propio) && data.invitador && <><dt>Celular de quien invitó</dt>
            <dd>
              <div>{data.telefono_invitador ?? 'Sin celular disponible'}</div>
              <WhatsAppContacto telefono={data.telefono_invitador} mensaje={mensajeInvitador} label="WhatsApp de quien invitó" />
            </dd></>}
          {(!data.tiene_casa || data.es_lider_propio) && data.red_invitador && <><dt>Red de quien invitó</dt><dd>{data.red_invitador}</dd></>}
        </dl>}
        {data && !data.tiene_casa && (data.registro_afirmacion || data.registro_evangelismo) && <Alert severity="info" sx={{ mt: 2 }}>
          <strong>Registros de origen</strong>
          {data.registro_afirmacion && <div>Afirmación</div>}
          {data.registro_evangelismo && <div>Evangelismo{data.red_evangelismo ? ` · Red registrada: ${data.red_evangelismo}` : ''}</div>}
          <div>Estos registros no indican una asignación vigente.</div>
        </Alert>}
      </DialogContent>
      <DialogActions>
        {onEdit && data && <Button type="button" onClick={() => { close(); onEdit() }}>Ver y editar membresía</Button>}
        <Button type="button" onClick={close}>Cerrar</Button>
        <WhatsAppContacto telefono={telefonoLider} mensaje={mensaje} label="WhatsApp del líder" destacado />
      </DialogActions>
  </Dialog>
}
