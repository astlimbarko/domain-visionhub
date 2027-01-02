import { useRef, useState } from 'react';
import { useForm, type FieldErrors } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { z } from 'zod';
import { toast } from 'sonner';
import { Globe } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Checkbox } from '@/components/ui/checkbox';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from '@/components/ui/dialog';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { CAMPO_ESTILO } from '@/lib/estilos';
import { cn } from '@/lib/utils';
import { normalizarNombre } from '@/utils/normalizarNombre';
import {
  cargoRangoRespondido,
  discipuladosRespondido,
  seminarioUniversidadRespondido,
  SeccionCargoRangoMembresia,
  SeccionConyugeMembresia,
  SeccionDiscipuladosMembresia,
  SeccionFamiliaMembresia,
  SeccionMentorBautismoMembresia,
  SeccionMinisteriosMembresia,
  SeccionSeminarioUniversidadMembresia,
} from '@/components/shared/CamposMembresiaExtendidaFields';
import { FormularioPaginado, type FormularioPaginadoHandle } from '@/components/shared/FormularioPaginado';
import { obtenerPersonaActual } from '@/services/auth.service';
import { useCompletarMembresiaGeneral, useGuardarPasoMembresiaGeneral, useTiposDiscipulado } from '@/hooks/useMembresiaExtendida';
import { useMinisterios } from '@/hooks/useMinisterios';
import { aceptarInvitacionLider, notificarMembresiaCompletada } from '@/services/membresia-extendida.service';
import { useAuthStore } from '@/store/auth.store';
import { DATOS_MEMBRESIA_EXTENDIDA_VACIO, type DatosMembresiaExtendida, type MembresiaIncompleta } from '@/types/membresia-extendida.types';
import type { RolInvitable } from '@/types/invitacion-lider.types';
import { PAISES_TELEFONO } from '@/utils/paises-telefono';

const GRADOS_INSTRUCCION = [
  'SIN_INSTRUCCION',
  'PRIMARIA_INCOMPLETA',
  'PRIMARIA_COMPLETA',
  'SECUNDARIA_INCOMPLETA',
  'SECUNDARIA_COMPLETA',
  'TECNICO_MEDIO',
  'TECNICO_SUPERIOR',
  'LICENCIATURA_INGENIERIA',
  'DIPLOMADO',
  'MAESTRIA',
  'DOCTORADO',
] as const;

// KAN-230/233: ver el mismo comentario en FormularioMembresiaPublico.tsx --
// "No aplica" exime ocupación/grado de instrucción de la validación aunque
// la iglesia los pida obligatorios (ninguno de los dos se exige a nivel de
// base de datos, a diferencia de ci/fecha_nacimiento).
function construirEsquema(obligatorios: MembresiaIncompleta['campos_obligatorios']) {
  return z
    .object({
      primer_nombre: z.string().trim().min(1),
      segundo_nombre: z.string().trim().optional(),
      primer_apellido: z.string().trim().min(1),
      segundo_apellido: z.string().trim().optional(),
      sexo: z.enum(['M', 'F']),
      fecha_nacimiento: obligatorios.fecha_nacimiento ? z.string().min(1) : z.string().optional(),
      ci: obligatorios.ci ? z.string().trim().min(1) : z.string().trim().optional(),
      telefono_pais: z.string().optional(),
      telefono_numero: z.string().trim().regex(/^\d*$/, 'Solo números').optional(),
      telefono_no_aplica: z.boolean().optional(),
      estado_civil: obligatorios.estado_civil
        ? z.enum(['SOLTERO', 'CASADO', 'VIUDO', 'DIVORCIADO', 'CONCUBINATO'])
        : z.enum(['SOLTERO', 'CASADO', 'VIUDO', 'DIVORCIADO', 'CONCUBINATO']).optional(),
      ocupacion: z.string().trim().optional(),
      ocupacion_no_aplica: z.boolean().optional(),
      grado_instruccion: z.string().optional(),
      grado_instruccion_no_aplica: z.boolean().optional(),
    })
    .superRefine((val, ctx) => {
      if (obligatorios.ocupacion && !val.ocupacion_no_aplica && !val.ocupacion?.trim()) {
        ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['ocupacion'], message: 'Requerido' });
      }
      if (obligatorios.grado_instruccion && !val.grado_instruccion_no_aplica && !val.grado_instruccion) {
        ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['grado_instruccion'], message: 'Requerido' });
      }
      if (obligatorios.telefono && !val.telefono_no_aplica && !val.telefono_numero?.trim()) {
        ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['telefono_numero'], message: 'Requerido' });
      }
    });
}

// KAN-252 (fix bug real): antes de esto, un campo invalido de una pagina ya
// pasada (ej. CI/fecha_nacimiento en un borrador viejo de cuando todavia no
// eran obligatorios) hacia que handleSubmit fallara en silencio en la
// ultima pagina -- sin toast, sin ningun error visible (los errores de esos
// campos quedan en una pagina que ya no se esta mostrando). Este mapa
// permite avisar CUAL campo/pagina falta y volver ahi automaticamente.
const PAGINA_POR_CAMPO: Record<string, { indice: number; etiqueta: string; pagina: string }> = {
  primer_nombre: { indice: 0, etiqueta: 'Primer nombre', pagina: 'Tu nombre' },
  segundo_nombre: { indice: 0, etiqueta: 'Segundo nombre', pagina: 'Tu nombre' },
  segundo_apellido: { indice: 0, etiqueta: 'Segundo apellido', pagina: 'Tu nombre' },
  primer_apellido: { indice: 0, etiqueta: 'Primer apellido', pagina: 'Tu nombre' },
  sexo: { indice: 0, etiqueta: 'Sexo', pagina: 'Tu nombre' },
  fecha_nacimiento: { indice: 1, etiqueta: 'Fecha de nacimiento', pagina: 'Datos personales' },
  ci: { indice: 1, etiqueta: 'CI', pagina: 'Datos personales' },
  telefono_pais: { indice: 1, etiqueta: 'País del teléfono', pagina: 'Datos personales' },
  telefono_no_aplica: { indice: 1, etiqueta: 'Teléfono', pagina: 'Datos personales' },
  telefono_numero: { indice: 1, etiqueta: 'Teléfono', pagina: 'Datos personales' },
  estado_civil: { indice: 2, etiqueta: 'Estado civil', pagina: 'Datos generales' },
  ocupacion: { indice: 2, etiqueta: 'Ocupación', pagina: 'Datos generales' },
  ocupacion_no_aplica: { indice: 2, etiqueta: 'Ocupación', pagina: 'Datos generales' },
  grado_instruccion_no_aplica: { indice: 2, etiqueta: 'Grado de instrucción', pagina: 'Datos generales' },
  grado_instruccion: { indice: 2, etiqueta: 'Grado de instrucción', pagina: 'Datos generales' },
};

// KAN-252 (fix bug real): `datos_guardados` es UN SOLO blob plano que mezcla
// identidad/censo (primer_nombre, ci, fecha_nacimiento, estado_civil...) con
// los campos "ampliados" (discipulados, ministerios, cargo, familia...).
// `extendido` solo debe conocer estos últimos -- si se sembrara con el blob
// completo (como se hacía antes), cargaba también una COPIA VIEJA de ci/
// fecha_nacimiento (la que había al abrir el formulario), y como las páginas
// "Familia"/"Ministerios" mandan el objeto `extendido` COMPLETO al guardado
// progresivo, esa copia vieja terminaba pisando en la base de datos el CI y
// la fecha de nacimiento recién tipeados en la página 2 -- un bug real,
// encontrado probando el asistente hasta el final con datos reales.
const CAMPOS_EXTENDIDOS = [
  'discipulados', 'discipulados_ninguno',
  'seminario', 'seminario_anio', 'seminario_mes', 'seminario_dia', 'seminario_precision_fecha',
  'universidad', 'universidad_anio', 'universidad_mes', 'universidad_dia', 'universidad_precision_fecha',
  'seminario_universidad_ninguna',
  'mentor', 'mentor_nombre_txt', 'mentor_es_miembro',
  'bautizado', 'bautizado_en_nuestra_iglesia', 'bautismo_anio', 'bautismo_mes', 'bautismo_dia', 'bautismo_precision_fecha',
  'familiares', 'ministerios',
  'efesio_tipo', 'cargo_ministro', 'cargo_anciano', 'cargo_diacono', 'cargo_mentor', 'cargo_sub_mentor',
  'cargo_lider_cdp', 'cargo_sublider_cdp', 'cargo_lider_ministerio', 'rango_miembro', 'rango_miembro_ninguno',
] as const satisfies readonly (keyof DatosMembresiaExtendida)[];

function extraerExtendido(datos: Record<string, unknown> | undefined): DatosMembresiaExtendida {
  if (!datos) return DATOS_MEMBRESIA_EXTENDIDA_VACIO;
  const resultado: Record<string, unknown> = {};
  for (const campo of CAMPOS_EXTENDIDOS) {
    if (campo in datos) resultado[campo] = datos[campo];
  }
  return resultado as DatosMembresiaExtendida;
}

const NOMBRE_ROL: Record<RolInvitable, string> = {
  LIDER_RED: 'Líder de Red',
  LIDER_CDP: 'Líder de Casa de Paz',
  SUBLIDER_CDP: 'Sublíder de Casa de Paz',
};

function esRolInvitable(rol: string | null): rol is RolInvitable {
  return rol === 'LIDER_RED' || rol === 'LIDER_CDP' || rol === 'SUBLIDER_CDP';
}

interface Props {
  invitacion: MembresiaIncompleta;
}

export function MembresiaObligatoria({ invitacion }: Props) {
  // KAN-126: invitacion.id !== null significa que vino de invitacion_lider
  // (caso invitación real). invitacion.id === null es el caso general
  // (usuario_rol vigente sin Persona, Q-8) -- ese ya tiene Persona+cargo
  // resueltos desde el arranque.
  //
  // KAN-252 (seguimiento): para la invitación real, la Persona y el cargo ya
  // no se crean recién al TERMINAR el formulario -- se crean apenas se
  // completa la página 1 ("Tu nombre"), vía fn_aceptar_invitacion_lider. Acá
  // adentro eso se seguía con `personaCreada`: arranca en true para el caso
  // general (ya existe desde antes) y en false para la invitación real hasta
  // que la página 1 se envía con éxito -- de ahí en más se comporta exacto
  // igual que el caso general (guardado progresivo, Saltar real, envío final
  // vía fn_completar_membresia_general). Antes de ese punto no hay Persona
  // ni cargo creados todavía (el trigger que valida Persona exige nombre/
  // apellido/sexo reales), así que no hay panel posible detrás y solo queda
  // "Salir sin completar" (cierra sesión).
  const [personaCreada, setPersonaCreada] = useState(invitacion.id === null);
  const formularioRef = useRef<FormularioPaginadoHandle>(null);

  const completarMembresiaLocal = useAuthStore((s) => s.completarMembresiaLocal);
  const saltarMembresiaLocal = useAuthStore((s) => s.saltarMembresiaLocal);
  const nombreCompleto = useAuthStore((s) => s.nombreCompleto);
  const correo = useAuthStore((s) => s.correo);
  // KAN-192: el modal saluda por nombre; si todavía no llenó su nombre
  // (persona recién creada, sin membresía completada) usa el correo con el
  // que inició sesión en su lugar.
  const nombreOCorreo = nombreCompleto?.trim() || correo || null;
  const esquema = construirEsquema(invitacion.campos_obligatorios);
  type FormValues = z.infer<typeof esquema>;

  const datosGuardados = invitacion.datos_guardados ?? undefined;
  // Las fichas existentes pueden traer campos sin declarar como null desde Supabase.
  // React Hook Form y el esquema representan esos campos como ausentes.
  const valoresIniciales = Object.fromEntries(
    Object.entries(datosGuardados ?? {}).filter(([, valor]) => valor !== null)
  ) as Partial<FormValues>;

  const {
    register,
    handleSubmit,
    watch,
    setValue,
    getValues,
    trigger,
    formState: { errors, isSubmitting },
  } = useForm<FormValues>({
    resolver: zodResolver(esquema),
    defaultValues: valoresIniciales,
  });

  const [extendido, setExtendido] = useState<DatosMembresiaExtendida>(() =>
    extraerExtendido(datosGuardados as Record<string, unknown> | undefined)
  );

  // KAN-231: prefetch en cuanto se abre el modal, no recién al llegar al
  // paso de Discipulados -- el catálogo tarda lo mismo, pero así el viaje
  // de red ya terminó (o va bien encaminado) mientras la persona llena los
  // primeros pasos, en vez de sentirse "lento" recién al llegar ahí.
  useTiposDiscipulado();

  // KAN-252: iglesia_id ahora viaja en ambos casos (invitación real y
  // general) -- ver fn_mi_invitacion_pendiente/fn_mi_membresia_incompleta.
  const { data: ministerios = [] } = useMinisterios(invitacion.iglesia_id);

  const mutacionGeneral = useCompletarMembresiaGeneral();
  const guardarPaso = useGuardarPasoMembresiaGeneral();

  // KAN-179: guardado progresivo -- se llama al hacer clic en "Siguiente" de
  // cada página, solo una vez que la Persona ya existe (personaCreada).
  // Si falla (ej. corte de red), avisa y NO deja avanzar -- mejor que perder
  // en silencio lo que se tipeó.
  async function guardarPasoSiCorresponde(paso: number, datos: DatosMembresiaExtendida | Record<string, unknown>) {
    if (!personaCreada) return true;
    try {
      await guardarPaso.mutateAsync({ paso, datos: datos as Record<string, unknown> });
      return true;
    } catch {
      toast.error('No se pudo guardar esta página, revisá tu conexión e intentá de nuevo');
      return false;
    }
  }

  async function onSubmit(valores: FormValues) {
    const datos = {
      // KAN-252 (fix bug real): `extendido` arranca sembrado con los MISMOS
      // datos guardados (`datosGuardados`) que a veces incluyen, de arrastre,
      // claves de identidad/censo (ci, fecha_nacimiento, estado_civil, etc.)
      // -- si este spread fuera lo ÚLTIMO, esos valores viejos (de cuando se
      // abrió el formulario) pisaban silenciosamente lo recién tipeado en
      // esta sesión. Por eso `...extendido` va PRIMERO: solo aporta los
      // campos ampliados reales (discipulados, ministerios, familiares,
      // cargo/rango, mentor/bautismo) y todo lo de abajo, que sí viene fresco
      // de react-hook-form, tiene la última palabra.
      ...extendido,
      primer_nombre: valores.primer_nombre,
      segundo_nombre: valores.segundo_nombre || undefined,
      primer_apellido: valores.primer_apellido,
      segundo_apellido: valores.segundo_apellido || undefined,
      sexo: valores.sexo,
      fecha_nacimiento: valores.fecha_nacimiento || undefined,
      ci: valores.ci || undefined,
      // KAN-252: '' (no undefined) cuando no hay número -- así la clave
      // 'telefono' sobrevive el JSON.stringify y el backend puede distinguir
      // "esta página se mostró y se dejó vacía/marcó No tiene" (este wizard)
      // de "el frontend viejo ni siquiera manda esta clave" (sin este campo
      // todavía) -- de eso depende que telefono_declarado no se marque en
      // falso para quien complete su membresía con el sitio viejo.
      telefono: valores.telefono_no_aplica || !valores.telefono_numero?.trim()
        ? ''
        : `${valores.telefono_pais || '+591'}${valores.telefono_numero.trim()}`,
      estado_civil: valores.estado_civil || undefined,
      ocupacion: valores.ocupacion_no_aplica ? undefined : valores.ocupacion || undefined,
      grado_instruccion: valores.grado_instruccion_no_aplica ? undefined : valores.grado_instruccion || undefined,
    };

    try {
      await mutacionGeneral.mutateAsync(datos);
      const persona = await obtenerPersonaActual();
      completarMembresiaLocal(persona?.id ?? '', persona?.nombre_completo ?? '');
      if (persona?.id) void notificarMembresiaCompletada(persona.id);
      toast.success('Membresía completada');
    } catch (e) {
      const error = e as { message?: string } | null;
      const mensaje = typeof error?.message === 'string' ? error.message : '';
      if (mensaje.includes('uq_persona_ci') || mensaje.includes('duplicate key')) {
        toast.error('Ya existe una persona con ese CI');
      } else if (mensaje.includes('MEMBRESIA_REQUIERE_BAUTISMO')) {
        toast.error('Para completar la membresía, registra el bautismo en «Mentor y Bautismo» si corresponde.');
        formularioRef.current?.irA(5);
      } else {
        toast.error('No se pudo completar la membresía');
      }
    }
  }

  // KAN-252 (fix bug real): se ejecuta cuando handleSubmit rechaza el envio
  // final -- antes esto no existia y el clic en "Completar membresía" no
  // hacia nada visible. Avisa que campo(s) faltan y en que pagina, y vuelve
  // ahi automaticamente (la pagina anterior no se revalida sola al volver a
  // pasar por ella, asi que el usuario ve el campo vacio y lo puede llenar).
  function onSubmitInvalido(errores: FieldErrors<FormValues>) {
    const faltantes = Object.keys(errores)
      .map((clave) => PAGINA_POR_CAMPO[clave])
      .filter((campo): campo is (typeof PAGINA_POR_CAMPO)[string] => !!campo);
    if (faltantes.length === 0) {
      toast.error('No pudimos validar el formulario. Revisa la primera página e intenta nuevamente.');
      formularioRef.current?.irA(0);
      return;
    }
    const primeraPagina = faltantes.reduce((min, f) => (f.indice < min.indice ? f : min));
    const paginas = [...new Set(faltantes.map((f) => f.pagina))].join(', ');
    const campos = faltantes.map((f) => f.etiqueta).join(', ');
    toast.error(`Falta completar: ${campos} (página "${paginas}")`);
    formularioRef.current?.irA(primeraPagina.indice);
  }

  function saltar() {
    saltarMembresiaLocal();
  }

  const sexoActual = watch('sexo');
  const telefonoPaisActual = watch('telefono_pais');
  const telefonoNoAplica = watch('telefono_no_aplica');
  // KAN-492: mismo criterio que DatosBasicosPersonaFields -- si el prefijo
  // actual no está en la lista corta, estamos en modo "Otro país" (prefijo libre).
  const telefonoPaisValor = telefonoPaisActual ?? '+591';
  const paisConocido = PAISES_TELEFONO.some((p) => p.codigo === telefonoPaisValor);
  const estadoCivilActual = watch('estado_civil');
  const gradoActual = watch('grado_instruccion');
  const ocupacionNoAplica = watch('ocupacion_no_aplica');
  const gradoNoAplica = watch('grado_instruccion_no_aplica');

  return (
    <Dialog open onOpenChange={() => {}} modal={false}>
      <DialogContent
        showCloseButton={false}
        className="flex max-h-[85dvh] flex-col overflow-hidden sm:max-w-lg"
        onPointerDownOutside={(e) => e.preventDefault()}
        onEscapeKeyDown={(e) => e.preventDefault()}
      >
        <DialogHeader className="shrink-0">
          <DialogTitle className="text-xl">
            {nombreOCorreo ? `Completa tu Membresía, ${nombreOCorreo}` : 'Completa tu Membresía'}
          </DialogTitle>
          <DialogDescription>
            {personaCreada ? (
              <>
                Tu cuenta tiene un rol en <strong>{invitacion.iglesia_nombre}</strong>, falta completar tu ficha
                de Membresía.
              </>
            ) : invitacion.rol && esRolInvitable(invitacion.rol) ? (
              <>
                Te invitaron como <strong>{NOMBRE_ROL[invitacion.rol]}</strong>
                {invitacion.destino && (
                  <>
                    {' '}
                    de <strong>{invitacion.destino}</strong>
                  </>
                )}{' '}
                en {invitacion.iglesia_nombre}.
              </>
            ) : (
              <>
                Te invitaron como <strong>Líder de {invitacion.destino}</strong> en {invitacion.iglesia_nombre}.
              </>
            )}{' '}
            Necesitamos estos datos para continuar.
          </DialogDescription>
        </DialogHeader>
        <div className="flex min-h-0 flex-1 flex-col gap-4">
          <FormularioPaginado
            ref={formularioRef}
            enviando={isSubmitting}
            textoFinalizar="Completar membresía y continuar"
            pasoInicial={personaCreada ? (invitacion.paso_actual ?? 1) - 1 : 0}
            onFinalizar={handleSubmit(onSubmit, onSubmitInvalido)}
            notaPie={
              <p className="rounded-lg bg-[color-mix(in_oklab,var(--color-chart-1)_10%,transparent)] px-3 py-2 text-center text-xs text-foreground">
                Se puede <strong>saltar</strong> en cualquier momento
                {personaCreada && ' — el avance queda guardado'}. La próxima vez que inicie sesión se le va a pedir
                de nuevo.
              </p>
            }
            accionExtra={
              <Button
                type="button"
                variant="outline"
                className="w-full border-destructive/40 text-destructive hover:border-destructive/60 hover:bg-destructive/10 hover:text-destructive sm:w-auto"
                onClick={saltar}
              >
                Saltar
              </Button>
            }
            pasos={[
              {
                id: 'nombre',
                titulo: 'Tu nombre',
                validar: async () => {
                  const ok = await trigger(['primer_nombre', 'primer_apellido', 'sexo']);
                  if (!ok) return false;
                  const valores = getValues();
                  // KAN-252: invitación real todavía sin Persona -- se crea acá
                  // (fn_aceptar_invitacion_lider), con estos mismos datos ya
                  // validados. De acá en más se comporta igual que el caso
                  // general (guardado progresivo, Saltar real).
                  if (!personaCreada) {
                    try {
                      await aceptarInvitacionLider({
                        primer_nombre: valores.primer_nombre,
                        segundo_nombre: valores.segundo_nombre || undefined,
                        primer_apellido: valores.primer_apellido,
                        segundo_apellido: valores.segundo_apellido || undefined,
                        sexo: valores.sexo,
                      });
                      setPersonaCreada(true);
                      return true;
                    } catch {
                      toast.error('No se pudo continuar, revisá tu conexión e intentá de nuevo');
                      return false;
                    }
                  }
                  return guardarPasoSiCorresponde(1, {
                    primer_nombre: valores.primer_nombre,
                    segundo_nombre: valores.segundo_nombre || undefined,
                    primer_apellido: valores.primer_apellido,
                    segundo_apellido: valores.segundo_apellido || undefined,
                    sexo: valores.sexo,
                  });
                },
                contenido: (
                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div className="flex flex-col gap-1.5">
                      <Label htmlFor="primer_nombre">Primer nombre *</Label>
                      <Input
                        id="primer_nombre"
                        className={CAMPO_ESTILO}
                        {...register('primer_nombre', {
                          onBlur: (e) => setValue('primer_nombre', normalizarNombre(e.target.value, true), { shouldValidate: true }),
                        })}
                      />
                      {errors.primer_nombre && <p className="text-sm text-destructive">Requerido</p>}
                    </div>
                    <div className="flex flex-col gap-1.5">
                      <Label htmlFor="segundo_nombre">Segundo nombre</Label>
                      <Input
                        id="segundo_nombre"
                        className={CAMPO_ESTILO}
                        {...register('segundo_nombre', {
                          onBlur: (e) => setValue('segundo_nombre', normalizarNombre(e.target.value), { shouldValidate: true }),
                        })}
                      />
                    </div>
                    <div className="flex flex-col gap-1.5">
                      <Label htmlFor="primer_apellido">Primer apellido *</Label>
                      <Input
                        id="primer_apellido"
                        className={CAMPO_ESTILO}
                        {...register('primer_apellido', {
                          onBlur: (e) => setValue('primer_apellido', normalizarNombre(e.target.value), { shouldValidate: true }),
                        })}
                      />
                      {errors.primer_apellido && <p className="text-sm text-destructive">Requerido</p>}
                    </div>
                    <div className="flex flex-col gap-1.5">
                      <Label htmlFor="segundo_apellido">Segundo apellido</Label>
                      <Input
                        id="segundo_apellido"
                        className={CAMPO_ESTILO}
                        {...register('segundo_apellido', {
                          onBlur: (e) => setValue('segundo_apellido', normalizarNombre(e.target.value), { shouldValidate: true }),
                        })}
                      />
                    </div>

                    <div className="flex flex-col gap-1.5 sm:col-span-2">
                      <Label>Sexo *</Label>
                      <Select value={sexoActual ?? ''} onValueChange={(v) => setValue('sexo', v as 'M' | 'F', { shouldValidate: true })}>
                        <SelectTrigger className={cn('w-full', CAMPO_ESTILO)}>
                          <SelectValue placeholder="—" />
                        </SelectTrigger>
                        <SelectContent>
                          <SelectItem value="M">Masculino</SelectItem>
                          <SelectItem value="F">Femenino</SelectItem>
                        </SelectContent>
                      </Select>
                      {errors.sexo && <p className="text-sm text-destructive">Requerido</p>}
                    </div>
                  </div>
                ),
              },
              {
                id: 'datos-personales',
                titulo: 'Datos personales',
                validar: async () => {
                  const ok = await trigger(['fecha_nacimiento', 'ci', 'telefono_numero']);
                  if (!ok) return false;
                  const valores = getValues();
                  return guardarPasoSiCorresponde(2, {
                    fecha_nacimiento: valores.fecha_nacimiento || undefined,
                    ci: valores.ci || undefined,
                    telefono_pais: valores.telefono_pais || undefined,
                    telefono_numero: valores.telefono_no_aplica ? undefined : valores.telefono_numero || undefined,
                    telefono_no_aplica: valores.telefono_no_aplica || undefined,
                  });
                },
                contenido: (
                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div className="flex flex-col gap-1.5">
                      <Label htmlFor="fecha_nacimiento">
                        Fecha de nacimiento {invitacion.campos_obligatorios.fecha_nacimiento && '*'}
                      </Label>
                      <Input id="fecha_nacimiento" type="date" className={CAMPO_ESTILO} {...register('fecha_nacimiento')} />
                      {errors.fecha_nacimiento && <p className="text-sm text-destructive">Requerido</p>}
                    </div>

                    <div className="flex flex-col gap-1.5">
                      <Label htmlFor="ci">CI {invitacion.campos_obligatorios.ci && '*'}</Label>
                      <Input id="ci" className={CAMPO_ESTILO} {...register('ci')} />
                      {errors.ci && <p className="text-sm text-destructive">Requerido</p>}
                    </div>

                    <div className="flex flex-col gap-1.5 sm:col-span-2">
                      <Label htmlFor="telefono_numero">
                        Teléfono {invitacion.campos_obligatorios.telefono && !telefonoNoAplica && '*'}
                      </Label>
                      <div className="flex gap-2">
                        <Select
                          value={paisConocido ? telefonoPaisValor : 'OTRO'}
                          disabled={telefonoNoAplica}
                          onValueChange={(v) => setValue('telefono_pais', v === 'OTRO' ? '' : v)}
                        >
                          <SelectTrigger className={cn('w-32 shrink-0', CAMPO_ESTILO)}>
                            {/* KAN-252: children explícitos -- en la casilla cerrada
                                solo bandera + código (el nombre completo del país
                                queda en la lista desplegable). Sin esto, Select
                                copia el contenido completo del SelectItem elegido
                                (bandera + código + nombre) en la casilla, que no
                                entra en un ancho angosto y termina achicando la
                                bandera junto con el texto. */}
                            <SelectValue>
                              {paisConocido ? (
                                <>
                                  <span className={cn('fi', `fi-${(PAISES_TELEFONO.find((p) => p.codigo === telefonoPaisValor)?.iso) ?? 'bo'}`, 'mr-1 shrink-0 rounded-[2px]')} />
                                  {telefonoPaisValor}
                                </>
                              ) : (
                                <span className="flex items-center gap-1"><Globe className="h-3.5 w-3.5" /> Otro</span>
                              )}
                            </SelectValue>
                          </SelectTrigger>
                          <SelectContent>
                            {PAISES_TELEFONO.map((p) => (
                              <SelectItem key={p.codigo} value={p.codigo}>
                                <span className={cn('fi', `fi-${p.iso}`, 'mr-1 shrink-0 rounded-[2px]')} />
                                {p.codigo}
                                <span className="ml-1.5 text-muted-foreground">{p.nombre}</span>
                              </SelectItem>
                            ))}
                            <SelectItem value="OTRO">
                              <span className="flex items-center gap-1.5"><Globe className="h-3.5 w-3.5" /> Otro país</span>
                            </SelectItem>
                          </SelectContent>
                        </Select>
                        {!paisConocido && !telefonoNoAplica && (
                          <Input
                            inputMode="tel"
                            placeholder="+971"
                            aria-label="Código de país"
                            className={cn('w-20 shrink-0', CAMPO_ESTILO)}
                            value={telefonoPaisValor}
                            onChange={(e) => setValue('telefono_pais', e.target.value.replace(/[^\d+]/g, ''))}
                          />
                        )}
                        <Input
                          id="telefono_numero"
                          inputMode="numeric"
                          className={CAMPO_ESTILO}
                          disabled={telefonoNoAplica}
                          placeholder={telefonoNoAplica ? 'No tiene teléfono' : undefined}
                          {...register('telefono_numero')}
                        />
                      </div>
                      {errors.telefono_numero && <p className="text-sm text-destructive">{errors.telefono_numero.message}</p>}
                      {invitacion.campos_obligatorios.telefono && (
                        <label className="flex items-center gap-2 pt-0.5 text-xs text-muted-foreground">
                          <Checkbox
                            checked={!!telefonoNoAplica}
                            onCheckedChange={(v) => {
                              const marcado = v === true;
                              setValue('telefono_no_aplica', marcado, { shouldValidate: true });
                              if (marcado) setValue('telefono_numero', '', { shouldValidate: true });
                            }}
                          />
                          No tiene teléfono
                        </label>
                      )}
                    </div>
                  </div>
                ),
              },
              {
                id: 'datos-generales',
                titulo: 'Datos generales',
                validar: async () => {
                  const ok = await trigger(['estado_civil', 'ocupacion', 'grado_instruccion']);
                  if (!ok) return false;
                  const valores = getValues();
                  return guardarPasoSiCorresponde(3, {
                    estado_civil: valores.estado_civil || undefined,
                    ocupacion: valores.ocupacion_no_aplica ? undefined : valores.ocupacion || undefined,
                    ocupacion_no_aplica: valores.ocupacion_no_aplica || undefined,
                    grado_instruccion: valores.grado_instruccion_no_aplica ? undefined : valores.grado_instruccion || undefined,
                    grado_instruccion_no_aplica: valores.grado_instruccion_no_aplica || undefined,
                  });
                },
                contenido: (
                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div className="flex flex-col gap-1.5">
                      <Label>Estado civil {invitacion.campos_obligatorios.estado_civil && '*'}</Label>
                      <Select
                        value={estadoCivilActual ?? ''}
                        onValueChange={(v) => setValue('estado_civil', v as FormValues['estado_civil'], { shouldValidate: true })}
                      >
                        <SelectTrigger className={cn('w-full', CAMPO_ESTILO)}>
                          <SelectValue placeholder="—" />
                        </SelectTrigger>
                        <SelectContent>
                          <SelectItem value="SOLTERO">Soltero/a</SelectItem>
                          <SelectItem value="CASADO">Casado/a</SelectItem>
                          <SelectItem value="VIUDO">Viudo/a</SelectItem>
                          <SelectItem value="DIVORCIADO">Divorciado/a</SelectItem>
                          <SelectItem value="CONCUBINATO">Concubinato</SelectItem>
                        </SelectContent>
                      </Select>
                      {errors.estado_civil && <p className="text-sm text-destructive">Requerido</p>}
                    </div>

                    <div className="flex flex-col gap-1.5">
                      <Label htmlFor="ocupacion">
                        Ocupación {invitacion.campos_obligatorios.ocupacion && !ocupacionNoAplica && '*'}
                      </Label>
                      <Input
                        id="ocupacion"
                        className={CAMPO_ESTILO}
                        disabled={ocupacionNoAplica}
                        placeholder={ocupacionNoAplica ? 'No aplica' : undefined}
                        {...register('ocupacion')}
                      />
                      {errors.ocupacion && <p className="text-sm text-destructive">Requerido</p>}
                      {invitacion.campos_obligatorios.ocupacion && (
                        <label className="flex items-center gap-2 pt-0.5 text-xs text-muted-foreground">
                          <Checkbox
                            checked={!!ocupacionNoAplica}
                            onCheckedChange={(v) => {
                              const marcado = v === true;
                              setValue('ocupacion_no_aplica', marcado, { shouldValidate: true });
                              if (marcado) setValue('ocupacion', '', { shouldValidate: true });
                            }}
                          />
                          No aplica
                        </label>
                      )}
                    </div>

                    <div className="flex flex-col gap-1.5 sm:col-span-2">
                      <Label>
                        Grado de instrucción {invitacion.campos_obligatorios.grado_instruccion && !gradoNoAplica && '*'}
                      </Label>
                      <Select
                        value={gradoActual ?? ''}
                        disabled={gradoNoAplica}
                        onValueChange={(v) => setValue('grado_instruccion', v as FormValues['grado_instruccion'], { shouldValidate: true })}
                      >
                        <SelectTrigger className={cn('w-full', CAMPO_ESTILO)}>
                          <SelectValue placeholder={gradoNoAplica ? 'No aplica' : '—'} />
                        </SelectTrigger>
                        <SelectContent>
                          {GRADOS_INSTRUCCION.map((g) => (
                            <SelectItem key={g} value={g}>
                              {g.replaceAll('_', ' ').toLowerCase()}
                            </SelectItem>
                          ))}
                        </SelectContent>
                      </Select>
                      {errors.grado_instruccion && <p className="text-sm text-destructive">Requerido</p>}
                      {invitacion.campos_obligatorios.grado_instruccion && (
                        <label className="flex items-center gap-2 pt-0.5 text-xs text-muted-foreground">
                          <Checkbox
                            checked={!!gradoNoAplica}
                            onCheckedChange={(v) => {
                              const marcado = v === true;
                              setValue('grado_instruccion_no_aplica', marcado, { shouldValidate: true });
                              if (marcado) setValue('grado_instruccion', '', { shouldValidate: true });
                            }}
                          />
                          No aplica
                        </label>
                      )}
                    </div>
                  </div>
                ),
              },
              {
                id: 'discipulados',
                titulo: 'Discipulados',
                validar: () => {
                  if (!discipuladosRespondido(extendido)) {
                    toast.error('Elegí al menos un discipulado, o marcá "Ninguno"');
                    return false;
                  }
                  return guardarPasoSiCorresponde(4, extendido);
                },
                contenido: <SeccionDiscipuladosMembresia value={extendido} onChange={setExtendido} />,
              },
              {
                id: 'seminario-universidad',
                titulo: 'Seminario y Universidad',
                validar: () => {
                  if (!seminarioUniversidadRespondido(extendido)) {
                    toast.error('Elegí Seminario, Universidad, o marcá "Ninguna"');
                    return false;
                  }
                  return guardarPasoSiCorresponde(5, extendido);
                },
                contenido: <SeccionSeminarioUniversidadMembresia value={extendido} onChange={setExtendido} />,
              },
              {
                id: 'mentor-bautismo',
                titulo: 'Mentor y Bautismo',
                validar: () => guardarPasoSiCorresponde(6, extendido),
                contenido: <SeccionMentorBautismoMembresia value={extendido} onChange={setExtendido} />,
              },
              {
                id: 'cargo-rango',
                titulo: 'Cargo y posición',
                validar: () => {
                  if (!cargoRangoRespondido(extendido)) {
                    toast.error('Elegí tu posición en la iglesia, o marcá "Ninguno"');
                    return false;
                  }
                  return guardarPasoSiCorresponde(7, extendido);
                },
                contenido: <SeccionCargoRangoMembresia value={extendido} onChange={setExtendido} />,
              },
              {
                id: 'conyuge',
                titulo: 'Cónyuge',
                validar: () => guardarPasoSiCorresponde(8, extendido),
                contenido: <SeccionConyugeMembresia value={extendido} onChange={setExtendido} />,
              },
              {
                id: 'familia',
                titulo: 'Familia',
                validar: () => guardarPasoSiCorresponde(9, extendido),
                contenido: <SeccionFamiliaMembresia value={extendido} onChange={setExtendido} />,
              },
              {
                id: 'ministerios',
                titulo: 'Ministerios',
                validar: () => guardarPasoSiCorresponde(10, extendido),
                contenido: (
                  <SeccionMinisteriosMembresia
                    value={extendido}
                    onChange={setExtendido}
                    ministerios={ministerios.filter((m) => m.activo)}
                  />
                ),
              },
            ]}
          />
        </div>
      </DialogContent>
    </Dialog>
  );
}
