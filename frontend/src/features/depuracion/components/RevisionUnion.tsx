import { Alert, MenuItem, Stack, TextField, Typography } from '@mui/material'

type Option = { ficha: string; nombre: string; valor: string | number | boolean }
type Field = { campo: string; opciones: Option[]; conflicto: boolean; valor: Option['valor'] | null }
export type VistaUnion = {
  campos: Field[]
  bloqueos: string[]
  membresia_completa: boolean
  faltantes: string[]
  token: string
}

const labels: Record<string,string> = {
  primer_nombre: 'Primer nombre', segundo_nombre: 'Segundo nombre', primer_apellido: 'Primer apellido',
  segundo_apellido: 'Segundo apellido', sexo: 'Sexo', ci: 'CI', fecha_nacimiento: 'Fecha de nacimiento',
  correo: 'Correo', apellido_casada: 'Apellido de casada', nacimiento_ciudad: 'Lugar de nacimiento',
  estado_civil: 'Estado civil', grado_instruccion: 'Grado de instrucción', ocupacion: 'Ocupación',
  bautizado: 'Bautismo', bautizado_en_nuestra_iglesia: 'Bautismo en nuestra iglesia',
  fecha_bautizo: 'Fecha de bautismo', bautismo_anio: 'Año de bautismo', bautismo_mes: 'Mes de bautismo',
  bautismo_dia: 'Día de bautismo', bautismo_precision_fecha: 'Precisión de la fecha de bautismo',
  fecha_retiro: 'Fecha de retiro', discipulado_nivel: 'Nivel de discipulado', estado: 'Estado SSVA',
}

function display(value: Field['valor']) {
  if (value === true) return 'Sí'
  if (value === false) return 'No'
  return value === null ? 'Por decidir' : String(value)
}

const vinculos: Record<string,string> = {
  casa_de_paz_cargo: 'un cargo de Casa de Paz',
  red_cargo: 'un cargo de red',
  departamento_cargo: 'un cargo de departamento',
  direccion_asignacion: 'una dirección',
  telefono_asignacion: 'un teléfono',
  persona_llegada: 'un registro de llegada',
  referencia_familiar: 'un vínculo familiar',
  persona_detalle: 'los datos de membresía',
}

export function explicarErrorUnion(message: string) {
  const match = message.match(/(?:vínculo protegido |requiere revisión \()(?:public\.)?["']?([a-z_]+)["']?/i)
  if (match && vinculos[match[1]]) {
    return `Las fichas tienen un conflicto en ${vinculos[match[1]]}. Revisa ese dato en ambas fichas antes de volver a unirlas.`
  }
  return message
}

export function RevisionUnion({ preview, choices, choose, busy }: {
  preview: VistaUnion
  choices: Record<string, string>
  choose: (field: string, id: string) => void
  busy: boolean
}) {
  const pendientes = preview.campos.filter(field => field.conflicto && field.valor === null)
  const camposPendientes = pendientes.map(field => labels[field.campo] ?? field.campo)
  return <Stack gap={1.5} component="section" aria-label="Ficha resultante">
    <Typography variant="subtitle1" fontWeight={700}>Ficha resultante</Typography>
    {preview.bloqueos.map(message => <Alert severity="error" key={message}>{message}</Alert>)}
    <Typography variant="body2">
      Se completan los datos faltantes automáticamente. Confirma qué valor conservar si hay diferencias.
    </Typography>
    {pendientes.length > 0 && <Alert severity="warning">
      <strong>Elige qué dato conservar en:</strong> {camposPendientes.join(', ')}.
    </Alert>}
    <div className="cleanup-edit-grid">
      {preview.campos.map(field => field.conflicto
        ? <TextField key={field.campo} select label={labels[field.campo] ?? field.campo}
            size="small" value={choices[field.campo] ?? ''} disabled={busy}
            required error={field.valor === null} helperText={field.valor === null ? 'Selecciona un valor para continuar.' : undefined}
            onChange={event => choose(field.campo,event.target.value)}>
            <MenuItem value="" disabled>Elige el valor</MenuItem>
            {field.opciones.map(option => <MenuItem key={option.ficha} value={option.ficha} sx={{ whiteSpace: 'normal' }}>
              {display(option.valor)} · {option.nombre} · {option.ficha.slice(-8)}
            </MenuItem>)}
          </TextField>
        : <Typography key={field.campo} variant="body2" sx={{ overflowWrap: 'anywhere' }}>
            <strong>{labels[field.campo] ?? field.campo}</strong><br />
            {display(field.valor)}
          </Typography>)}
    </div>
    <Typography variant="body2">
      <strong>Membresía:</strong> {preview.membresia_completa ? 'Completa' : 'Sin completar'}
    </Typography>
    {preview.faltantes.length > 0 && <Typography variant="body2" color="text.secondary">
      Pendiente para completar: {preview.faltantes.join(' · ')}
    </Typography>}
  </Stack>
}
