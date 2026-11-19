import { useEffect, useState } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { CalendarClock, MapPin, RefreshCw, X } from 'lucide-react';
import { toast } from 'sonner';
import { AsignarCargoDialog, type DatosPersonaDirecta } from '@/components/casas-de-paz/AsignarCargoDialog';
import { DomicilioAnfitrionDialog } from '@/components/casas-de-paz/DomicilioAnfitrionDialog';
import { EditarReunionCdpDialog, DIAS_SEMANA } from '@/components/casas-de-paz/EditarReunionCdpDialog';
import { ConfirmarQuitarDialog } from '@/components/shared/ConfirmarQuitarDialog';
import { RestablecerContrasenaBoton } from '@/components/shared/RestablecerContrasenaBoton';
import { useCancelarInvitacionLider, useInvitacionesLider, useInvitarLider, useReenviarInvitacionLider } from '@/hooks/useInvitacionLider';
import {
  useAsignarCargoCdp,
  useCargoVigenteCdp,
  useCargos,
  useHorarioCdp,
  useDomicilioCdp,
  useHistorialHorarioCdp,
  useHistorialLiderCdp,
  useQuitarCargoCdp,
} from '@/hooks/useCasasDePaz';
import { useEliminarCasaDePazEstructura, useReactivarCasaDePazEstructura } from './useEstructuraOrganizacional';
import { BotonReenviarInvitacion } from './BotonReenviarInvitacion';
import { BotonDarAcceso } from './BotonDarAcceso';
import { notificarAsignacionCargoCdp } from './estructura.service';
import { textoLegibleSobre } from './contraste';
import type { CargoCdpCodigo, PersonaBusqueda } from '@/types/casas-de-paz.types';
import type { CasaDePazEstructura } from './types';
import type { RedEstructura } from './types';
import { TrasladarCasaDialog } from './TrasladarCasaDialog';

/** Color de respaldo cuando la Red de la CdP no tiene un color propio configurado (sigue en '#FFFFFF' o no se pudo resolver). */
const COLOR_BANNER_POR_DEFECTO = '#64748b';

/**
 * Reusa el mismo flujo ya construido en GestionEstructuraVista.tsx
 * (fn_asignar_cargo_cdp / casa_de_paz_cargo, AsignarCargoDialog) y el
 * domicilio del anfitrión (DomicilioAnfitrionDialog) en vez de duplicar la
 * lógica de asignación dentro del organigrama. Sublíderes (SUBLIDER_CDP):
 * queda para el siguiente ítem de la lista.
 */
interface Props {
  iglesiaId: string;
  casaDePaz: CasaDePazEstructura;
  /** Color real de la Red a la que pertenece esta Casa de Paz (la CdP no tiene
   * color propio en la base de datos -- hereda el de su Red, mismo criterio
   * que ya usa el lienzo en layout.ts/NodoEstructura para las tarjetas y
   * líneas conectoras). `null`/`undefined`/blanco cae al gris neutro. */
  colorRed?: string | null;
  abrirAnadirSubliderAlAbrir?: boolean;
  otpRequerido: boolean;
  /** KAN-190: solo Super Admin puede eliminar por completo (pedido
   * explícito del owner, 2026-08-13 -- antes también podía Supervisor de la
   * Visión en Acción). El backend (fn_estructura_eliminar_casa_de_paz)
   * ya exige además que no tenga datos reales (sin miembros ni
   * reportes/reuniones registradas; líder/sublíder/anfitrión sí puede
   * tener, eso ya no bloquea -- KAN-189). */
  puedeEliminarPorCompleto: boolean;
  puedeTrasladar?: boolean;
  redesDestino?: RedEstructura[];
  onClose: () => void;
}

interface DialogoCargo {
  codigo: CargoCdpCodigo;
  titulo: string;
  exclusivo: boolean;
}

// Bug 2026-10-03: antes sólo leía `e.message` cuando `e instanceof Error`. Los
// errores de supabase-js (rpc/postgREST) son objetos planos { message, code,
// ... }, NO instancias de Error -- así que el mensaje real se descartaba y
// siempre se veía el texto genérico (ocultó la causa del bug de sublíderes).
// Ahora se extrae el message de cualquier objeto que lo tenga, y de los
// errores de Postgres con formato "CODIGO_INTERNO: texto" se muestra sólo el
// texto legible (nunca el código crudo ni mensajes técnicos tipo RLS).
function mensajeDeError(e: unknown): string {
  if (e instanceof Error) return e.message;
  if (e && typeof e === 'object' && 'message' in e && typeof (e as { message: unknown }).message === 'string') {
    return (e as { message: string }).message;
  }
  return '';
}

function manejarErrorCargo(e: unknown, generico: string) {
  const raw = mensajeDeError(e);
  const legible = /^[A-Z_]+:\s*(.+)$/.exec(raw)?.[1];
  toast.error(legible || generico);
}

export function PanelCasaDePazEstructura({ iglesiaId, casaDePaz, colorRed, abrirAnadirSubliderAlAbrir, otpRequerido, puedeEliminarPorCompleto, puedeTrasladar, redesDestino = [], onClose }: Props) {
  const queryClient = useQueryClient();
  // KAN-95: banner superior pintado con el color real de la Red (la CdP no
  // tiene color propio), con el mismo criterio de contraste de texto que ya
  // usa el resto del lienzo (contraste.ts) en vez de un estilo fijo.
  const color = colorRed && colorRed.toUpperCase() !== '#FFFFFF' ? colorRed : COLOR_BANNER_POR_DEFECTO;
  const colorTexto = textoLegibleSobre(color);
  const [dialogoCargo, setDialogoCargo] = useState<DialogoCargo | null>(null);
  const [mostrarDomicilio, setMostrarDomicilio] = useState(false);
  const [mostrarReunion, setMostrarReunion] = useState(false);
  const [mostrarHistorialHorario, setMostrarHistorialHorario] = useState(false);
  const [mostrarHistorialLider, setMostrarHistorialLider] = useState(false);
  const [confirmandoEliminar, setConfirmandoEliminar] = useState(false);
  const [trasladando, setTrasladando] = useState(false);
  const [otpEliminar, setOtpEliminar] = useState('');
  const eliminarCdp = useEliminarCasaDePazEstructura(iglesiaId);
  // KAN-111: reactivar una CdP eliminada por la vía normal (fn_eliminar_cdp)
  // mientras siga dentro del período de gracia configurable.
  const [confirmandoReactivar, setConfirmandoReactivar] = useState(false);
  const [otpReactivar, setOtpReactivar] = useState('');
  const reactivarCdp = useReactivarCasaDePazEstructura(iglesiaId);

  useEffect(() => {
    // Bug real (2026-08-15): el atajo "+ Añadir sublíder" del nodo en el
    // lienzo dispara esto sin pasar por el gate de `casaDePaz.eliminada` de
    // más abajo -- en una CdP cerrada terminaba abriendo el diálogo de
    // todas formas, y el backend rechazaba con CDP_INEXISTENTE, que
    // invitar-lider (edge function) confunde con "ya existe una cuenta".
    if (abrirAnadirSubliderAlAbrir && !casaDePaz.eliminada) {
      setDialogoCargo({ codigo: 'SUBLIDER_CDP', titulo: 'Sublíderes de Casa de Paz', exclusivo: false });
    }
  }, [abrirAnadirSubliderAlAbrir, casaDePaz.id, casaDePaz.eliminada]);

  const { data: cargos = [] } = useCargos();
  const { data: vigentes = [], isLoading: cargandoVigentes } = useCargoVigenteCdp(
    casaDePaz.id,
    dialogoCargo?.codigo ?? 'LIDER_CDP',
  );
  const { data: domicilio } = useDomicilioCdp(casaDePaz.id);
  // El horario (día/hora de reunión) no viene en CasaDePazEstructura. Se lee con
  // fn_cdp_horario_actual (NO fn_mi_cdp_perfil): el perfil exige ser miembro de
  // la CdP y tiraba PERFIL_FUERA_DE_ALCANCE para un admin/pastor que navega el
  // organigrama, así que el horario nunca se mostraba aunque estuviera guardado
  // (bug 2026-10-07). Esta RPC lo deja leer con permiso de constructor.
  const { data: horarioCdp } = useHorarioCdp(casaDePaz.id);
  const diaReunion = horarioCdp?.dia_reunion ?? null;
  const horaReunion = horarioCdp?.hora_reunion ?? null;
  const tieneHorario = diaReunion !== null || !!horaReunion;
  const textoHorario = [
    diaReunion !== null ? DIAS_SEMANA[diaReunion] : null,
    horaReunion ? horaReunion.slice(0, 5) : null,
  ].filter(Boolean).join(' · ');
  const { data: historialHorario = [], isLoading: cargandoHistorialHorario } = useHistorialHorarioCdp(
    casaDePaz.id,
    mostrarHistorialHorario,
  );
  const { data: historialLider = [], isLoading: cargandoHistorialLider } = useHistorialLiderCdp(
    casaDePaz.id,
    mostrarHistorialLider,
  );
  const asignarCargo = useAsignarCargoCdp(iglesiaId);
  const quitarCargo = useQuitarCargoCdp();
  const invitarLider = useInvitarLider();
  const { data: invitacionesLider = [] } = useInvitacionesLider(iglesiaId);
  const invitacionesPendientes = invitacionesLider.filter((inv) => inv.casa_de_paz_id === casaDePaz.id && inv.estado === 'PENDIENTE');
  const reenviarInvitacion = useReenviarInvitacionLider();
  const cancelarInvitacion = useCancelarInvitacionLider();
  const [cancelandoInvitacionId, setCancelandoInvitacionId] = useState<string | null>(null);

  function handleCancelarInvitacion(invitacionId: string) {
    cancelarInvitacion.mutate(invitacionId, {
      onSuccess: () => { toast.success('Invitación cancelada'); setCancelandoInvitacionId(null); void invalidarEstructura(); },
      onError: (e) => { manejarErrorCargo(e, 'No se pudo cancelar'); setCancelandoInvitacionId(null); },
    });
  }

  const lider = casaDePaz.lideres[0];
  const anfitrion = casaDePaz.anfitriones[0];

  // KAN-189: el diálogo de "Eliminar Casa de Paz" nombra al líder y/o
  // sublíder actuales (si existen) en vez de un texto genérico -- el backend
  // ya no bloquea el borrado por tenerlos asignados, así que hay que dejar
  // claro con quién se está usando la acción antes de confirmar.
  const nombreLider = lider ? (lider.nombre || lider.etiqueta) : null;
  const nombresSublideres = casaDePaz.sublideres.map((s) => s.nombre || s.etiqueta);
  const partesAsignadas = [
    nombreLider ? `líder a ${nombreLider}` : null,
    nombresSublideres.length > 0 ? `sublíder a ${nombresSublideres.join(' y ')}` : null,
  ].filter((parte): parte is string => parte !== null);
  const tituloEliminar = partesAsignadas.length > 0
    ? `¿Eliminar esta Casa de Paz? Tiene como ${partesAsignadas.join(' y como ')}.`
    : '¿Eliminar esta Casa de Paz de la base de datos?';

  useEffect(() => {
    if (dialogoCargo || mostrarDomicilio || mostrarReunion || confirmandoEliminar) return;
    const cerrarConEscape = (evento: KeyboardEvent) => {
      if (evento.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', cerrarConEscape);
    return () => window.removeEventListener('keydown', cerrarConEscape);
  }, [onClose, dialogoCargo, mostrarDomicilio, mostrarReunion, confirmandoEliminar]);

  const invalidarEstructura = () => queryClient.invalidateQueries({ queryKey: ['estructura-organizacional', iglesiaId] });

  async function confirmarEliminar() {
    if (otpRequerido && !/^\d{6}$/.test(otpEliminar)) return;
    try {
      await eliminarCdp.mutateAsync({ cdpId: casaDePaz.id, otp: otpEliminar || null });
      toast.success('Casa de Paz eliminada de la base de datos');
      setConfirmandoEliminar(false);
      setOtpEliminar('');
      onClose();
    } catch (e) {
      manejarErrorCargo(e, 'No se pudo eliminar la Casa de Paz');
    }
  }

  async function confirmarReactivar() {
    if (otpRequerido && !/^\d{6}$/.test(otpReactivar)) return;
    try {
      await reactivarCdp.mutateAsync({ cdpId: casaDePaz.id, otp: otpReactivar || null });
      toast.success('Casa de Paz reactivada');
      setConfirmandoReactivar(false);
      setOtpReactivar('');
    } catch (e) {
      manejarErrorCargo(e, 'No se pudo reactivar la Casa de Paz');
    }
  }

  async function handleAsignar(persona: PersonaBusqueda) {
    if (!dialogoCargo) return;
    const cargo = cargos.find((c) => c.codigo === dialogoCargo.codigo);
    if (!cargo) return;
    try {
      const { pendiente } = await asignarCargo.mutateAsync({
        cdpId: casaDePaz.id,
        personaId: persona.id,
        codigo: dialogoCargo.codigo,
        cargoId: cargo.id,
      });
      toast.success(pendiente ? 'Solicitud enviada' : `${persona.nombre_completo} asignado`);
      // KAN-117: aviso por correo a Lider/Sublider de CdP recien designado,
      // mismo mecanismo que ya usa Red (notificarAsignacionCargoRed). No
      // aplica a Anfitrion (no es un cargo de liderazgo) ni cuando la
      // asignacion quedo "pendiente" (solicitud de cambio de Lider sin
      // resolver todavia -- ahi todavia no hay nadie designado a quien avisar).
      if (!pendiente && (dialogoCargo.codigo === 'LIDER_CDP' || dialogoCargo.codigo === 'SUBLIDER_CDP')) {
        notificarAsignacionCargoCdp(casaDePaz.id, persona.id, dialogoCargo.codigo).catch((e) =>
          console.error('No se pudo avisar por correo de la designación', e),
        );
      }
      void invalidarEstructura();
    } catch (e) {
      manejarErrorCargo(e, 'No se pudo asignar el cargo');
    }
  }

  function handleQuitar(id: string) {
    quitarCargo.mutate(id, {
      onSuccess: () => void invalidarEstructura(),
      onError: (e) => manejarErrorCargo(e, 'No se pudo quitar el cargo'),
    });
  }

  // KAN-24x: si el correo ya tenia cuenta con una Persona vinculada, el
  // backend devuelve 409 con personaId/personaNombre -- se lo pasamos a
  // AsignarCargoDialog para que pida confirmacion antes de asignar, en vez
  // de asignar en silencio. Una invitacion nueva de verdad (todavia sin
  // cuenta) sigue avisando por toast.
  async function handleInvitar(correo: string, contrasena?: string, datosPersona?: DatosPersonaDirecta) {
    if (!dialogoCargo) return;
    try {
      const resultado = await invitarLider.mutateAsync(
        { correo, rol: dialogoCargo.codigo as 'LIDER_CDP' | 'SUBLIDER_CDP', redId: null, casaDePazId: casaDePaz.id, contrasena, datosPersona },
      );
      toast.success(
        resultado?.cuentaHuerfanaReparada
          ? contrasena
            ? `${correo} ya tenía una cuenta -- se le asignó la contraseña nueva`
            : `${correo} ya tenía una cuenta -- le mandamos un correo para restablecer su contraseña`
          : datosPersona
            ? `${datosPersona.primerNombre} ${datosPersona.primerApellido} agregado/a con rol asignado`
            : contrasena
              ? `Cuenta creada para ${correo}`
              : `Invitación enviada a ${correo}`
      );
      void invalidarEstructura();
    } catch (e) {
      const { personaId, personaNombre } = e as { personaId?: string; personaNombre?: string };
      if (personaId && personaNombre) return { personaExistente: { id: personaId, nombre: personaNombre } };
      manejarErrorCargo(e, 'No se pudo invitar');
    }
  }

  return (
    <>
      <button
        type="button"
        aria-label="Cerrar detalle de Casa de Paz"
        onClick={() => { if (!dialogoCargo && !mostrarDomicilio && !mostrarReunion) onClose(); }}
        className="absolute inset-0 z-20 cursor-default bg-slate-950/15 backdrop-blur-[1px]"
      />
      <aside className="absolute inset-x-0 bottom-0 z-30 max-h-[90%] overflow-y-auto rounded-t-3xl border border-slate-200 bg-white shadow-2xl sm:inset-y-4 sm:right-4 sm:left-auto sm:w-[380px] sm:max-h-none sm:rounded-3xl">
        <div className="flex justify-center pt-2 pb-1 sm:hidden">
          <div className="h-1.5 w-10 rounded-full bg-slate-300" />
        </div>
        <div className="sticky top-0 z-10 flex items-center justify-between px-5 py-4" style={{ backgroundColor: color }}>
          <div className="min-w-0">
            <p className="text-xs font-semibold tracking-wide uppercase opacity-70" style={{ color: colorTexto }}>Casa de Paz</p>
            {casaDePaz.nombre?.trim() && (
              <p className="truncate text-sm font-bold" style={{ color: colorTexto }}>{casaDePaz.nombre.trim()}</p>
            )}
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Cerrar panel"
            // KAN-63: h-9 w-9 (36px) queda bajo el minimo tactil de 44x44
            // (REQ-MOB-3) -- antes:absolute expande el area de toque real
            // sin agrandar el icono visible, mismo patron ya usado en los
            // botones de zoom/centrar del lienzo (EstructuraOrganizacional.tsx).
            className="relative flex h-9 w-9 shrink-0 cursor-pointer items-center justify-center rounded-xl transition-colors before:absolute before:-inset-1 before:content-[''] hover:bg-black/10"
            style={{ color: colorTexto }}
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {casaDePaz.eliminada ? (
        <div className="space-y-4 p-5">
          <div className="rounded-2xl border border-amber-200 bg-amber-50 p-4">
            <p className="text-sm font-semibold text-amber-800">Esta Casa de Paz fue cerrada</p>
            <p className="mt-1 text-xs text-amber-700">
              Sigue visible (agrisada) mientras dure su período de gracia configurable. Nada se puede modificar hasta reactivarla.
            </p>
          </div>
          <button
            type="button"
            onClick={() => setConfirmandoReactivar(true)}
            className="h-10 w-full cursor-pointer rounded-xl bg-blue-600 text-sm font-semibold text-white hover:bg-blue-700"
          >
            Reactivar Casa de Paz
          </button>
          {puedeEliminarPorCompleto && (
            <button
              type="button"
              onClick={() => setConfirmandoEliminar(true)}
              className="h-9 w-full cursor-pointer rounded-xl text-xs font-semibold text-slate-500 hover:bg-red-50 hover:text-red-600"
            >
              Eliminar Casa de Paz
            </button>
          )}
        </div>
        ) : (
        <div className="space-y-4 p-5">
          <section className="rounded-2xl border border-slate-200 bg-white p-4">
            <div className="flex items-start justify-between gap-3">
              <div className="min-w-0">
                <p className="text-xs font-bold tracking-wide text-slate-500 uppercase">Líder</p>
                <p className="mt-1 truncate text-sm font-semibold text-slate-900">{lider?.etiqueta ?? 'Sin asignar'}</p>
                {lider?.correo && lider.nombre && <p className="truncate text-xs text-slate-500">{lider.correo}</p>}
              </div>
              <button
                type="button"
                onClick={() => setDialogoCargo({ codigo: 'LIDER_CDP', titulo: 'Líder de Casa de Paz', exclusivo: true })}
                className="shrink-0 cursor-pointer rounded-lg border border-blue-200 px-2.5 py-1.5 text-xs font-semibold text-blue-700 hover:bg-blue-50"
              >
                {lider ? 'Editar' : 'Añadir'}
              </button>
            </div>
            {/* 2026-10-03 cascada de acción del líder:
                - invitación real pendiente -> Reenviar invitación (+ restablecer)
                - ya tiene cuenta -> Restablecer contraseña
                - sin cuenta ni invitación -> Dar acceso (crea cuenta 12345678) */}
            {lider && (
              <div className="mt-3 flex items-center justify-end gap-3 border-t border-slate-100 pt-3">
                {lider.invitacionId ? (
                  <>
                    <BotonReenviarInvitacion invitacionId={lider.invitacionId} />
                    {/* KAN-376: a una invitación pendiente también se le puede
                        asignar una contraseña fija sin esperar a que acepte. */}
                    {lider.usuarioId && lider.correo && (
                      <RestablecerContrasenaBoton correo={lider.correo} entidad={{ cdpId: casaDePaz.id, personaId: lider.usuarioId }} />
                    )}
                  </>
                ) : lider.tieneCuenta ? (
                  lider.correo && (
                    <RestablecerContrasenaBoton correo={lider.correo} entidad={{ cdpId: casaDePaz.id, personaId: lider.id }} />
                  )
                ) : (
                  <BotonDarAcceso personaId={lider.id} correo={lider.correo} />
                )}
              </div>
            )}
            {/* 2026-10-04: historial de líderes de esta CdP (cada persona que la
                lideró, desde/hasta cuándo y quién la designó). El dato ya vive
                en casa_de_paz_cargo (fn_cdp_historial_lider). */}
            <div className="mt-3 border-t border-slate-100 pt-2">
              <button
                type="button"
                onClick={() => setMostrarHistorialLider((v) => !v)}
                className="cursor-pointer text-[11px] font-semibold text-slate-500 hover:text-blue-700"
              >
                {mostrarHistorialLider ? 'Ocultar historial' : 'Ver historial de líderes'}
              </button>
              {mostrarHistorialLider && (
                <div className="mt-2">
                  {cargandoHistorialLider ? (
                    <p className="text-[11px] text-slate-400">Cargando…</p>
                  ) : historialLider.length === 0 ? (
                    <p className="text-[11px] text-slate-400">Sin cambios registrados todavía.</p>
                  ) : (
                    <ul className="flex flex-col gap-1.5">
                      {historialLider.map((cambio, i) => (
                        <li key={i} className="text-[11px] text-slate-500">
                          <span className="font-semibold text-slate-700">{cambio.persona_nombre}</span>
                          {cambio.vigente && <span className="ml-1 font-semibold text-green-600">(actual)</span>}
                          {' — desde '}
                          {new Date(cambio.fecha_inicio).toLocaleDateString('es-BO', { day: '2-digit', month: 'short', year: 'numeric' })}
                          {cambio.fecha_fin ? ` hasta ${new Date(cambio.fecha_fin).toLocaleDateString('es-BO', { day: '2-digit', month: 'short', year: 'numeric' })}` : ''}
                          {cambio.designado_por_nombre ? `, designado por ${cambio.designado_por_nombre}` : ''}
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
              )}
            </div>
          </section>

          <section className="rounded-2xl border border-slate-200 bg-white p-4">
            <div className="flex items-start justify-between gap-3">
              <div className="min-w-0">
                <p className="text-xs font-bold tracking-wide text-slate-500 uppercase">Sublíderes</p>
                {casaDePaz.sublideres.length === 0 ? (
                  <p className="mt-1 text-sm text-slate-500">Sin sublíderes todavía.</p>
                ) : (
                  <ul className="mt-1.5 flex flex-col gap-2">
                    {casaDePaz.sublideres.map((sub) => (
                      <li key={sub.id} className="min-w-0">
                        <p className="truncate text-sm text-slate-900">{sub.etiqueta}</p>
                        {/* Correo siempre visible debajo del nombre (como el
                            líder), si lo tiene cargado. */}
                        {sub.correo && <p className="truncate text-xs text-slate-500">{sub.correo}</p>}
                        {/* 2026-10-03 cascada de acción por responsable:
                            - invitación real pendiente -> Reenviar invitación
                            - ya tiene cuenta -> Restablecer contraseña
                            - sin cuenta ni invitación -> Dar acceso (crea cuenta 12345678) */}
                        <div className="mt-0.5 flex items-center justify-end gap-2">
                          {sub.invitacionId ? (
                            <BotonReenviarInvitacion
                              invitacionId={sub.invitacionId}
                              className="relative flex shrink-0 cursor-pointer items-center gap-1 text-[11px] font-semibold text-amber-700 before:absolute before:-inset-2 before:content-[''] hover:text-amber-800 disabled:cursor-not-allowed disabled:opacity-50"
                            />
                          ) : sub.tieneCuenta ? (
                            sub.correo && (
                              <RestablecerContrasenaBoton
                                correo={sub.correo}
                                entidad={{ cdpId: casaDePaz.id, personaId: sub.id }}
                                className="relative shrink-0 cursor-pointer text-[11px] font-semibold text-slate-500 before:absolute before:-inset-2 before:content-[''] hover:text-blue-700"
                              />
                            )
                          ) : (
                            <BotonDarAcceso personaId={sub.id} correo={sub.correo} />
                          )}
                        </div>
                      </li>
                    ))}
                  </ul>
                )}
              </div>
              <button
                type="button"
                onClick={() => setDialogoCargo({ codigo: 'SUBLIDER_CDP', titulo: 'Sublíderes de Casa de Paz', exclusivo: false })}
                className="shrink-0 cursor-pointer rounded-lg border border-blue-200 px-2.5 py-1.5 text-xs font-semibold text-blue-700 hover:bg-blue-50"
              >
                {casaDePaz.sublideres.length > 0 ? 'Editar' : '+ Añadir'}
              </button>
            </div>
          </section>

          <section className="rounded-2xl border border-slate-200 bg-white p-4">
            <div className="flex items-start justify-between gap-3">
              <div className="min-w-0">
                <p className="text-xs font-bold tracking-wide text-slate-500 uppercase">Anfitrión</p>
                <p className="mt-1 truncate text-sm font-semibold text-slate-900">{anfitrion?.etiqueta ?? 'Sin asignar'}</p>
                {anfitrion?.correo && anfitrion.nombre && <p className="truncate text-xs text-slate-500">{anfitrion.correo}</p>}
              </div>
              <button
                type="button"
                onClick={() => setDialogoCargo({ codigo: 'ANFITRION', titulo: 'Anfitrión de Casa de Paz', exclusivo: true })}
                className="shrink-0 cursor-pointer rounded-lg border border-blue-200 px-2.5 py-1.5 text-xs font-semibold text-blue-700 hover:bg-blue-50"
              >
                {anfitrion ? 'Editar' : 'Añadir'}
              </button>
            </div>
            {/* KAN-278: Anfitrión no es un rol de acceso -- no se invita con
                cuenta nueva (ver invitable={} en AsignarCargoDialog más abajo)
                y si esta misma persona tiene cuenta real es por otro cargo
                que sí la otorga, donde ya se ve la acción correspondiente. */}
          </section>

          {invitacionesPendientes.length > 0 && (
            <section className="rounded-2xl border border-amber-200 bg-amber-50 p-4">
              <p className="text-xs font-bold tracking-wide text-amber-700 uppercase">Invitaciones pendientes</p>
              <ul className="mt-2 flex flex-col gap-2">
                {invitacionesPendientes.map((inv) => (
                  <li key={inv.id} className="flex items-center justify-between gap-2 text-sm">
                    <span className="min-w-0 truncate text-amber-800">{inv.correo}</span>
                    {cancelandoInvitacionId === inv.id ? (
                      <span className="flex shrink-0 items-center gap-2 text-xs">
                        <button type="button" onClick={() => setCancelandoInvitacionId(null)} className="relative cursor-pointer font-semibold text-slate-500 before:absolute before:-inset-x-2 before:-inset-y-3.5 before:content-['']">No</button>
                        <button type="button" disabled={cancelarInvitacion.isPending} onClick={() => handleCancelarInvitacion(inv.id)} className="relative cursor-pointer font-semibold text-red-600 before:absolute before:-inset-x-2 before:-inset-y-3.5 before:content-['']">
                          {cancelarInvitacion.isPending ? 'Cancelando...' : 'Sí, cancelar'}
                        </button>
                      </span>
                    ) : (
                      <span className="flex shrink-0 items-center gap-2">
                        <button
                          type="button"
                          disabled={reenviarInvitacion.isPending}
                          onClick={() => reenviarInvitacion.mutate(inv.id, {
                            onSuccess: () => toast.success('Invitación reenviada'),
                            onError: () => toast.error('No se pudo reenviar'),
                          })}
                          className="relative flex cursor-pointer items-center gap-1 text-xs font-semibold text-blue-700 before:absolute before:-inset-x-2 before:-inset-y-3.5 before:content-['']"
                        >
                          <RefreshCw className="h-3 w-3" /> Reenviar
                        </button>
                        <button
                          type="button"
                          onClick={() => setCancelandoInvitacionId(inv.id)}
                          className="relative cursor-pointer text-xs font-semibold text-amber-700 before:absolute before:-inset-x-2 before:-inset-y-3.5 before:content-[''] hover:text-red-600"
                        >
                          Cancelar
                        </button>
                      </span>
                    )}
                  </li>
                ))}
              </ul>
            </section>
          )}

          <section className="rounded-2xl border border-slate-200 bg-white p-4">
            <div className="flex items-start justify-between gap-3">
              <div className="flex min-w-0 items-start gap-2.5">
                <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-blue-50 text-blue-700"><MapPin className="h-4 w-4" /></span>
                <div className="min-w-0">
                  <p className="text-xs font-bold tracking-wide text-slate-500 uppercase">Dirección</p>
                  <p className="mt-1 truncate text-sm text-slate-700">
                    {domicilio ? [domicilio.calle, domicilio.numero, domicilio.zona].filter(Boolean).join(' ') || domicilio.ciudad_nombre : 'Dirección pendiente'}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setMostrarDomicilio(true)}
                className="shrink-0 cursor-pointer rounded-lg border border-blue-200 px-2.5 py-1.5 text-xs font-semibold text-blue-700 hover:bg-blue-50"
              >
                {domicilio ? 'Editar' : 'Añadir'}
              </button>
            </div>
          </section>

          <section className="rounded-2xl border border-slate-200 bg-white p-4">
            <div className="flex items-start justify-between gap-3">
              <div className="flex min-w-0 items-start gap-2.5">
                <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-blue-50 text-blue-700"><CalendarClock className="h-4 w-4" /></span>
                <div className="min-w-0">
                  <p className="text-xs font-bold tracking-wide text-slate-500 uppercase">Horario de reunión</p>
                  <p className="mt-1 truncate text-sm text-slate-700">
                    {tieneHorario ? textoHorario : 'Horario pendiente'}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setMostrarReunion(true)}
                className="shrink-0 cursor-pointer rounded-lg border border-blue-200 px-2.5 py-1.5 text-xs font-semibold text-blue-700 hover:bg-blue-50"
              >
                {tieneHorario ? 'Editar' : 'Añadir'}
              </button>
            </div>
            {/* Historial de cambios de horario (quién y cuándo). El backend
                (fn_cdp_historial_horario) lo crea el equipo de Claude -- si la
                RPC todavía no existe, la query falla y simplemente no se
                muestra nada acá. */}
            <div className="mt-3 border-t border-slate-100 pt-2">
              <button
                type="button"
                onClick={() => setMostrarHistorialHorario((v) => !v)}
                className="cursor-pointer text-[11px] font-semibold text-slate-500 hover:text-blue-700"
              >
                {mostrarHistorialHorario ? 'Ocultar historial' : 'Ver historial de cambios'}
              </button>
              {mostrarHistorialHorario && (
                <div className="mt-2">
                  {cargandoHistorialHorario ? (
                    <p className="text-[11px] text-slate-400">Cargando…</p>
                  ) : historialHorario.length === 0 ? (
                    <p className="text-[11px] text-slate-400">Sin cambios registrados todavía.</p>
                  ) : (
                    <ul className="flex flex-col gap-1.5">
                      {historialHorario.map((cambio, i) => (
                        <li key={i} className="text-[11px] text-slate-500">
                          <span className="font-semibold text-slate-700">
                            {[
                              cambio.dia_reunion !== null ? DIAS_SEMANA[cambio.dia_reunion] : null,
                              cambio.hora_reunion ? cambio.hora_reunion.slice(0, 5) : null,
                            ].filter(Boolean).join(' · ') || 'Sin definir'}
                          </span>
                          {' — '}
                          {cambio.cambiado_por_nombre || 'Alguien'}
                          {', '}
                          {new Date(cambio.fecha_cambio).toLocaleDateString('es-BO', { day: '2-digit', month: 'short', year: 'numeric' })}
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
              )}
            </div>
          </section>

          {puedeEliminarPorCompleto && (
            <button
              type="button"
              onClick={() => setConfirmandoEliminar(true)}
              className="h-9 w-full cursor-pointer rounded-xl text-xs font-semibold text-slate-500 hover:bg-red-50 hover:text-red-600"
            >
              Eliminar Casa de Paz
            </button>
          )}
        </div>
        )}
        {puedeTrasladar && casaDePaz.redId && !casaDePaz.eliminada && (
          <div className="px-5 pb-5"><button type="button" onClick={() => setTrasladando(true)} className="h-9 w-full cursor-pointer rounded-xl text-xs font-semibold text-primary hover:bg-muted">Trasladar a otra red</button></div>
        )}
      </aside>

      {trasladando && <TrasladarCasaDialog open onOpenChange={setTrasladando} casaId={casaDePaz.id} redActualId={casaDePaz.redId} redes={redesDestino} onTrasladada={onClose} />}
      <ConfirmarQuitarDialog
        open={confirmandoEliminar}
        onOpenChange={(abierto) => { setConfirmandoEliminar(abierto); if (!abierto) setOtpEliminar(''); }}
        titulo={tituloEliminar}
        descripcion="Se elimina por completo de la base de datos, junto con sus cargos asignados. No se puede deshacer."
        procesando={eliminarCdp.isPending}
        onConfirmar={() => void confirmarEliminar()}
        textoConfirmar="Sí, eliminar definitivamente"
        textoProcesando="Eliminando…"
        otpRequerido={otpRequerido}
        otp={otpEliminar}
        onOtpChange={setOtpEliminar}
      />

      <ConfirmarQuitarDialog
        open={confirmandoReactivar}
        onOpenChange={(abierto) => { setConfirmandoReactivar(abierto); if (!abierto) setOtpReactivar(''); }}
        titulo="¿Reactivar esta Casa de Paz?"
        descripcion="Vuelve a estar activa como antes de eliminarla."
        procesando={reactivarCdp.isPending}
        onConfirmar={() => void confirmarReactivar()}
        textoConfirmar="Sí, reactivar"
        textoProcesando="Reactivando…"
        otpRequerido={otpRequerido}
        otp={otpReactivar}
        onOtpChange={setOtpReactivar}
      />

      {dialogoCargo && (
        <AsignarCargoDialog
          open
          onOpenChange={(abierto) => !abierto && setDialogoCargo(null)}
          titulo={dialogoCargo.titulo}
          exclusivo={dialogoCargo.exclusivo}
          iglesiaId={iglesiaId}
          cdpId={casaDePaz.id}
          vigentes={vigentes}
          cargandoVigentes={cargandoVigentes}
          asignando={asignarCargo.isPending}
          onAsignar={(persona) => void handleAsignar(persona)}
          onQuitar={handleQuitar}
          quitando={quitarCargo.isPending}
          excluirIdsExtra={dialogoCargo.codigo === 'SUBLIDER_CDP' && lider ? [lider.id] : []}
          invitable={dialogoCargo.codigo === 'LIDER_CDP' || dialogoCargo.codigo === 'SUBLIDER_CDP'}
          permiteContrasenaDirecta={dialogoCargo.codigo === 'LIDER_CDP' || dialogoCargo.codigo === 'SUBLIDER_CDP'}
          invitando={invitarLider.isPending}
          onInvitar={handleInvitar}
          invitacionesPendientes={
            // KAN-376 seguimiento (2026-09-13): antes se sacaba de
            // `invitacionesLider` (fn_listar_invitaciones_lider) -- esa RPC
            // devolvía vacío para invitaciones reales sin causa clara (a
            // pesar de que su lógica de permisos debería incluirlas), aunque
            // `casaDePaz.lideres`/`sublideres` (fn_estructura_listar_invitaciones_red,
            // la misma fuente que ya usan "Reenviar"/"Restablecer contraseña"
            // en esta pantalla) sí las trae bien. Se usa esa fuente
            // confiable en vez de investigar más a fondo la otra RPC.
            (dialogoCargo.codigo === 'LIDER_CDP'
              ? lider && lider.invitacionId && lider.correo ? [{ id: lider.invitacionId, correo: lider.correo }] : []
              : dialogoCargo.codigo === 'SUBLIDER_CDP'
                ? casaDePaz.sublideres
                    .filter((s): s is typeof s & { invitacionId: string; correo: string } => !!s.invitacionId && !!s.correo)
                    .map((s) => ({ id: s.invitacionId, correo: s.correo }))
                : [])
          }
          onCancelarInvitacion={handleCancelarInvitacion}
          cancelandoInvitacion={cancelarInvitacion.isPending}
        />
      )}

      {mostrarDomicilio && (
        <DomicilioAnfitrionDialog
          open
          onOpenChange={setMostrarDomicilio}
          cdpId={casaDePaz.id}
          iglesiaId={iglesiaId}
          domicilio={domicilio}
        />
      )}

      {mostrarReunion && (
        <EditarReunionCdpDialog
          open
          onOpenChange={setMostrarReunion}
          cdpId={casaDePaz.id}
          diaReunion={diaReunion}
          horaReunion={horaReunion}
          conHistorial
        />
      )}
    </>
  );
}
