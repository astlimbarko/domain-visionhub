import { supabase } from './supabase';
import type { CdpResumen } from '@/types/casas-de-paz.types';

export type CasaHistoricaRed = Pick<CdpResumen, 'id' | 'etiqueta' | 'activo' | 'dia_reunion' | 'lider_id' | 'lider_nombre'>;
export interface SemanaHistoricaRed {
  casa_de_paz_id: string;
  semana_inicio: string;
  estado: 'CONFLICTO_RED' | 'CONFLICTO_REPORTES' | 'PENDIENTE' | 'SIN_REPORTE' | 'NO_REALIZADA' | 'MEGAFIESTA' | 'REALIZADA';
}
export interface ControlHistoricoRed {
  casas: CasaHistoricaRed[];
  semanas: SemanaHistoricaRed[];
  reportes: {
    reporte_id: string;
    casa_de_paz_id: string;
    fecha_reunion: string;
    fecha_creacion: string;
    total_asistentes: number;
    estado_carga: 'VERDE' | 'NARANJA' | null;
    puede_editar: boolean;
  }[];
}

export async function obtenerControlHistoricoRed(redId: string, desde: string, hasta: string): Promise<ControlHistoricoRed> {
  const { data, error } = await supabase.rpc('fn_control_reportes_red_historico', {
    p_red_id: redId, p_desde: desde, p_hasta: hasta,
  });
  if (error) throw error;
  return data as ControlHistoricoRed;
}
