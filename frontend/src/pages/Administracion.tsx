import { useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { toast } from 'sonner';
import { Building2, ChevronDown, Church, Database, GraduationCap, IdCard, KeyRound, MoreVertical, Network, Plus, RadioTower, RotateCcw, ShieldCheck, UserCog, Users } from 'lucide-react';
import { ROUTES, rutaEstructuraOrganizacional } from '@/utils/constants';
import { obtenerUrlBase } from '@/utils/app-url';
import { solicitarRecuperacionContrasena } from '@/services/auth.service';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Skeleton } from '@/components/ui/skeleton';
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu';
import { TarjetaHeader } from '@/components/shared/SeccionPerfil';
import { ConfirmarCambioDialog } from '@/components/shared/ConfirmarCambioDialog';
import { GraduarIglesiaDialog } from '@/components/shared/GraduarIglesiaDialog';
import { AZUL, AMBAR, MARINO, MORADO, TEAL, KpiMosaico } from '@/components/dashboard/DashboardUI';
import {
  useIglesiasTodas,
  useUsuarios,
  useCrearIglesia,
  useActualizarIglesia,
  useToggleIglesiaActiva,
  useEliminarIglesia,
  useInvitarUsuario,
  useAsignarUsuarioExistente,
  useActualizarUsuarioRol,
  useToggleUsuarioRol,
  useEliminarCuentaUsuario,
  useDashboardSuperAdmin,
  useGraduarIglesiaHija,
} from '@/hooks/useAdmin';
import { CrearIglesiaDialog } from '@/components/admin/CrearIglesiaDialog';
import { EditarIglesiaDialog } from '@/components/admin/EditarIglesiaDialog';
import { InvitarUsuarioDialog } from '@/components/admin/InvitarUsuarioDialog';
import { EditarUsuarioDialog } from '@/components/admin/EditarUsuarioDialog';
import type { RolSistema } from '@/types/auth.types';
import type { IglesiaAdmin, UsuarioListado } from '@/types/admin.types';

const NOMBRE_ROL_CORTO: Record<RolSistema, string> = {
  SUPER_ADMIN: 'Super Admin',
  PASTOR: 'Pastor',
  SUPERVISOR_VISION_ACCION: 'Supervisor',
  LIDER_RED: 'Líder de Red',
  LIDER_CDP: 'Líder de CdP',
  SUBLIDER_CDP: 'Sublíder de CdP',
};

// Mismo limite que InvitarUsuarioDialog (owner, 2026-07-19 -- "acotar Super
// Admin"): Lider de Red/CdP/Sublider se gestionan desde Casas de Paz, nunca
// desde aca. Se listan igual (para que el panorama sea completo) pero sin
// acciones de edicion/remocion -- fn_actualizar_usuario_rol/fn_toggle_usuario_rol
// tambien lo rechazan del lado del backend.
const ROLES_GESTIONABLES_DESDE_ADMIN: RolSistema[] = ['SUPER_ADMIN', 'PASTOR', 'SUPERVISOR_VISION_ACCION'];

// KAN-254 (segunda vuelta, pedido explícito del owner): agrupar por rol ya
// no alcanzaba -- con muchas iglesias, un solo grupo (ej. Pastor) vuelve a
// ser una lista larga. Los grupos pasan a pestañas (una sola lista visible a
// la vez) y, dentro de la pestaña activa, se pagina de a PAGE_SIZE_USUARIOS.
const PAGE_SIZE_USUARIOS = 8;

// KAN-254 (pedido del owner): la sección "Usuarios" mostraba una sola lista
// plana ordenada por correo (fn_listar_usuarios) mezclando Super Admin,
// Pastor y Supervisor de las 20+ iglesias sin ninguna separación visual --
// se leía como "una pared de correos". Se agrupa por rol (mismo orden que
// ROLES_GESTIONABLES_DESDE_ADMIN) con un color/ícono propio por grupo, y el
// correo pasa a texto secundario -- la iglesia (o "Plataforma" para Super
// Admin, que no tiene una) es lo que de verdad distingue una fila de otra
// dentro de un mismo grupo.
const ROL_COLOR: Record<'SUPER_ADMIN' | 'PASTOR' | 'SUPERVISOR_VISION_ACCION', string> = {
  SUPER_ADMIN: MARINO,
  PASTOR: AZUL,
  SUPERVISOR_VISION_ACCION: MORADO,
};
const ROL_ICON: Record<'SUPER_ADMIN' | 'PASTOR' | 'SUPERVISOR_VISION_ACCION', typeof ShieldCheck> = {
  SUPER_ADMIN: ShieldCheck,
  PASTOR: Church,
  SUPERVISOR_VISION_ACCION: UserCog,
};

interface ConfirmarIglesia {
  iglesia: IglesiaAdmin;
  accion: 'suspender' | 'reactivar' | 'eliminar';
}

interface GrupoIglesias {
  raiz: IglesiaAdmin;
  filas: { iglesia: IglesiaAdmin; nivel: number }[];
}

function agruparIglesiasJerarquicamente(iglesias: IglesiaAdmin[]): GrupoIglesias[] {
  const porId = new Map(iglesias.map((iglesia) => [iglesia.id, iglesia]));
  const hijasPorPadre = new Map<string, IglesiaAdmin[]>();
  const ordenar = (a: IglesiaAdmin, b: IglesiaAdmin) => a.nombre.localeCompare(b.nombre, 'es');

  for (const iglesia of iglesias) {
    if (!iglesia.iglesia_padre_id || !porId.has(iglesia.iglesia_padre_id)) continue;
    const hijas = hijasPorPadre.get(iglesia.iglesia_padre_id) ?? [];
    hijas.push(iglesia);
    hijasPorPadre.set(iglesia.iglesia_padre_id, hijas);
  }
  for (const hijas of hijasPorPadre.values()) hijas.sort(ordenar);

  const visitadas = new Set<string>();
  const crearGrupo = (raiz: IglesiaAdmin): GrupoIglesias => {
    const filas: GrupoIglesias['filas'] = [];
    const recorrer = (iglesia: IglesiaAdmin, nivel: number) => {
      if (visitadas.has(iglesia.id)) return;
      visitadas.add(iglesia.id);
      filas.push({ iglesia, nivel });
      for (const hija of hijasPorPadre.get(iglesia.id) ?? []) recorrer(hija, nivel + 1);
    };
    recorrer(raiz, 0);
    return { raiz, filas };
  };

  const raices = iglesias
    .filter((iglesia) => !iglesia.iglesia_padre_id || !porId.has(iglesia.iglesia_padre_id))
    .sort(ordenar);
  const grupos = raices.map(crearGrupo);

  // Defensa ante datos heredados con ciclos: ninguna iglesia desaparece de la UI.
  for (const iglesia of [...iglesias].sort(ordenar)) {
    if (!visitadas.has(iglesia.id)) grupos.push(crearGrupo(iglesia));
  }
  return grupos;
}

export function Administracion() {
  const navigate = useNavigate();
  const [mostrarCrearIglesia, setMostrarCrearIglesia] = useState(false);
  const [mostrarInvitar, setMostrarInvitar] = useState(false);
  const [iglesiaEditar, setIglesiaEditar] = useState<IglesiaAdmin | null>(null);
  const [iglesiasContraidas, setIglesiasContraidas] = useState<Set<string>>(() => new Set());
  const [confirmarIglesia, setConfirmarIglesia] = useState<ConfirmarIglesia | null>(null);
  // KAN-387: iglesia sobre la que se está por graduar/revertir tipo SATELITE<->HIJA.
  const [graduarIglesia, setGraduarIglesia] = useState<IglesiaAdmin | null>(null);
  const [usuarioEditar, setUsuarioEditar] = useState<UsuarioListado | null>(null);
  const [usuarioRemover, setUsuarioRemover] = useState<UsuarioListado | null>(null);
  const [usuarioEliminar, setUsuarioEliminar] = useState<UsuarioListado | null>(null);
  // KAN-155: al crear una iglesia, si el owner elige "Asignar Pastor ahora"
  // se reabre InvitarUsuarioDialog preconfigurado en vez de reinventar el
  // buscar/invitar acá -- reusa su propio paso de confirmación de 6 dígitos.
  const [iglesiaParaAsignarPastor, setIglesiaParaAsignarPastor] = useState<{ id: string; nombre: string } | null>(null);

  const { data: iglesias = [], isLoading: cargandoIglesias } = useIglesiasTodas();
  const gruposIglesias = agruparIglesiasJerarquicamente(iglesias);
  const { data: usuarios = [], isLoading: cargandoUsuarios } = useUsuarios(undefined);
  // KAN-155: nombre del Pastor por iglesia, para mostrarlo discreto al lado
  // del nombre en la lista -- ya viene en fn_listar_usuarios, no hace falta
  // una query nueva.
  const pastorPorIglesiaId = useMemo(() => {
    const mapa = new Map<string, string>();
    for (const u of usuarios) {
      if (u.rol === 'PASTOR' && u.iglesia_id) mapa.set(u.iglesia_id, u.persona_nombre || u.correo);
    }
    return mapa;
  }, [usuarios]);
  const usuariosPorRol = useMemo(() => {
    const grupos = new Map<RolSistema, UsuarioListado[]>();
    for (const u of usuarios) {
      const lista = grupos.get(u.rol);
      if (lista) lista.push(u);
      else grupos.set(u.rol, [u]);
    }
    return ROLES_GESTIONABLES_DESDE_ADMIN
      .map((rol) => ({ rol, lista: grupos.get(rol) ?? [] }))
      .filter((grupo) => grupo.lista.length > 0);
  }, [usuarios]);
  const [rolActivoUsuarios, setRolActivoUsuarios] = useState<RolSistema>('SUPER_ADMIN');
  const [paginaUsuarios, setPaginaUsuarios] = useState(1);
  const grupoActivoUsuarios = usuariosPorRol.find((g) => g.rol === rolActivoUsuarios) ?? usuariosPorRol[0];
  const totalPaginasUsuarios = grupoActivoUsuarios ? Math.max(1, Math.ceil(grupoActivoUsuarios.lista.length / PAGE_SIZE_USUARIOS)) : 1;
  const paginaUsuariosActual = Math.min(paginaUsuarios, totalPaginasUsuarios);
  const usuariosPagina = grupoActivoUsuarios
    ? grupoActivoUsuarios.lista.slice((paginaUsuariosActual - 1) * PAGE_SIZE_USUARIOS, paginaUsuariosActual * PAGE_SIZE_USUARIOS)
    : [];
  const { data: panorama, isLoading: cargandoPanorama } = useDashboardSuperAdmin();
  const crearIglesia = useCrearIglesia();
  const actualizarIglesia = useActualizarIglesia();
  const toggleIglesiaActiva = useToggleIglesiaActiva();
  const eliminarIglesia = useEliminarIglesia();
  const invitarUsuario = useInvitarUsuario();
  const asignarUsuarioExistente = useAsignarUsuarioExistente();
  const actualizarUsuarioRol = useActualizarUsuarioRol();
  const toggleUsuarioRol = useToggleUsuarioRol();
  const eliminarCuentaUsuario = useEliminarCuentaUsuario();
  const graduarIglesiaHija = useGraduarIglesiaHija();

  function manejarError(e: unknown, generico: string) {
    const error = e as { message?: string } | null;
    const mensaje = typeof error?.message === 'string' ? error.message : '';
    if (mensaje.includes('PIN_INCORRECTO')) {
      toast.error('El código es incorrecto o expiró');
    } else if (mensaje.includes('email_exists') || mensaje.includes('Ya existe una cuenta')) {
      toast.error(mensaje);
    } else if (mensaje.includes('ULTIMO_SUPER_ADMIN')) {
      toast.error('No se puede quitar al único Super Admin del sistema');
    } else if (mensaje.includes('ROL_AUTOMODIFICACION')) {
      toast.error('No podés modificar tu propio cargo');
    } else if (mensaje.includes('SUPER_ADMIN_SOLO_PRINCIPAL')) {
      toast.error('Solo el Super Admin principal puede crear, editar o quitar a otro Super Admin');
    } else if (mensaje.includes('IGLESIA_CON_REDES_ACTIVAS') || mensaje.includes('IGLESIA_CON_HIJAS')) {
      toast.error('Esta iglesia tiene estructura vigente; reasignala antes de eliminar');
    } else if (mensaje.includes('USUARIO_FUERA_DE_ALCANCE')) {
      toast.error('Los cargos de Red y Casa de Paz se gestionan desde Casas de Paz');
    } else if (mensaje.includes('GRADUAR_SIN_PERMISO')) {
      toast.error('Se requiere ser Pastor de la iglesia madre o Super Admin');
    } else if (mensaje.includes('GRADUAR_ESTADO_INVALIDO') || mensaje.includes('REVERTIR_ESTADO_INVALIDO')) {
      toast.error('El tipo de esta iglesia ya cambió -- recargá e intentá de nuevo');
    } else {
      toast.error(mensaje || generico);
    }
  }

  function manejarRestablecerContrasena(correo: string) {
    solicitarRecuperacionContrasena(correo, `${obtenerUrlBase()}${ROUTES.COMPLETAR_CUENTA}`)
      .then(() => toast.success(`Enlace para cambiar la contraseña enviado a ${correo}`))
      .catch(() => toast.error('No se pudo enviar el enlace'));
  }

  function tituloConfirmarIglesia(c: ConfirmarIglesia) {
    if (c.accion === 'eliminar') return `Eliminar ${c.iglesia.nombre}`;
    if (c.accion === 'suspender') return `Suspender ${c.iglesia.nombre}`;
    return `Reactivar ${c.iglesia.nombre}`;
  }

  function confirmarAccionIglesia(_motivo: string, pin?: string) {
    if (!confirmarIglesia) return;
    const { iglesia, accion } = confirmarIglesia;
    if (accion === 'eliminar') {
      eliminarIglesia.mutate(
        { iglesiaId: iglesia.id, pin },
        {
          onSuccess: () => { toast.success('Iglesia eliminada'); setConfirmarIglesia(null); },
          onError: (e) => manejarError(e, 'No se pudo eliminar la iglesia'),
        }
      );
    } else {
      toggleIglesiaActiva.mutate(
        { iglesiaId: iglesia.id, activa: accion === 'reactivar', pin },
        {
          onSuccess: () => { toast.success(accion === 'reactivar' ? 'Iglesia reactivada' : 'Iglesia suspendida'); setConfirmarIglesia(null); },
          onError: (e) => manejarError(e, 'No se pudo actualizar la iglesia'),
        }
      );
    }
  }

  return (
    <div className="flex flex-col gap-4">
      <div>
        <h1 className="text-xl font-semibold text-white">Panorama general</h1>
        <p className="text-sm text-white/50">
          Indicadores generales del sistema. Sin datos operativos de ninguna iglesia en particular.
        </p>
      </div>

      {cargandoPanorama || !panorama ? (
        <div className="flex flex-col gap-4">
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            {Array.from({ length: 4 }).map((_, i) => <Skeleton key={i} className="h-16 w-full rounded-2xl bg-white/5" />)}
          </div>
          <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
            {Array.from({ length: 2 }).map((_, i) => <Skeleton key={i} className="h-48 w-full rounded-2xl bg-white/5" />)}
          </div>
        </div>
      ) : (
        <>
          {/* KPIs minimalistas: en fila angosta (compact), sin ocupar tanto lugar. */}
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <KpiMosaico compact label="Iglesias" icon={Building2} color={MARINO}>{panorama.iglesias.length}</KpiMosaico>
            <KpiMosaico compact label="Personas" icon={Users} color={AZUL}>{panorama.crecimiento.total_personas}</KpiMosaico>
            <KpiMosaico compact label="Cuentas" icon={IdCard} color={TEAL} sub={`${panorama.cuentas.nunca_inicio_sesion} nunca iniciaron sesión`}>
              {panorama.cuentas.total}
            </KpiMosaico>
            <KpiMosaico compact label="Tamaño BD" icon={Database} color={AMBAR}>{`${panorama.salud_bd.tamano_mb} MB`}</KpiMosaico>
          </div>

          {/* "Crecimiento de personas" y "Resumen por iglesia" removidos a pedido
              del owner (2026-08-03) -- no se necesitaban acá. */}
          <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
            <section className="overflow-hidden rounded-2xl border border-white/10 bg-white/[0.04]">
              <TarjetaHeader
                oscuro
                icon={UserCog}
                color={TEAL}
                titulo="Cuentas por rol"
                descripcion={`${panorama.cuentas.sin_persona_vinculada} sin persona vinculada todavía.`}
                accion={
                  panorama.cuentas.sin_persona_vinculada > 0 && (
                    <Button
                      size="sm"
                      variant="outline"
                      className="border-white/15 bg-transparent text-white hover:bg-white/10"
                      onClick={() => navigate(ROUTES.CUENTAS_HUERFANAS)}
                    >
                      Ver
                    </Button>
                  )
                }
              />
              <div className="flex flex-col gap-1.5 p-5">
                {panorama.cuentas.por_rol.map((r) => (
                  <div key={r.rol} className="flex items-center justify-between text-sm">
                    <span className="text-white/50">{NOMBRE_ROL_CORTO[r.rol]}</span>
                    <span className="font-medium text-white">{r.cantidad}</span>
                  </div>
                ))}
              </div>
            </section>

            <section className="overflow-hidden rounded-2xl border border-white/10 bg-white/[0.04]">
              <TarjetaHeader
                oscuro
                icon={ShieldCheck}
                color={AMBAR}
                titulo="Salud de la base de datos"
                descripcion={`RLS en ${panorama.salud_bd.rls_cobertura.con_rls}/${panorama.salud_bd.rls_cobertura.total} tablas${
                  panorama.salud_bd.super_admin_con_rol_operativo > 0
                    ? ` · ⚠ ${panorama.salud_bd.super_admin_con_rol_operativo} Super Admin con rol operativo`
                    : ''
                }`}
              />
              <div className="flex flex-col gap-1.5 p-5">
                {panorama.salud_bd.tablas_mas_grandes.map((t) => (
                  <div key={t.tabla} className="flex items-center justify-between text-sm">
                    <span className="text-white/50">{t.tabla}</span>
                    <span className="font-medium text-white">{t.mb} MB</span>
                  </div>
                ))}
              </div>
            </section>
          </div>
        </>
      )}

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <section className="overflow-hidden rounded-2xl border border-white/10 bg-white/[0.04]">
          <TarjetaHeader
            oscuro
            icon={Building2}
            color={MARINO}
            titulo="Iglesias"
            descripcion="Todas las iglesias registradas en el sistema."
            accion={
              <Button size="sm" className="gap-1.5" onClick={() => setMostrarCrearIglesia(true)}>
                <Plus className="h-4 w-4" />
                Iglesia
              </Button>
            }
          />
          <div className="flex flex-col gap-2 p-5">
            {cargandoIglesias && <Skeleton className="h-24 w-full rounded-2xl bg-white/5" />}
            {!cargandoIglesias && iglesias.length === 0 && (
              <p className="text-sm text-white/50">Todavía no hay iglesias.</p>
            )}
            {gruposIglesias.map((grupo) => (
              <div key={grupo.raiz.id} className="overflow-hidden rounded-2xl border border-white/20 bg-white/[0.02]">
                {grupo.filas
                  .filter(({ nivel }) => nivel === 0 || !iglesiasContraidas.has(grupo.raiz.id))
                  .map(({ iglesia: i, nivel }, indice) => (
                  <div key={i.id} className={`flex items-stretch ${indice > 0 ? 'border-t border-white/10' : ''}`}>
                    <button
                      type="button"
                      onClick={() => navigate(rutaEstructuraOrganizacional(i.id))}
                      className="group flex min-w-0 flex-1 cursor-pointer items-center gap-3 py-3 pr-2 text-left transition-colors hover:bg-white/5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-white/70"
                      style={{ paddingLeft: `${16 + nivel * 22}px` }}
                      aria-label={`Abrir Constructor de ${i.nombre}`}
                    >
                      {nivel > 0 && (
                        <span aria-hidden="true" className="shrink-0 font-mono text-sm text-white/35">└─</span>
                      )}
                      <span
                        role="img"
                        aria-label={!i.iglesia_padre_id ? 'Iglesia madre' : i.tipo === 'SATELITE' ? 'Iglesia satélite' : 'Iglesia hija'}
                        title={!i.iglesia_padre_id ? 'Iglesia madre' : i.tipo === 'SATELITE' ? 'Iglesia satélite' : 'Iglesia hija'}
                        className="shrink-0 text-white/30 transition-colors group-hover:text-white/70"
                      >
                        {!i.iglesia_padre_id ? (
                          <Church className="h-4 w-4" aria-hidden="true" />
                        ) : i.tipo === 'SATELITE' ? (
                          <RadioTower className="h-4 w-4" aria-hidden="true" />
                        ) : (
                          <Building2 className="h-4 w-4" aria-hidden="true" />
                        )}
                      </span>
                      <span className="min-w-0 flex-1">
                        <span className="flex min-w-0 items-center gap-2">
                          <span className="truncate font-medium text-white">{i.nombre}</span>
                          {nivel > 0 && (
                            <span className="shrink-0 rounded-full border border-white/15 px-2 py-0.5 text-[10px] font-medium uppercase tracking-wide text-white/50">
                              {i.tipo === 'SATELITE' ? 'Satélite' : 'Hija'}
                            </span>
                          )}
                        </span>
                        <span className="block truncate text-sm text-white/50">
                          {i.ciudad}
                          {pastorPorIglesiaId.has(i.id) && (
                            <span className="text-white/30"> · {pastorPorIglesiaId.get(i.id)}</span>
                          )}
                        </span>
                      </span>
                      {!i.activo && <Badge variant="outline" className="border-white/20 text-white/70">Inactiva</Badge>}
                    </button>
                    <div className="flex shrink-0 items-center gap-1 pr-2">
                      {indice === 0 && grupo.filas.length > 1 && (
                        <Button
                          type="button"
                          variant="ghost"
                          size="icon-sm"
                          aria-label={`${iglesiasContraidas.has(grupo.raiz.id) ? 'Expandir' : 'Contraer'} iglesias dependientes de ${grupo.raiz.nombre}`}
                          aria-expanded={!iglesiasContraidas.has(grupo.raiz.id)}
                          title={iglesiasContraidas.has(grupo.raiz.id) ? 'Expandir iglesias' : 'Contraer iglesias'}
                          className="cursor-pointer text-white/50 hover:bg-white/10 hover:text-white"
                          onClick={() => {
                            setIglesiasContraidas((actuales) => {
                              const siguientes = new Set(actuales);
                              if (siguientes.has(grupo.raiz.id)) siguientes.delete(grupo.raiz.id);
                              else siguientes.add(grupo.raiz.id);
                              return siguientes;
                            });
                          }}
                        >
                          <ChevronDown
                            aria-hidden="true"
                            className={`h-4 w-4 transition-transform ${iglesiasContraidas.has(grupo.raiz.id) ? '-rotate-90' : ''}`}
                          />
                        </Button>
                      )}
                      <DropdownMenu>
                        <DropdownMenuTrigger asChild>
                          <Button
                            variant="ghost"
                            size="icon-sm"
                            aria-label={`Acciones de ${i.nombre}`}
                            className="text-white/60 hover:bg-white/10 hover:text-white"
                          >
                            <MoreVertical className="h-4 w-4" />
                          </Button>
                        </DropdownMenuTrigger>
                        <DropdownMenuContent align="end" className="border border-white/10 bg-[#0a0e1a] text-white">
                          <DropdownMenuItem onSelect={() => navigate(rutaEstructuraOrganizacional(i.id))} className="focus:bg-white/10 focus:text-white">
                            <Network className="h-4 w-4" /> Constructor
                          </DropdownMenuItem>
                          <DropdownMenuItem onSelect={() => setIglesiaEditar(i)} className="focus:bg-white/10 focus:text-white">Editar</DropdownMenuItem>
                          {/* KAN-387: solo tiene sentido para una iglesia con madre (hija/satélite). */}
                          {i.iglesia_padre_id && (
                            <DropdownMenuItem onSelect={() => setGraduarIglesia(i)} className="gap-1.5 focus:bg-white/10 focus:text-white">
                              {i.tipo === 'SATELITE' ? (
                                <><GraduationCap className="h-3.5 w-3.5" /> Graduar a Hija</>
                              ) : (
                                <><RotateCcw className="h-3.5 w-3.5" /> Volver a Satélite</>
                              )}
                            </DropdownMenuItem>
                          )}
                          <DropdownMenuItem onSelect={() => setConfirmarIglesia({ iglesia: i, accion: i.activo ? 'suspender' : 'reactivar' })} className="focus:bg-white/10 focus:text-white">
                            {i.activo ? 'Suspender' : 'Reactivar'}
                          </DropdownMenuItem>
                          <DropdownMenuItem
                            onSelect={() => setConfirmarIglesia({ iglesia: i, accion: 'eliminar' })}
                            className="text-destructive focus:bg-destructive/20 focus:text-destructive"
                          >
                            Eliminar
                          </DropdownMenuItem>
                        </DropdownMenuContent>
                      </DropdownMenu>
                    </div>
                  </div>
                  ))}
              </div>
            ))}
          </div>
        </section>

        <section className="overflow-hidden rounded-2xl border border-white/10 bg-white/[0.04]">
          <TarjetaHeader
            oscuro
            icon={Users}
            color={TEAL}
            titulo="Usuarios"
            descripcion="Cuentas con acceso al sistema."
            accion={
              <Button size="sm" className="gap-1.5" onClick={() => setMostrarInvitar(true)}>
                <Plus className="h-4 w-4" />
                Agregar
              </Button>
            }
          />
          <div className="flex flex-col gap-4 p-5">
            {cargandoUsuarios && <Skeleton className="h-24 w-full rounded-2xl bg-white/5" />}
            {!cargandoUsuarios && usuarios.length === 0 && (
              <p className="text-sm text-white/50">Todavía no hay usuarios.</p>
            )}

            {usuariosPorRol.length > 1 && (
              <div className="flex flex-wrap gap-1.5 rounded-xl border border-white/10 bg-white/[0.03] p-1.5">
                {usuariosPorRol.map(({ rol, lista }) => {
                  const color = ROL_COLOR[rol as 'SUPER_ADMIN' | 'PASTOR' | 'SUPERVISOR_VISION_ACCION'];
                  const IconoRol = ROL_ICON[rol as 'SUPER_ADMIN' | 'PASTOR' | 'SUPERVISOR_VISION_ACCION'];
                  const activo = rol === grupoActivoUsuarios?.rol;
                  return (
                    <button
                      key={rol}
                      type="button"
                      onClick={() => { setRolActivoUsuarios(rol); setPaginaUsuarios(1); }}
                      className={`flex cursor-pointer items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition-colors ${
                        activo ? 'bg-white/10 text-white' : 'text-white/50 hover:text-white/80'
                      }`}
                    >
                      <IconoRol className="h-3.5 w-3.5" style={activo ? { color } : undefined} />
                      {NOMBRE_ROL_CORTO[rol]}
                      <span
                        className="rounded-full px-1.5 py-0.5 text-[10px]"
                        style={activo ? { backgroundColor: `color-mix(in oklab, ${color} 25%, transparent)`, color } : { backgroundColor: 'rgba(255,255,255,0.08)' }}
                      >
                        {lista.length}
                      </span>
                    </button>
                  );
                })}
              </div>
            )}

            {grupoActivoUsuarios && (() => {
              const color = ROL_COLOR[grupoActivoUsuarios.rol as 'SUPER_ADMIN' | 'PASTOR' | 'SUPERVISOR_VISION_ACCION'];
              return (
                <div className="flex flex-col gap-1.5">
                  {usuariosPagina.map((u) => (
                    <div key={u.usuario_rol_id} className="flex items-center justify-between gap-2 rounded-xl border border-white/10 px-4 py-2.5">
                      <div className="flex min-w-0 items-center gap-3">
                        <span
                          className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-xs font-semibold uppercase"
                          style={{ backgroundColor: `color-mix(in oklab, ${color} 20%, transparent)`, color }}
                        >
                          {(u.persona_nombre || u.correo).trim().slice(0, 1)}
                        </span>
                        <div className="min-w-0">
                          <p className="truncate text-sm font-medium text-white">
                            {u.iglesia_nombre ?? 'Plataforma'}
                            {u.rol === 'SUPER_ADMIN' && (
                              <span className="ml-1.5 rounded-full border border-white/15 px-1.5 py-0.5 text-[10px] font-medium uppercase tracking-wide text-white/50">
                                {u.es_principal ? 'Principal' : 'Secundario'}
                              </span>
                            )}
                          </p>
                          <p className="truncate text-xs text-white/50">{u.correo}</p>
                          {!u.persona_nombre && (
                            <span className="mt-0.5 inline-block rounded-full bg-amber-500/15 px-1.5 py-0.5 text-[10px] font-medium text-amber-300">
                              Sin persona vinculada
                            </span>
                          )}
                        </div>
                      </div>
                      {ROLES_GESTIONABLES_DESDE_ADMIN.includes(u.rol) && (
                        <DropdownMenu>
                          <DropdownMenuTrigger asChild>
                            <Button variant="ghost" size="icon-sm" className="shrink-0 text-white/60 hover:bg-white/10 hover:text-white" aria-label="Acciones">
                              <MoreVertical className="h-4 w-4" />
                            </Button>
                          </DropdownMenuTrigger>
                          <DropdownMenuContent align="end" className="border border-white/10 bg-[#0a0e1a] text-white">
                            <DropdownMenuItem onSelect={() => navigate('/depuracion/accesos', { state: { correoDepuracion: u.correo } })} className="focus:bg-white/10 focus:text-white">
                              Asignar Depuración
                            </DropdownMenuItem>
                            <DropdownMenuItem onSelect={() => setUsuarioEditar(u)} className="focus:bg-white/10 focus:text-white">Editar cargo</DropdownMenuItem>
                            <DropdownMenuItem onSelect={() => manejarRestablecerContrasena(u.correo)} className="gap-1.5 focus:bg-white/10 focus:text-white">
                              <KeyRound className="h-3.5 w-3.5" /> Restablecer contraseña
                            </DropdownMenuItem>
                            <DropdownMenuItem onSelect={() => setUsuarioRemover(u)} className="text-destructive focus:bg-destructive/20 focus:text-destructive">
                              Remover cargo
                            </DropdownMenuItem>
                            <DropdownMenuItem onSelect={() => setUsuarioEliminar(u)} className="text-destructive focus:bg-destructive/20 focus:text-destructive">
                              Eliminar cuenta
                            </DropdownMenuItem>
                          </DropdownMenuContent>
                        </DropdownMenu>
                      )}
                    </div>
                  ))}

                  {totalPaginasUsuarios > 1 && (
                    <div className="mt-1 flex items-center justify-between px-0.5">
                      <button
                        type="button"
                        disabled={paginaUsuariosActual <= 1}
                        onClick={() => setPaginaUsuarios((p) => Math.max(1, p - 1))}
                        className="cursor-pointer rounded-lg px-2.5 py-1.5 text-xs font-semibold text-white/60 hover:bg-white/10 hover:text-white disabled:cursor-not-allowed disabled:opacity-30 disabled:hover:bg-transparent"
                      >
                        Anterior
                      </button>
                      <span className="text-xs text-white/40">Página {paginaUsuariosActual} de {totalPaginasUsuarios}</span>
                      <button
                        type="button"
                        disabled={paginaUsuariosActual >= totalPaginasUsuarios}
                        onClick={() => setPaginaUsuarios((p) => Math.min(totalPaginasUsuarios, p + 1))}
                        className="cursor-pointer rounded-lg px-2.5 py-1.5 text-xs font-semibold text-white/60 hover:bg-white/10 hover:text-white disabled:cursor-not-allowed disabled:opacity-30 disabled:hover:bg-transparent"
                      >
                        Siguiente
                      </button>
                    </div>
                  )}
                </div>
              );
            })()}
          </div>
        </section>
      </div>

      <CrearIglesiaDialog
        open={mostrarCrearIglesia}
        onOpenChange={setMostrarCrearIglesia}
        iglesias={iglesias}
        creando={crearIglesia.isPending}
        oscuro
        onCrear={async (sufijo, ciudad, iglesiaPadreId, tipo, pastorUsuarioId, pastorCorreoNuevo, pin) => {
          try {
            const resultado = await crearIglesia.mutateAsync({
              sufijo, ciudad, iglesiaPadreId, tipo, pastorUsuarioId, pastorCorreoNuevo, pin,
            });
            if (resultado.error) {
              toast.info(resultado.error);
            } else {
              toast.success('Iglesia creada');
            }
            return resultado;
          } catch (e) {
            manejarError(e, 'No se pudo crear la iglesia');
            throw e;
          }
        }}
        onIglesiaCreada={(iglesiaId, nombre) => {
          setIglesiaParaAsignarPastor({ id: iglesiaId, nombre });
          setMostrarInvitar(true);
        }}
      />

      <EditarIglesiaDialog
        open={!!iglesiaEditar}
        onOpenChange={(abierto) => !abierto && setIglesiaEditar(null)}
        iglesia={iglesiaEditar}
        guardando={actualizarIglesia.isPending}
        oscuro
        onGuardar={(sufijo, ciudad, correo, pin) => {
          if (!iglesiaEditar) return;
          actualizarIglesia.mutate(
            { iglesiaId: iglesiaEditar.id, sufijo, ciudad, correo, pin },
            {
              onSuccess: () => { toast.success('Iglesia actualizada'); setIglesiaEditar(null); },
              onError: (e) => manejarError(e, 'No se pudo actualizar la iglesia'),
            }
          );
        }}
      />

      {confirmarIglesia && (
        <ConfirmarCambioDialog
          open={!!confirmarIglesia}
          onOpenChange={(abierto) => !abierto && setConfirmarIglesia(null)}
          titulo={tituloConfirmarIglesia(confirmarIglesia)}
          descripcion={
            confirmarIglesia.accion === 'eliminar'
              ? 'Deja de contarse en la operación diaria; el historial se conserva.'
              : undefined
          }
          requiereMotivo={confirmarIglesia.accion === 'eliminar'}
          procesando={eliminarIglesia.isPending || toggleIglesiaActiva.isPending}
          oscuro
          onConfirmar={confirmarAccionIglesia}
        />
      )}

      {graduarIglesia && (
        <GraduarIglesiaDialog
          open={!!graduarIglesia}
          onOpenChange={(abierto) => !abierto && setGraduarIglesia(null)}
          iglesiaNombre={graduarIglesia.nombre}
          graduar={graduarIglesia.tipo === 'SATELITE'}
          procesando={graduarIglesiaHija.isPending}
          oscuro
          onConfirmar={() => {
            graduarIglesiaHija.mutate(
              { iglesiaId: graduarIglesia.id, graduar: graduarIglesia.tipo === 'SATELITE' },
              {
                onSuccess: () => {
                  toast.success(graduarIglesia.tipo === 'SATELITE' ? 'Iglesia graduada a Hija' : 'Iglesia vuelta a Satélite');
                  setGraduarIglesia(null);
                },
                onError: (e) => manejarError(e, 'No se pudo cambiar el tipo de la iglesia'),
              }
            );
          }}
        />
      )}

      <InvitarUsuarioDialog
        open={mostrarInvitar}
        onOpenChange={(abierto) => { setMostrarInvitar(abierto); if (!abierto) setIglesiaParaAsignarPastor(null); }}
        iglesias={iglesias}
        invitando={invitarUsuario.isPending}
        asignando={asignarUsuarioExistente.isPending}
        oscuro
        rolInicial={iglesiaParaAsignarPastor ? 'PASTOR' : undefined}
        iglesiaIdInicial={iglesiaParaAsignarPastor?.id}
        onInvitar={(correo, rol, iglesiaId, pin, persona) =>
          invitarUsuario.mutate(
            { correo, rol, iglesiaId, pin, persona },
            {
              onSuccess: (resultado) => {
                if (resultado.error) {
                  toast.info(resultado.error);
                } else {
                  toast.success(`Invitación enviada a ${correo}`);
                }
                setMostrarInvitar(false);
                setIglesiaParaAsignarPastor(null);
              },
              onError: (e) => manejarError(e, 'No se pudo invitar al usuario'),
            }
          )
        }
        onAsignarExistente={(usuarioId, rol, iglesiaId, pin, persona) =>
          asignarUsuarioExistente.mutate(
            { usuarioId, rol, iglesiaId, pin, persona },
            {
              onSuccess: () => {
                toast.success('Cargo asignado');
                setMostrarInvitar(false);
                setIglesiaParaAsignarPastor(null);
              },
              onError: (e) => manejarError(e, 'No se pudo asignar el cargo'),
            }
          )
        }
      />

      <EditarUsuarioDialog
        open={!!usuarioEditar}
        onOpenChange={(abierto) => !abierto && setUsuarioEditar(null)}
        usuario={usuarioEditar}
        iglesias={iglesias}
        guardando={actualizarUsuarioRol.isPending}
        oscuro
        onGuardar={(rol, iglesiaId, pin) => {
          if (!usuarioEditar) return;
          actualizarUsuarioRol.mutate(
            { usuarioRolId: usuarioEditar.usuario_rol_id, rol, iglesiaId, pin },
            {
              onSuccess: () => { toast.success('Cargo actualizado'); setUsuarioEditar(null); },
              onError: (e) => manejarError(e, 'No se pudo actualizar el cargo'),
            }
          );
        }}
      />

      {usuarioRemover && (
        <ConfirmarCambioDialog
          open={!!usuarioRemover}
          onOpenChange={(abierto) => !abierto && setUsuarioRemover(null)}
          titulo={`Remover a ${usuarioRemover.correo}`}
          descripcion="Pierde acceso al sistema con este cargo; el historial se conserva."
          requiereMotivo
          oscuro
          procesando={toggleUsuarioRol.isPending}
          onConfirmar={(_motivo, pin) =>
            toggleUsuarioRol.mutate(
              { usuarioRolId: usuarioRemover.usuario_rol_id, activo: false, pin },
              {
                onSuccess: () => { toast.success('Usuario removido'); setUsuarioRemover(null); },
                onError: (e) => manejarError(e, 'No se pudo remover al usuario'),
              }
            )
          }
        />
      )}

      {usuarioEliminar && (
        <ConfirmarCambioDialog
          open={!!usuarioEliminar}
          onOpenChange={(abierto) => !abierto && setUsuarioEliminar(null)}
          titulo={`Eliminar cuenta de ${usuarioEliminar.correo}`}
          descripcion="Elimina TODOS los cargos y personas asociadas a esta cuenta (todas las iglesias), no solo este cargo. Pensado para limpieza de cuentas de prueba."
          requiereMotivo
          oscuro
          procesando={eliminarCuentaUsuario.isPending}
          onConfirmar={(_motivo, pin) =>
            eliminarCuentaUsuario.mutate(
              { usuarioId: usuarioEliminar.usuario_id, pin },
              {
                onSuccess: () => { toast.success('Cuenta eliminada'); setUsuarioEliminar(null); },
                onError: (e) => manejarError(e, 'No se pudo eliminar la cuenta'),
              }
            )
          }
        />
      )}

    </div>
  );
}
