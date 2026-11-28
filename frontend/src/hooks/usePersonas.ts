import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import * as personaService from '@/services/persona.service';
import type { CensoFicha, DatosCensales, DatosIdentidad, MilagroCategoria, NuevaPersona, ValorFechaPrecision } from '@/types/persona.types';
import type { DatosDireccion } from '@/services/persona.service';

export function useBuscarPersonas(
  iglesiaId: string | undefined,
  texto: string,
  incluirOcultas: boolean,
  excluirSemillas = false,
  pagina = 1,
  porPagina?: number,
) {
  return useQuery({
    queryKey: ['personas', 'buscar', iglesiaId, texto, incluirOcultas, excluirSemillas, pagina, porPagina],
    queryFn: () => personaService.buscarPersonas(iglesiaId as string, texto, incluirOcultas, excluirSemillas, pagina, porPagina),
    enabled: !!iglesiaId,
  });
}

/** Roster de personas de una Red (vista del Líder de Red). */
export function usePersonasDeRed(redId: string | undefined) {
  return useQuery({
    queryKey: ['personas', 'de-red', redId],
    queryFn: () => personaService.obtenerPersonasDeRed(redId as string),
    enabled: !!redId,
  });
}

/** Roster de miembros vigentes de una Casa de Paz (vista del Líder de CdP). */
export function usePersonasDeCdp(casaDePazId: string | undefined) {
  return useQuery({
    queryKey: ['personas', 'de-cdp', casaDePazId],
    staleTime: 60_000,
    queryFn: () => personaService.obtenerPersonasDeCdp(casaDePazId as string),
    enabled: !!casaDePazId,
  });
}

export function usePersonaFicha(personaId: string | undefined) {
  return useQuery({
    queryKey: ['personas', 'ficha', personaId],
    queryFn: () => personaService.obtenerFicha(personaId as string),
    enabled: !!personaId,
  });
}

/** KAN-32 -- "Cambiar de Red". Invalida ficha, búsqueda y el roster de Personas de Red
 * (origen y destino pueden ser cualquiera de las Redes visibles). */
export function useMoverPersonaRed(personaId: string) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (params: { casaDePazDestinoId: string; motivo: string; confirmarCierreCargos: boolean; pin?: string }) =>
      personaService.moverPersonaRed({ personaId, ...params }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['personas'] });
      qc.invalidateQueries({ queryKey: ['estructura'] });
      qc.invalidateQueries({ queryKey: ['dashboard'] });
      qc.invalidateQueries({ queryKey: ['calendario', 'cumpleanos'] });
    },
  });
}

export function useTiposRelacion() {
  return useQuery({ queryKey: ['personas', 'tipos-relacion'], queryFn: personaService.obtenerTiposRelacion, staleTime: Infinity });
}

export function useTiposTelefono() {
  return useQuery({ queryKey: ['personas', 'tipos-telefono'], queryFn: personaService.obtenerTiposTelefono, staleTime: Infinity });
}

export function useMotivosLlegada() {
  return useQuery({ queryKey: ['personas', 'motivos-llegada'], queryFn: personaService.obtenerMotivosLlegada, staleTime: Infinity });
}

function useInvalidarBusqueda() {
  const qc = useQueryClient();
  return () => qc.invalidateQueries({ queryKey: ['personas', 'buscar'] });
}

function useInvalidarFicha(personaId: string) {
  const qc = useQueryClient();
  return () => Promise.all([
    qc.invalidateQueries({ queryKey: ['personas', 'ficha', personaId] }),
    qc.invalidateQueries({ queryKey: ['personas', 'de-cdp'] }),
    qc.invalidateQueries({ queryKey: ['dashboard'] }),
    qc.invalidateQueries({ queryKey: ['calendario', 'cumpleanos'] }),
  ]);
}

export function useCrearPersona() {
  const invalidarBusqueda = useInvalidarBusqueda();
  return useMutation({
    mutationFn: (datos: NuevaPersona) => personaService.crearPersona(datos),
    onSuccess: invalidarBusqueda,
  });
}

/** KAN-371: alta rápida de persona + membresía en una sola CdP puntual (Líder de CdP). */
export function useCrearPersonaCdp(casaDePazId: string | undefined) {
  const qc = useQueryClient();
  const invalidarBusqueda = useInvalidarBusqueda();
  return useMutation({
    mutationFn: (datos: Omit<NuevaPersona, 'iglesia_id'>) => personaService.crearPersonaCdp(datos, casaDePazId as string),
    onSuccess: () => {
      invalidarBusqueda();
      qc.invalidateQueries({ queryKey: ['personas', 'de-cdp', casaDePazId] });
      qc.invalidateQueries({ queryKey: ['dashboard'] });
      qc.invalidateQueries({ queryKey: ['calendario', 'cumpleanos'] });
    },
  });
}

export function useActualizarIdentidad(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  const invalidarBusqueda = useInvalidarBusqueda();
  return useMutation({
    mutationFn: (datos: Partial<DatosIdentidad>) => personaService.actualizarIdentidad(personaId, datos),
    onSuccess: () => {
      invalidarFicha();
      invalidarBusqueda();
    },
  });
}

/**
 * KAN-422: completar fecha de nacimiento (o edad aproximada, KAN-406) desde
 * el Reporte de Casa de Paz -- a diferencia de useActualizarIdentidad, el
 * personaId varía en cada llamada (se usa para completar a distintas
 * personas dentro del mismo reporte, no una ficha fija).
 */
export function useActualizarFechaNacimientoBasica() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ personaId, datos }: { personaId: string; datos: { fecha_nacimiento: string } | { edad_aproximada: number } }) =>
      personaService.actualizarFechaNacimientoBasica(personaId, datos),
    onSuccess: (_data, { personaId }) => {
      qc.invalidateQueries({ queryKey: ['personas', 'buscar'] });
      qc.invalidateQueries({ queryKey: ['personas', 'ficha', personaId] });
      qc.invalidateQueries({ queryKey: ['reporte', 'miembros'] });
      qc.invalidateQueries({ queryKey: ['personas', 'de-cdp'] });
      qc.invalidateQueries({ queryKey: ['dashboard'] });
      qc.invalidateQueries({ queryKey: ['calendario', 'cumpleanos'] });
    },
  });
}

export function useGuardarDetalle(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (datos: Partial<DatosCensales>) => personaService.guardarDetalle(personaId, datos),
    onSuccess: invalidarFicha,
  });
}

export function useToggleOculto(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  const invalidarBusqueda = useInvalidarBusqueda();
  return useMutation({
    mutationFn: (oculto: boolean) => personaService.toggleOculto(personaId, oculto),
    onSuccess: () => {
      invalidarFicha();
      invalidarBusqueda();
    },
  });
}

export function useAgregarDireccion(personaId: string, iglesiaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ datos, esPrincipal }: { datos: DatosDireccion; esPrincipal: boolean }) =>
      personaService.agregarDireccion(iglesiaId, personaId, datos, esPrincipal),
    onSuccess: invalidarFicha,
  });
}

export function useActualizarDireccion(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ direccionId, datos }: { direccionId: string; datos: DatosDireccion }) =>
      personaService.actualizarDireccion(direccionId, datos),
    onSuccess: invalidarFicha,
  });
}

export function useMarcarDireccionPrincipal(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (asignacionId: string) => personaService.marcarDireccionPrincipal(personaId, asignacionId),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarDireccion(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (asignacionId: string) => personaService.quitarDireccion(asignacionId),
    onSuccess: invalidarFicha,
  });
}

export function useAgregarTelefono(personaId: string, iglesiaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({
      tipoTelefonoId,
      numero,
      observaciones,
      esPrincipal,
    }: {
      tipoTelefonoId: string;
      numero: string;
      observaciones: string | null;
      esPrincipal: boolean;
    }) => personaService.agregarTelefono(iglesiaId, personaId, tipoTelefonoId, numero, observaciones, esPrincipal),
    onSuccess: invalidarFicha,
  });
}

export function useMarcarTelefonoPrincipal(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (asignacionId: string) => personaService.marcarTelefonoPrincipal(personaId, asignacionId),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarTelefono(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (asignacionId: string) => personaService.quitarTelefono(asignacionId),
    onSuccess: invalidarFicha,
  });
}

export function useAgregarLlegada(personaId: string, iglesiaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({
      motivoLlegadaId,
      fechaIngreso,
      invitadoPorId,
      invitadoPorTxt,
      comentarios,
    }: {
      motivoLlegadaId: string;
      fechaIngreso: string;
      invitadoPorId: string | null;
      invitadoPorTxt: string | null;
      comentarios: string | null;
    }) => personaService.agregarLlegada(iglesiaId, personaId, motivoLlegadaId, fechaIngreso, invitadoPorId, invitadoPorTxt, comentarios),
    onSuccess: invalidarFicha,
  });
}

export function useAgregarRelacionFamiliar(personaId: string, iglesiaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ familiarId, tipoRelacionId }: { familiarId: string; tipoRelacionId: string }) =>
      personaService.agregarRelacionFamiliar(iglesiaId, personaId, familiarId, tipoRelacionId),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarRelacionFamiliar(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (familiaId: string) => personaService.quitarRelacionFamiliar(familiaId),
    onSuccess: invalidarFicha,
  });
}

export function useAgregarReferenciaFamiliar(personaId: string, iglesiaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ nombreFamiliar, tipoRelacionId }: { nombreFamiliar: string; tipoRelacionId: string }) =>
      personaService.agregarReferenciaFamiliar(iglesiaId, personaId, nombreFamiliar, tipoRelacionId),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarReferenciaFamiliar(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (referenciaId: string) => personaService.quitarReferenciaFamiliar(referenciaId),
    onSuccess: invalidarFicha,
  });
}

export function useAgregarMilagro(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ categoria, detalle, fecha }: { categoria: MilagroCategoria; detalle: string; fecha: string }) =>
      personaService.agregarMilagro(personaId, categoria, detalle, fecha),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarMilagro(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (milagroId: string) => personaService.quitarMilagro(milagroId),
    onSuccess: invalidarFicha,
  });
}

// ---- KAN-408: Discipulados / Seminario / Universidad / Mentor / Censo ----

export function useAgregarDiscipulado(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ tipoDiscipuladoId, fecha }: { tipoDiscipuladoId: string; fecha: ValorFechaPrecision }) =>
      personaService.agregarDiscipulado(personaId, tipoDiscipuladoId, fecha),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarDiscipulado(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (discipuladoId: string) => personaService.quitarDiscipulado(discipuladoId),
    onSuccess: invalidarFicha,
  });
}

export function useGuardarSeminario(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ idExistente, fecha }: { idExistente: string | null; fecha: ValorFechaPrecision }) =>
      personaService.guardarSeminario(personaId, idExistente, fecha),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarSeminario(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (id: string) => personaService.quitarSeminario(id),
    onSuccess: invalidarFicha,
  });
}

export function useGuardarUniversidad(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({ idExistente, fecha }: { idExistente: string | null; fecha: ValorFechaPrecision }) =>
      personaService.guardarUniversidad(personaId, idExistente, fecha),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarUniversidad(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (id: string) => personaService.quitarUniversidad(id),
    onSuccess: invalidarFicha,
  });
}

export function useGuardarMentor(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: ({
      idExistente,
      datos,
    }: {
      idExistente: string | null;
      datos: { mentor_nombre_txt: string; mentor_es_miembro: boolean };
    }) => personaService.guardarMentor(personaId, idExistente, datos),
    onSuccess: invalidarFicha,
  });
}

export function useQuitarMentor(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (id: string) => personaService.quitarMentor(id),
    onSuccess: invalidarFicha,
  });
}

export function useGuardarCenso(personaId: string) {
  const invalidarFicha = useInvalidarFicha(personaId);
  return useMutation({
    mutationFn: (datos: CensoFicha) => personaService.guardarCenso(personaId, datos),
    onSuccess: invalidarFicha,
  });
}
