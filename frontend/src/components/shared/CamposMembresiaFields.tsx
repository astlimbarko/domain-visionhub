/**
 * Campos del formulario de membresia, extraidos de FormularioMembresiaPublico
 * para reutilizarlos en el registro interno de Afirmacion sin duplicar el
 * formulario (14-afirmacion, Requisito 4.1). Misma UI, misma i18n
 * (registroPublico.campos.*) -- el shape de datos es identico en ambos flujos.
 */
import { useTranslation } from 'react-i18next';
import type { FieldErrors, FieldValues, UseFormRegister, UseFormSetValue } from 'react-hook-form';
import { Globe } from 'lucide-react';
import { cn } from '@/lib/utils';
import { CAMPO_ESTILO } from '@/lib/estilos';
import { normalizarNombre } from '@/utils/normalizarNombre';
import { Checkbox } from '@/components/ui/checkbox';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import type { CamposObligatorios } from '@/types/registro-publico.types';
import { PAISES_TELEFONO } from '@/utils/paises-telefono';

export { CAMPO_ESTILO };

export const GRADOS_INSTRUCCION = [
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

// Tipos amplios a propósito (string, no la unión literal): cada formulario
// que use este componente infiere su propio FormValues desde su propio
// esquema zod (ver FormularioMembresiaPublico y RegistrarPersonaAfirmacion),
// y ambos deben ser asignables aquí sin fricción de tipos.
export interface CamposMembresiaValues extends FieldValues {
  primer_nombre: string;
  segundo_nombre?: string;
  primer_apellido: string;
  segundo_apellido?: string;
  sexo: string;
  fecha_nacimiento?: string;
  ci?: string;
  correo?: string;
  telefono_pais?: string;
  telefono_numero?: string;
  estado_civil?: string;
  ocupacion?: string;
  // KAN-230/233: si la persona no tiene ese dato (jubilado, menor de edad,
  // etc.), el checkbox "No aplica" deja pasar la validación aunque la
  // iglesia lo tenga marcado como obligatorio -- antes el asistente quedaba
  // trabado sin avisar con claridad, y la membresía nunca se completaba.
  ocupacion_no_aplica?: boolean;
  grado_instruccion?: string;
  grado_instruccion_no_aplica?: boolean;
}

interface Props<T extends CamposMembresiaValues> {
  register: UseFormRegister<T>;
  errors: FieldErrors<T>;
  camposObligatorios: CamposObligatorios;
  sexoActual: string | undefined;
  estadoCivilActual: string | undefined;
  gradoActual: string | undefined;
  ocupacionNoAplica: boolean | undefined;
  gradoNoAplica: boolean | undefined;
  telefonoPaisActual: string | undefined;
  setValue: UseFormSetValue<T>;
  soloDatosPersonales?: boolean;
}

export function CamposMembresiaFields<T extends CamposMembresiaValues>({
  register,
  errors,
  camposObligatorios,
  sexoActual,
  estadoCivilActual,
  gradoActual,
  ocupacionNoAplica,
  gradoNoAplica,
  telefonoPaisActual,
  setValue,
  soloDatosPersonales = false,
}: Props<T>) {
  const { t } = useTranslation();
  // KAN-492: mismo criterio que DatosBasicosPersonaFields -- si el prefijo
  // actual no está en la lista corta, estamos en modo "Otro país" (prefijo
  // libre), para no limitar el teléfono a los países ya curados.
  const telefonoPaisValor = telefonoPaisActual ?? '+591';
  const paisConocido = PAISES_TELEFONO.some((p) => p.codigo === telefonoPaisValor);

  return (
    <div className="grid grid-cols-1 gap-x-4 gap-y-3 sm:grid-cols-2">
      <div className="flex flex-col gap-1">
        <Label htmlFor="primer_nombre">{t('registroPublico.campos.primerNombre')} *</Label>
        <Input
          id="primer_nombre"
          className={CAMPO_ESTILO}
          {...register('primer_nombre' as never, {
            onBlur: (e) => setValue('primer_nombre' as never, normalizarNombre(e.target.value, true) as never, { shouldValidate: true }),
          })}
        />
        {errors.primer_nombre && <p className="text-sm text-destructive">Requerido</p>}
      </div>
      <div className="flex flex-col gap-1">
        <Label htmlFor="segundo_nombre">{t('registroPublico.campos.segundoNombre')}</Label>
        <Input
          id="segundo_nombre"
          className={CAMPO_ESTILO}
          {...register('segundo_nombre' as never, {
            onBlur: (e) => setValue('segundo_nombre' as never, normalizarNombre(e.target.value) as never, { shouldValidate: true }),
          })}
        />
      </div>
      <div className="flex flex-col gap-1">
        <Label htmlFor="primer_apellido">{t('registroPublico.campos.primerApellido')} *</Label>
        <Input
          id="primer_apellido"
          className={CAMPO_ESTILO}
          {...register('primer_apellido' as never, {
            onBlur: (e) => setValue('primer_apellido' as never, normalizarNombre(e.target.value) as never, { shouldValidate: true }),
          })}
        />
        {errors.primer_apellido && <p className="text-sm text-destructive">Requerido</p>}
      </div>
      <div className="flex flex-col gap-1">
        <Label htmlFor="segundo_apellido">{t('registroPublico.campos.segundoApellido')}</Label>
        <Input
          id="segundo_apellido"
          className={CAMPO_ESTILO}
          {...register('segundo_apellido' as never, {
            onBlur: (e) => setValue('segundo_apellido' as never, normalizarNombre(e.target.value) as never, { shouldValidate: true }),
          })}
        />
      </div>

      <div className="flex flex-col gap-1">
        <Label>{t('registroPublico.campos.sexo')} *</Label>
        <Select value={sexoActual ?? ''} onValueChange={(v) => setValue('sexo' as never, v as never, { shouldValidate: true })}>
          <SelectTrigger className={cn("w-full", CAMPO_ESTILO)}>
            <SelectValue placeholder="—" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="M">{t('registroPublico.sexoOpciones.M')}</SelectItem>
            <SelectItem value="F">{t('registroPublico.sexoOpciones.F')}</SelectItem>
          </SelectContent>
        </Select>
        {errors.sexo && <p className="text-sm text-destructive">Requerido</p>}
      </div>

      <div className="flex flex-col gap-1">
        <Label htmlFor="fecha_nacimiento">
          {t('registroPublico.campos.fechaNacimiento')} {camposObligatorios.fecha_nacimiento && '*'}
        </Label>
        <Input id="fecha_nacimiento" className={CAMPO_ESTILO} type="date" {...register('fecha_nacimiento' as never)} />
        {errors.fecha_nacimiento && <p className="text-sm text-destructive">Requerido</p>}
      </div>

      <div className="flex flex-col gap-1">
        <Label htmlFor="ci">
          {t('registroPublico.campos.ci')} {camposObligatorios.ci && '*'}
        </Label>
        <Input id="ci" className={CAMPO_ESTILO} {...register('ci' as never)} />
        {errors.ci && <p className="text-sm text-destructive">Requerido</p>}
      </div>

      <div className="flex flex-col gap-1">
        <Label htmlFor="correo">{t('registroPublico.campos.correo')}</Label>
        <Input id="correo" className={CAMPO_ESTILO} type="email" {...register('correo' as never)} />
        {errors.correo && <p className="text-sm text-destructive">Correo inválido</p>}
      </div>

      {/* Celular: prefijo de país (bandera + código) + número. Opcional. Mismo
          patrón que el modal de actualización y MembresiaObligatoria: el
          selector se achica en móvil (w-28) y el número toma el resto
          (flex-1/min-w-0) para no quedar aplastado en pantallas angostas. */}
      <div className="flex flex-col gap-1 sm:col-span-2">
        <Label htmlFor="telefono_numero">Celular</Label>
        <div className="flex gap-2">
          <Select
            value={paisConocido ? telefonoPaisValor : 'OTRO'}
            onValueChange={(v) => setValue('telefono_pais' as never, (v === 'OTRO' ? '' : v) as never)}
          >
            <SelectTrigger className={cn('w-28 shrink-0 sm:w-32', CAMPO_ESTILO)}>
              <SelectValue>
                {paisConocido ? (
                  <>
                    <span className={cn('fi', `fi-${PAISES_TELEFONO.find((p) => p.codigo === telefonoPaisValor)?.iso ?? 'bo'}`, 'mr-1 shrink-0 rounded-[2px]')} />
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
          {!paisConocido && (
            <Input
              inputMode="tel"
              placeholder="+971"
              aria-label="Código de país"
              className={cn('w-20 shrink-0', CAMPO_ESTILO)}
              value={telefonoPaisValor}
              onChange={(e) => setValue('telefono_pais' as never, e.target.value.replace(/[^\d+]/g, '') as never)}
            />
          )}
          <Input
            id="telefono_numero"
            inputMode="numeric"
            className={cn('min-w-0 flex-1', CAMPO_ESTILO)}
            {...register('telefono_numero' as never)}
          />
        </div>
      </div>

      {!soloDatosPersonales && <>
      <div className="flex flex-col gap-1">
        <Label>{t('registroPublico.campos.estadoCivil')}</Label>
        <Select
          value={estadoCivilActual ?? ''}
          onValueChange={(v) => setValue('estado_civil' as never, v as never)}
        >
          <SelectTrigger className={cn("w-full", CAMPO_ESTILO)}>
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
      </div>

      <div className="flex flex-col gap-1">
        <Label htmlFor="ocupacion">
          {t('registroPublico.campos.ocupacion')} {camposObligatorios.ocupacion && !ocupacionNoAplica && '*'}
        </Label>
        <Input
          id="ocupacion"
          className={CAMPO_ESTILO}
          disabled={ocupacionNoAplica}
          placeholder={ocupacionNoAplica ? 'No aplica' : undefined}
          {...register('ocupacion' as never)}
        />
        {errors.ocupacion && <p className="text-sm text-destructive">Requerido</p>}
        {camposObligatorios.ocupacion && (
          <label className="flex items-center gap-2 pt-0.5 text-xs text-muted-foreground">
            <Checkbox
              checked={!!ocupacionNoAplica}
              onCheckedChange={(v) => {
                const marcado = v === true;
                setValue('ocupacion_no_aplica' as never, marcado as never, { shouldValidate: true });
                if (marcado) setValue('ocupacion' as never, '' as never, { shouldValidate: true });
              }}
            />
            No aplica
          </label>
        )}
      </div>

      <div className="flex flex-col gap-1 sm:col-span-2">
        <Label>
          {t('registroPublico.campos.gradoInstruccion')} {camposObligatorios.grado_instruccion && !gradoNoAplica && '*'}
        </Label>
        <Select
          value={gradoActual ?? ''}
          disabled={gradoNoAplica}
          onValueChange={(v) => setValue('grado_instruccion' as never, v as never, { shouldValidate: true })}
        >
          <SelectTrigger className={cn("w-full", CAMPO_ESTILO)}>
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
        {camposObligatorios.grado_instruccion && (
          <label className="flex items-center gap-2 pt-0.5 text-xs text-muted-foreground">
            <Checkbox
              checked={!!gradoNoAplica}
              onCheckedChange={(v) => {
                const marcado = v === true;
                setValue('grado_instruccion_no_aplica' as never, marcado as never, { shouldValidate: true });
                if (marcado) setValue('grado_instruccion' as never, '' as never, { shouldValidate: true });
              }}
            />
            No aplica
          </label>
        )}
      </div>
      </>}
    </div>
  );
}
