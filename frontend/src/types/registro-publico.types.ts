import type { DatosMembresiaExtendida } from './membresia-extendida.types';

export interface CamposObligatorios {
  ci: boolean;
  fecha_nacimiento: boolean;
  ocupacion: boolean;
  grado_instruccion: boolean;
}

export type ResolverUrlRegistroResponse =
  | { admite_registro: false }
  | {
      admite_registro: true;
      lider_nombre: string;
      casa_de_paz_nombre: string;
      red_nombre: string | null;
      iglesia_nombre: string;
      // KAN-380 (seguimiento): vienen como '' (nunca null) cuando la Casa
      // de Paz no tiene el dato cargado -- el formulario SIEMPRE muestra la
      // etiqueta igual (ej. "Anfitrión: ", en blanco) para que el Lider
      // note de un vistazo que le falta cargarlo, en vez de que la linea
      // desaparezca sin dejar rastro (ver RegistroPublico.tsx).
      anfitrion_nombre: string;
      direccion: string;
      ciudad: string;
      campos_obligatorios: CamposObligatorios;
    };

// Espejo de estado_civil_enum (harness/11-esquema-bd/sql/01_enums.sql +
// 20260911010000_estado_civil_concubinato.sql)
export type EstadoCivil = 'SOLTERO' | 'CASADO' | 'VIUDO' | 'DIVORCIADO' | 'CONCUBINATO';

// Espejo de grado_instruccion_enum
export type GradoInstruccion =
  | 'SIN_INSTRUCCION'
  | 'PRIMARIA_INCOMPLETA'
  | 'PRIMARIA_COMPLETA'
  | 'SECUNDARIA_INCOMPLETA'
  | 'SECUNDARIA_COMPLETA'
  | 'TECNICO_MEDIO'
  | 'TECNICO_SUPERIOR'
  | 'LICENCIATURA_INGENIERIA'
  | 'DIPLOMADO'
  | 'MAESTRIA'
  | 'DOCTORADO';

// KAN-123: extiende con los campos ampliados (Discipulados/Seminario/
// Universidad/Mentor/Bautismo/Familia) -- Ministerios queda fuera del flujo
// público a propósito, ver membresia-extendida.types.ts.
export interface DatosRegistroPublico extends DatosMembresiaExtendida {
  primer_nombre: string;
  segundo_nombre?: string;
  primer_apellido: string;
  segundo_apellido?: string;
  sexo: 'M' | 'F';
  fecha_nacimiento?: string;
  ci?: string;
  correo?: string;
  // Celular con prefijo de país ya compuesto (ej. "+59171234567"). Opcional.
  // Lo persiste fn_registrar_persona_via_url vía fn_guardar_telefono_membresia.
  telefono?: string;
  estado_civil?: EstadoCivil;
  ocupacion?: string;
  grado_instruccion?: GradoInstruccion;
  nacimiento_ciudad?: string;
}

export interface RegistrarPersonaViaUrlResponse {
  membresia_completada?: boolean;
  persona_id: string;
  nombre_completo: string;
  casa_de_paz_nombre: string;
}
