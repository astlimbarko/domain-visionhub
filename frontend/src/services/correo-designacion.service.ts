import { supabase } from './supabase';
import { normalizarCorreoDesignacion } from '@/utils/correo-designacion';

async function leerPersona(personaId: string) {
  const { data, error } = await supabase.from('persona').select('id, correo')
    .eq('id', personaId).is('fecha_eliminacion', null).single();
  if (error) throw error;
  return data;
}

export async function consultarCorreoDesignacion(personaId: string): Promise<string | null> {
  return (await leerPersona(personaId)).correo?.trim() || null;
}

/** Actualiza solo el correo faltante, bajo RLS y sin sobreescribir cambios concurrentes. */
export async function completarCorreoDesignacion(personaId: string, valor: string): Promise<string> {
  const correo = normalizarCorreoDesignacion(valor);
  const anterior = await leerPersona(personaId);
  if (anterior.correo?.trim()) {
    if (anterior.correo.trim().toLowerCase() === correo) return correo;
    throw new Error('La persona ya tiene otro correo. Volvé a seleccionarla para revisarlo.');
  }
  let query = supabase.from('persona').update({ correo }).eq('id', personaId).is('fecha_eliminacion', null);
  query = anterior.correo === null ? query.is('correo', null) : query.eq('correo', anterior.correo);
  const { data, error } = await query.select('id, correo').single();
  if (error || !data) throw new Error('No se pudo guardar el correo. Verificá tus permisos y que la ficha no haya cambiado.');
  return data.correo as string;
}
