# Harness — VisionHub

Especificaciones técnicas para construir VisionHub. Las áreas iniciales usan
tres documentos; los paquetes recientes agregan inventario de base, preguntas y
plan de implementación para separar con precisión lo existente de lo propuesto:

| Archivo | Contenido |
|---------|-----------|
| `requirements.md` | Qué debe hacer el sistema. Criterios de aceptación en formato EARS (`THE ... SHALL`, `WHEN ... THEN`, `IF ... THEN`, `WHERE ...`). Verificables, sin ambigüedad. |
| `design.md` | Cómo se construye. Tablas, políticas RLS, funciones, endpoints, decisiones y sus razones. |
| `tasks.md` | En qué orden se implementa. Lista accionable, cada tarea referencia los requisitos que cumple. |
| `technical-design.md` | Cómo se construye un paquete reciente, anclado al código y esquema reales. |
| `database-impact.md` | Inventario `EXISTE` vs. `PROPUESTO`; RLS, migraciones, riesgos y verificación. |
| `implementation-plan.md` | Orden de entrega por fases/paneles, pruebas y criterios de terminación. |
| `open-questions.md` | Decisiones cerradas con el owner y preguntas todavía abiertas. |

---

## Áreas

| # | Área | Contenido |
|---|------|-----------|
| [00](00-fundacion/) | Fundación | Convenciones, UUID, auditoría, soft delete, nomenclatura, SOLID |
| [01](01-tenancy-iglesias/) | Tenancy e iglesias | Iglesia madre/hija, RLS, Supabase Auth, alta en cadena |
| [02](02-persona-parentela/) | Persona y parentela | Nombres, apellido casada, dirección, teléfono, familia, conteo de familias |
| [03](03-estructura/) | Estructura organizacional | Red, casa de paz, cargos, ministerios, membresía |
| [04](04-reporte-cdp/) | Reporte de CdP | Formulario semanal, asistencia por persona, temas y libros |
| [05](05-estados-ssva/) | Estados SSVA | SIM, NC, CRE, RE + motor de criterios configurables |
| [06](06-evangelismo-cdp/) | Evangelismo de CdP | Escala casa de paz |
| [07](07-calendario-eventos/) | Calendario y eventos | Eventos, rangos de fechas, Mega Fiesta |
| [08](08-finanzas-cdp/) | Finanzas de CdP | Ofrendas, diezmos, moneda |
| [09](09-dashboards/) | Dashboards | Líder CdP, sublíder, líder de red, supervisor, pastor |
| [10](10-panel-supervisor/) | Panel del Supervisor | Criterios configurables, catálogos, formularios |
| [11](11-esquema-bd/) | Esquema de BD | DDL completo, RLS, seeds |
| [12](12-pruebas-curl/) | Pruebas con curl | Arnés de verificación contra Supabase |
| [13](13-registro-publico-cdp/) | Registro público por URL | Enlace único por líder de CdP, formulario sin login, modalidad de registro |
| [14](14-afirmacion/) | Departamento de Afirmación | Especificación, impacto de base y plan del módulo de Afirmación |
| [15](15-gestion-administrativa/) | Gestión administrativa | Super Admin, Pastor, Supervisor, iglesias hijas/satélite y OTP |
| [16](16-constructor-estructura-organizacional/) | Constructor de Estructura Organizacional | Lienzo dinámico por iglesia, layout, asignaciones, OTP local y responsividad |
| [18](18-fotos-perfil/) | Fotos de perfil | Compresor reusable, Supabase Storage por persona, recorte 1:1 con zoom y avatar en todos los perfiles (KAN-207/209/210) |
| [19](19-evangelista-personal/) | Evangelista personal + UI v2 | Rol nuevo distinto del efesio "Evangelista" y del Departamento de Evangelismo, dashboard con racha, registro con borrador, seguimiento N contactos (KAN-426 a 434) |
| [20](20-afirmacion-procesos-y-colaborar/) | Afirmación: RSIL, Fiesta de Bienvenida, Bautismo/Membresía + Colaborar por tarjetas | RSIL/Fiesta reusan la tabla genérica de Altar sin cambios de esquema; Bautismo reusa el formulario de membresía existente; Colaborar necesita granularidad por tarea (hoy solo por departamento) (KAN-482 a 485) |
| [21](21-altar-formulario-membresia-paralela/) | Membresía desde 0 (paralela) + formulario rico de Altar | DOS membresías separadas que coexisten: la de "link" (existente, no se toca) y la "desde 0" (nueva, para gente nueva/bautismo — sin ministerio/cargo/liderazgo). Incluye inventario de qué se pide vs qué se quita, y el botón Bautismo→"llenar membresía". Form rico de Altar = `form_altar.png` (Matías); el modelo de membresía desde-0 = Gonzalo |
| [22](22-colaborar-portal-departamentos/) | Portal intermedio de Colaborar (Departamento → Colaboraciones) — trabajo de Gonzalo | Rediseño de Colaborar (KAN-485): al canjear el código, portal de 2 niveles con tarjetas. Nivel 1 = departamento (solo Afirmación hoy); nivel 2 = 4 colaboraciones (Altar/Bautismo/RSIL/Membresía). El código habilita todas, sin granularidad por tarea. El portal solo enruta a las pantallas de proceso (Altar existe; el resto lo hace Matías). **IMPLEMENTADO y desplegado** (PR #141, v1.0.142) |
| [23](23-asignacion-casa-de-paz-nuevos/) | Asignación de CdP para nuevos sin afinidad (SOLO spec) | El 99.9% de los nuevos ya tiene CdP (la del invitador/afinidad). Para el 0.1% sin afinidad: opción "Asignar" en el form (esto SÍ se implementa en harness/21), y un menú de Asignación del Líder de Afirmación + notificación (esto queda solo como spec, NO se implementa aún) |
| [24](24-bautismo/) | Bautismo (proceso de Afirmación) — lo hace Gonzalo | Clon de Altar (Buscar/Nuevo/Datos, mismo backend genérico, historial de fechas, pestaña Datos) + botón "Llenar membresía" opcional + color suave distinto. Instructivo explícito paso a paso (pensado para OpenCode). Agrega BAUTISMO al enum de procesos |
| [25](25-historial-redes-cdp/) | Traslados de Casa de Paz con historial de red — preparación local | SQL propuesto, auditoría y 26 pruebas aisladas de fechas, población y consumidores. No desplegado; Mariana continúa en Kairos. Incluye límites y verificaciones pendientes antes de producción. |
| [99](99-modulos-futuros.md) | Módulos futuros | Esbozo de los módulos 2 al 6 |

| Documento | Contenido |
|-----------|-----------|
| [DEPLOY.md](DEPLOY.md) | Stack declarado y reglas de despliegue. **Leer antes de subir a cualquier hosting** — explica por qué Node.js no debe correr en producción y qué hacer si un cPanel compartido avisa que "no soporta Node.js". |

---

## Alcance

**Entra ahora (Módulo 1):** configuración de iglesias, formulario de CdP web, dashboards de los 5 roles, formulario de membresía, finanzas de CdP, evangelismo de casa de paz, calendario de eventos, panel del Supervisor acotado a casas de paz, registro público de personas por URL de líder de CdP (`nuevos_requisitos.txt`, 2026-07-18), Departamento de Afirmación (área [14](14-afirmacion/)), **Departamento de Evangelismo** (rol propio + vista agregada iglesia/Red reutilizando `fn_evangelismo_red` y afines, metas por Red, página "Personas evangelizadas" con filtros/paginado/CSV/PDF, KAN-281 a 338 -- ver nota en [06-evangelismo-cdp/requirements.md](06-evangelismo-cdp/requirements.md)).

**No entra ahora:** app móvil, Discipulado, Envío, contabilidad general. Ver [99-modulos-futuros.md](99-modulos-futuros.md).

> **Nota (2026-09-06):** esta tabla de alcance había quedado desactualizada en varios puntos -- tanto Afirmación como Evangelismo aparecían como "no entra ahora" pese a estar implementados hace tiempo. Se corrigieron los dos acá. Discipulado y Envío sí siguen sin gestión funcional (`DEPARTAMENTOS_FUNCIONALES` en el frontend, muestran "Próximamente").

---

## Orden de trabajo

1. Se documenta (esta carpeta).
2. Se revisa el esquema de BD ([11-esquema-bd/](11-esquema-bd/)) y se aprueba.
3. Se crea la cuenta de Supabase y se aplica el esquema.
4. Se verifica todo con curl ([12-pruebas-curl/](12-pruebas-curl/)).
5. Se revisa la IU existente.
6. Se conecta el frontend.

El backend y la base de datos van **primero**. El frontend se conecta después, nunca al revés.

---

## Decisiones tomadas

Cerradas con el owner antes de escribir estas specs. Se listan porque contradicen partes de la documentación previa.

| Tema | Decisión | Contradice |
|------|----------|-----------|
| **Autenticación** | Supabase Auth por email. Sin username, sin hasheo propio, sin bloqueo casero. | `software/modulos.md` pedía username + email y lógica de auth propia. |
| **Backend** | Supabase es el backend completo. No hay servidor propio. | `iu/` referencia un `backend/` de una arquitectura anterior. |
| **Neo4j** | Descartado. La BD es PostgreSQL en Supabase. | `neo4j/` y `VisionHub_Grafo_v2_Final.md` modelan el dominio como grafo. |
| **Asistencia** | El reporte semanal registra **qué personas** asistieron. Los totales menores/mayores se calculan. | `domain_knowledge/casas-de-paz/reporte.md` pedía solo dos números. Con números sueltos, los 4 criterios de CdP son incalculables. |
| **Estados SSVA** | Solo SIM, NC, CRE, RE. DA y DI esperan a Discipulado (Módulo 4). | `estados/estados.md` define los 6 estados como un solo sistema. |
| **NC → CRE** | 2 visitas consecutivas a la CdP. Configurable. | `estados/criterios.md` lo definía como "1 semana sin discipulado", que depende del Módulo 4. |
| **Edad para CRE** | Se mantiene el mínimo de 12 años. Los menores recurrentes permanecen en NC. | — (decisión explícita del owner). Ver riesgo en [05-estados-ssva/design.md](05-estados-ssva/design.md). |
| **RE** | Automático: +3 meses sin asistir y retorna. No depende de Discipulado. | `estados/criterios.md` lo ataba a la transición RE → DA, que sí depende. |
| **Evangelismo** | Escala `casa_de_paz` entra ahora. El Departamento (escalas red, iglesia, cobertura) es Módulo 2. | — (aclaración del owner sobre `modulos.md`). |
| **Calendario** | Entra ahora, porque el frontend ya lo tiene construido. | `modulos.md` no lo listaba en los 9 componentes del Módulo 1. |
| **App móvil** | Después de la web. La web se diseña para que la móvil entre sin rehacer nada. | `modulos.md` la listaba como componente 2 del Módulo 1. |

### Ambigüedades del dominio resueltas

| Ambigüedad | Resolución |
|-----------|-----------|
| **"Supervisor de la Visión en Acción"** vs **"Líder de la Visión en Acción"** | Es el mismo rol. `domain_knowledge/cargos/cargos.md` y `software/bd-modelo.md` lo describen con la misma frase ("mismos privilegios que el pastor pero recibe órdenes directas de él, es su brazo operativo"). Se unifica como **Supervisor de la Visión en Acción**. |
| **"Miembro"** con dos significados | `cargos/cargos.md` dice a la vez que miembro es "quien se bautiza" y "quien asiste por segunda vez consecutiva". Son dos conceptos distintos: **miembro de CdP** (2 visitas, automático) y **miembro de la iglesia** (bautizo, Módulo 3). Se modelan separados. |
| **NC = "Nuevo Convertido"** vs **"Nuevo Creyente"** | `estados/estados.md` dice Convertido; `glosario/glosario.md` dice Creyente. Se adopta **Nuevo Convertido**, que es el uso mayoritario y evita colisión con CRE (Creyente). |
| **Cochabamba: madre real, no dada de alta** | El modelo la soporta desde el día uno vía `iglesia_padre_id` nulo. Santa Cruz y Montero se crean con `iglesia_padre_id = NULL` y se reasignan cuando Cochabamba entre. Sin migración. |

---

## Fuentes

- `domain_knowledge/` — cómo funciona la iglesia sin software. Fuente de verdad del dominio.
- `software/` — cómo debería funcionar el software, según entrevistas.
- `iu/` — especificaciones del frontend ya construido (~80%). **Solo el front**; el `backend/` que menciona está descartado.
- `nuevos_requisitos.txt` — feature nueva de registro público por URL (2026-07-18), cerrada en [13-registro-publico-cdp/](13-registro-publico-cdp/).
- `Skills/solid.md` — principios SOLID aplicados en [00-fundacion/](00-fundacion/).
