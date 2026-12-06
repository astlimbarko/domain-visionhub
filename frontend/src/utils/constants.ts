export const ROUTES = {
  LOGIN: '/login',
  RECUPERAR_CONTRASENA: '/recuperar-contrasena',
  COMPLETAR_CUENTA: '/completar-cuenta',
  SELECCIONAR_ROL: '/seleccionar-rol',
  AUTH_CALLBACK: '/auth/callback',
  DASHBOARD: '/',
  // KAN-388: acceso solo por URL directa, a propósito no está en CATALOGO_NAV
  // (el owner pidió explícitamente que no aparezca en el menú lateral).
  AVANCES: '/avances',
  PERSONAS: '/personas',
  // KAN-386 seguimiento (2026-09-17): "Membresía" por CdP -- mismo censo
  // rico que ve Supervisión en AFIRMACION_PERSONAS, pero scoped a una sola
  // Casa de Paz (Líder/Sublíder de CdP, Líder/Supervisor de Red).
  MEMBRESIA_CDP: '/membresia',
  CASAS_DE_PAZ: '/casas-de-paz',
  MINISTERIOS: '/ministerios',
  REPORTES: '/reportes',
  // KAN-271: editar un reporte ya enviado -- misma pantalla que REPORTES en
  // modo edición (useParams reporteId), pero ruta propia para que Líder/
  // Supervisor de Red también puedan llegar a ella (no tienen una CdP
  // "activa" como Líder/Sublíder de CdP, así que no pueden usar /reportes a
  // secas -- acá el casa_de_paz_id/iglesia_id salen del reporte mismo).
  REPORTES_EDITAR: '/reportes/:reporteId/editar',
  CONTROL_REPORTES: '/control-reportes',
  HISTORIAL_REPORTES: '/historial-reportes',
  HISTORIAL_ASISTENCIA: '/historial-asistencia',
  CALENDARIO: '/calendario',
  EVANGELISMO: '/evangelismo',
  // KAN-433: panel personal del rol Evangelista (KAN-426/427) -- distinto y
  // con permisos separados del módulo de Evangelismo de CdP (ROUTES.EVANGELISMO
  // arriba) y del Departamento de Evangelismo. Accesible para CUALQUIER RolUI
  // que tenga la capacidad ortogonal `fn_es_evangelista_en` (ver
  // useEsEvangelista) -- mismo criterio de "excepción universal" que
  // ROUTES.CUENTA en paneles-contexto.ts.
  EVANGELISTA: '/evangelista',
  EVANGELISTA_NUEVO: '/evangelista/nuevo',
  EVANGELISTA_HISTORIAL: '/evangelista/historial',
  EVANGELISTA_SEGUIMIENTO: '/evangelista/persona/:evangelismoId',
  // KAN-434: panel "Crear credencial para Evangelista" -- visible solo para
  // quien pasa `fn_puede_otorgar_evangelista` (chequeo propio adentro de la
  // página, no por RolUI).
  EVANGELISTA_CREDENCIALES: '/evangelista/credenciales',
  // Roster completo de evangelizados de la iglesia (Supervisor/Pastor/
  // Departamento de Evangelismo), con filtros, paginación y exportación --
  // mismo patrón que AFIRMACION_PERSONAS.
  EVANGELISMO_PERSONAS: '/evangelismo-personas',
  // Detalle del anillo "Evangelizados por Red" del dashboard -- página propia
  // (no modal) para tener espacio si la iglesia tiene muchas Redes.
  EVANGELISMO_REDES: '/evangelismo-redes',
  VISITAS: '/visitas',
  // Card "Testimonio" del dashboard del Líder de CdP (2026-09-08): sin item
  // de nav propio, se llega por el botón de acceso rápido del dashboard --
  // mismo patrón que EVANGELISMO_REDES/ANUNCIOS (ruta directa, no en el menú).
  TESTIMONIOS_CDP: '/testimonios',
  FINANZAS: '/finanzas',
  PANEL_SUPERVISOR: '/panel-supervisor',
  DEPARTAMENTOS: '/departamentos',
  GESTION_REDES: '/gestion-redes',
  CUENTA: '/cuenta',
  // KAN-408 (2026-09-21, pedido explícito del owner): página completa
  // propia, no un modal -- el dueño de la cuenta ve/edita su membresía acá.
  CUENTA_MEMBRESIA: '/cuenta/membresia',
  // KAN-408 seguimiento (2026-09-21, pedido explícito del owner): "Mi cuenta"
  // pasó a ser 2 botones lado a lado (Membresía | Cambiar contraseña), cada
  // uno a su propia página completa -- "modal es lento" (cita textual).
  CUENTA_CONTRASENA: '/cuenta/contrasena',
  // KAN-405: "Colaborar" -- accesible para TODOS los roles. Pantalla propia
  // fuera de PrivateLayout/AppShell (ver App.tsx, mismo patron que
  // ESTRUCTURA_ORGANIZACIONAL) -- mientras colabora, la persona NO ve el
  // panel/sidebar de su rol normal. No depende de RolUI ni de
  // iglesiaActivaId -- el codigo define la iglesia/area de la colaboracion.
  COLABORAR: '/colaborar',
  ADMINISTRACION: '/administracion',
  // KAN-424: panel de Super Admin de cuentas huérfanas -- sin item de nav
  // propio, se llega desde el link en Administración (mismo criterio que
  // ANUNCIOS más abajo).
  CUENTAS_HUERFANAS: '/administracion/cuentas-huerfanas',
  // KAN-101: gestion de anuncios (Supervisor de la Vision en Accion /
  // Pastor / Encargado de Anuncios / Lider de Red / Supervisor de Red). Sin
  // item de nav todavia; se llega por URL directa.
  ANUNCIOS: '/anuncios',
  // Formulario en pagina propia (2026-08-15, pedido explicito del owner:
  // "control un poco mas" que un modal) -- no dialog.
  ANUNCIO_NUEVO: '/anuncios/nuevo',
  ANUNCIO_EDITAR: '/anuncios/:anuncioId/editar',
  // Paneles minimos de 15-gestion-administrativa (Panel 3/4, 2026-07-31):
  // solo funcionalidad de "crear", sin dashboard ni sidebar -- a proposito,
  // pedido explicito del owner para agilizar. La estetica (AppShell, nav,
  // etc.) queda pendiente para una sesion posterior.
  PASTOR_GESTION: '/pastor-gestion',
  SUPERVISOR_GESTION: '/supervisor-gestion',
  // Afirmación: 3 items separados en el nav principal, no una pagina con
  // sub-nav interno (decision del owner, 2026-07-26) -- rutas hermanas sin
  // prefijo compartido para que el resaltado de nav (startsWith) no
  // confunda una con otra.
  AFIRMACION: '/afirmacion',
  AFIRMACION_FORMULARIO: '/afirmacion-formulario',
  AFIRMACION_URLS: '/afirmacion-urls',
  // KAN-127: Casas de Paz de toda la iglesia (todas las Redes), no solo las
  // que tienen lider vigente + URL (eso ya lo cubren AFIRMACION_URLS y el
  // selector del formulario).
  AFIRMACION_CASAS_DE_PAZ: '/afirmacion-casas-de-paz',
  // Plan panel Afirmación 2026-08-20, punto 3/4: tabla de todas las personas
  // de la iglesia con KPIs, ordenable/filtrable.
  AFIRMACION_PERSONAS: '/afirmacion-personas',
  // KAN-405: gestion de codigos/Colaboradores temporales -- generar codigo,
  // ver activos, extender/pausar/finalizar, auditoria por Colaborador.
  AFIRMACION_COLABORADORES: '/afirmacion-colaboradores',
  // KAN-481: primer proceso de Afirmacion (Altar) -- buscar/dar de alta una
  // persona y registrar que paso al altar, con historial de fechas.
  AFIRMACION_ALTAR: '/afirmacion-altar',
  // harness/24: segundo proceso de Afirmación (Bautismo) -- mismo clon de
  // Altar con proceso propio + botón "Llenar membresía" (ver AfirmacionBautismo).
  AFIRMACION_BAUTISMO: '/afirmacion-bautismo',
  // harness/24: tercer proceso de Afirmación (RSIL) -- clon de Bautismo.
  AFIRMACION_RSIL: '/afirmacion-rsil',
  // KAN-488: "Membresía desde 0" -- membresía liviana para gente nueva
  // captada, distinta de la membresía por link (AFIRMACION_PERSONAS).
  AFIRMACION_MEMBRESIA_NUEVOS: '/afirmacion-membresia-nuevos',
  // Panel de Campañas de Afirmación
  AFIRMACION_EVENTOS: '/afirmacion-eventos',
  AFIRMACION_EVENTOS_DETALLE: '/afirmacion-eventos/:eventoId',
  // Roles globales de solo lectura, ortogonales al RolUI (2026-08-02): mismo
  // patron que Afirmación, un item de nav propio cada uno.
  JOVENES: '/jovenes',
  MATRIMONIOS: '/matrimonios',
  REGISTRO_PUBLICO: '/registro/:slug',
  // Constructor visual de la estructura organizacional (KAN-52): sin
  // AppShell a proposito, barra superior oscura propia -- se entra desde la
  // lista de Iglesias del panel de Super Admin, una iglesia a la vez.
  ESTRUCTURA_ORGANIZACIONAL: '/estructura-organizacional/:iglesiaId',
  // Resumen del Constructor (2026-08-11): landing con AppShell normal, antes
  // de entrar al lienzo -- muestra el resumen de entidades/lideres de la
  // iglesia y, si tiene hijas/satelite, un boton por cada una para entrar a
  // SU propio Constructor (antes no habia forma de verlas por separado).
  CONSTRUCTOR_RESUMEN: '/constructor/:iglesiaId',
} as const;

export function rutaRegistroPublico(slug: string) {
  return `/registro/${slug}`;
}

export function rutaEstructuraOrganizacional(iglesiaId: string) {
  return `/estructura-organizacional/${iglesiaId}`;
}

export function rutaConstructorResumen(iglesiaId: string) {
  return `/constructor/${iglesiaId}`;
}

export function rutaReporteEditar(reporteId: string) {
  return `/reportes/${reporteId}/editar`;
}

export function rutaEvangelistaSeguimiento(evangelismoId: string) {
  return `/evangelista/persona/${evangelismoId}`;
}

/**
 * Login con Google: requiere credenciales OAuth cargadas en Google Cloud
 * Console + Supabase Dashboard (Auth → Providers → Google) y la URL de
 * callback del dominio en la whitelist de Redirect URLs.
 */
export const GOOGLE_AUTH_HABILITADO = true;
