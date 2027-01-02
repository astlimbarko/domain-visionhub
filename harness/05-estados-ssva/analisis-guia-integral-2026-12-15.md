# Análisis: guia-integral.pdf vs Estados SSVA (base para pulido)

Fecha: 2025-12-15 (análisis inicial). Documento vivo: se actualiza conforme se tomen decisiones.

## 1) Fuente analizada
- Archivo: `guia-integral.pdf` (raíz del repo). Extraído como texto para revisión.
- Naturaleza (según el propio PDF): **propuesta pendiente de validación**. “Requisito del altar provisional y pendiente de consulta institucional”. No implementa cambios por sí solo; las clasificaciones son herramientas de acompañamiento.

## 2) Resumen del modelo que plantea el PDF (Casas de Paz / guía integral)
Clasificaciones mencionadas: **Simpatizante**, **Nuevo convertido en Casa de Paz**, **Nuevo convertido**, **Reconciliado en Casa de Paz**, **Reconciliado**, **Creyente**.

Puntos clave (resumen):
- Llegadas/decisiones (ejemplos): primera vez sin aceptar Cristo → Simpatizante; acepta por primera vez en CdP → “Nuevo convertido en Casa de Paz”; acepta por primera vez en altar/iglesia → “Nuevo convertido” (según flujos descritos). Hay casos de “pasa por altar” que cambian clasificación.
- **Primera consolidación a Creyente (propuesta PDF):** **3 asistencias acumuladas** (no consecutivas; faltas no borran; cambio de mes no reinicia) **+ requisito provisional de pasar por el altar** (pendiente de consulta). Los reportes mensuales son referencia, no reinician contadores.
- **Inactividad:** **3 faltas seguidas → pasa a Simpatizante**, conservando historial/asistencias acumuladas; una asistencia reinicia conteo de faltas; reportes pendientes/cancelaciones no cuentan como falta (pendiente afinar casos).
- **Reincorporación:** no se empieza de cero; se recupera según historial (ej. antiguo Creyente en Simpatizante recupera Creyente con **una sola asistencia** en varios casos descritos).
- **Después de ser Creyente:** antecedente permanente; no vuelve a “Nuevo convertido / Nuevo convertido en CdP / Reconciliado en CdP”. Puede pasar a Reconciliado (nueva reconciliación) o a Simpatizante (3 faltas seguidas). Desde Reconciliado (antiguo Creyente), **una asistencia posterior** recupera Creyente, con excepción: si reconciliación y asistencia ocurren en la **misma reunión**, queda Reconciliado esa reunión y recupera Creyente en la **siguiente asistencia**.

## 3) Estado actual en el repositorio (referencia)
- **`domain_knowledge/estados/estados.md` y `criterios.md`**: narrativa SSVA más ligada a discipulado/DA/DI (ej. “1 semana sin asistir a discipulado → CRE”, RE/DA con discipulado). Puede no reflejar el flujo operativo CdP actual; tratar como contexto/histórico hasta alinear.
- **`harness/05-estados-ssva/*`**: diseño/planning (SIM,NC,CRE,RE; DA/DI fuera módulo 1 en ese alcance) con notas de cambios (KAN-435/395). Útil como historial de diseño; validar contra decisiones de este doc.
- **Migraciones 2026-12-05** (`20261205170000_ssva_estados_cdp_altar.sql`, `20261205171000_afirmacion_altar_aplica_estado.sql`):
  - Estados **NC_CDP, RE_CDP** (siglas en BD ampliadas). Uso en contexto CdP/reporte y altar.
  - `AUSENCIAS_SIMPATIZANTE` ajustado (valor por defecto **2** en esa migración) para pasar a Simpatizante por ausencias consecutivas en ese flujo.
  - `fn_aplicar_estado_altar` por contexto `AFIRMACION` | `CDP`.
  - `fn_recalcular_estados_cdp_reporte`: reglas por asistencia/ausencias en reporte CdP (SIM→CRE al asistir en ese flujo; NC/NC_CDP→RE_CDP al asistir; RE_CDP→CRE siguiente asistencia; RE→CRE al volver a CdP según lógica actual; ausencias consecutivas → SIM según umbral). **No** implementa “3 asistencias acumuladas no consecutivas” como regla principal de consolidación a Creyente.
- Frontend/servicios referencian NC_CDP, RE_CDP, umbral de ausencias y “Estados SSVA”.

## 4) Decisiones tomadas (sesión 2025-12-15) — base de pulido
Registradas a partir de respuestas del equipo/owner en esta conversación:

| # | Tema | Decisión |
|---|------|----------|
| 1 | Faltas consecutivas para pasar a Simpatizante (flujo CdP/reporte) | **2 reuniones/reportes consecutivos sin asistir** (coincide con `AUSENCIAS_SIMPATIZANTE=2` / migración 2026-12-05). La mención del PDF de “3 faltas seguidas” queda como referencia histórica de esa versión del PDF; **no** es lo oficial ahora salvo que se vuelva a decidir. |
| 2 | Modelo oficial para llegar a Creyente (CdP/reporte), base ahora | **Modelo del PDF (guia-integral.pdf)**: **3 asistencias acumuladas (no consecutivas)** para **primera consolidación a Creyente** (ver detalle abajo). Esto **contradice** el flujo por pasos actual de 2026-12-05; requiere ajuste de implementación/documentación cuando se ejecute. |
| 3 | Altar (requisito provisional en PDF) | **Queda provisional/pendiente de consulta institucional**. No se exige como candado obligatorio cerrado ahora para consolidar a Creyente; se puede seguir registrando altar donde exista el flujo, pero la regla operativa de consolidación por ahora se apoya en lo decidido (3 acumuladas) **sin exigir altar como requisito obligatorio** hasta nueva decisión. |
| 4 | Estados “en Casa de Paz” (nombres/siglas operativas) | Mantener **NC_CDP y RE_CDP** como siglas operativas en sistema/BD/documentación técnica, usando en texto los nombres “Nuevo convertido en Casa de Paz / Reconciliado en Casa de Paz” cuando aplique. |
| 5 | Después de ser Creyente (reglas PDF) | **Mantener**: antecedente permanente (no vuelve a Nuevo convertido / Nuevo convertido en CdP / Reconciliado en CdP). Excepción: si **reconciliación y asistencia ocurren en la misma reunión**, queda **Reconciliado** en esa reunión y **recupera Creyente en la siguiente asistencia**. (Objetivo a reflejar en reglas/documentación e implementación.) |

### 4.1 Detalle de la Decisión 2 (3 asistencias acumuladas)
- **Alcance del conteo (P2.1):** en la **Casa de Paz principal** de la persona.
- **Asistencia válida (P2.2):** solo estar marcada como **asistió** en un **reporte de CdP válido** (registro actual en sistema).
- **Para quién aplica (P2.3):** solo para la **primera vez** que la persona llega a **Creyente** (quien nunca tuvo antecedente de Creyente). En reincorporaciones/retornos se aplican las reglas de reincorporación del PDF (muchos casos recuperan con **1 asistencia**, según corresponda).
- **Conservación del conteo (P2.4):** si la persona tenía asistencias acumuladas hacia primera consolidación y pasa a **Simpatizante** por inactividad y luego vuelve, el **conteo se conserva** (no se reinicia).
- **Condición adicional (P2.5):** para llegar a Creyente por esta vía de **primera consolidación** (3 acumuladas) la persona debe haber tenido en su historial algún estado de tipo **NC o RE** (incluyendo variantes **NC_CDP / RE_CDP**) al menos una vez (no basta solo asistir sin haber pasado por esa etapa). (El altar no es requisito obligatorio ahora por Decisión 3.)
- **Conteo en curso (P2.6):** si nunca fue Creyente y ya tiene historial NC/NC_CDP/RE/RE_CDP, las asistencias válidas futuras en su **CdP principal** suman al conteo acumulado hacia 3 para llegar a Creyente (respetando conservación si volvió desde inactividad, P2.4).
- **Pendiente por definir aún (dentro de Decisión 2):** redacción operativa completa de “primera consolidación a Creyente” (casos borde restantes, transición exacta de estados al alcanzar 3) y rediseño de `fn_recalcular_estados_cdp_reporte` para este modelo.

## 5) Pendientes abiertos (para seguir puliendo)
- **Cerrar detalles de Decisión 2:** redacción operativa completa de “primera consolidación a Creyente” (casos borde restantes, transición exacta de estados al alcanzar 3) y rediseño de `fn_recalcular_estados_cdp_reporte` para este modelo.
- **Alineación de documentos:** actualizar `domain_knowledge/estados/*` y `harness/05-estados-ssva/*` para que no contradigan estas decisiones (o añadir notas de “vigente según este análisis + decisiones 2025-12-15”).
- **Casos del PDF no cerrados aún:** plazos/aprobaciones y casos especiales mencionados en “09 · LO QUE FALTA DEFINIR” del PDF (si se quiere cubrir completo), y afinación de qué no cuenta como falta (reportes pendientes/cancelaciones) más allá de lo ya dicho.
- **Migraciones/funciones:** cuando se implemente la Decisión 2, planificar cambios en `fn_recalcular_estados_cdp_reporte`, criterios/configuración relacionada (`AUSENCIAS_SIMPATIZANTE` sigue en 2 según Decisión 1) y pruebas/curl.

## 6) Tabla rápida de discrepancias (resumen)
| Tema | Guia-integral.pdf | Estado actual (repo) | Decisión actual |
|------|-------------------|----------------------|-----------------|
| Faltas → Simpatizante | 3 faltas seguidas | 2 ausencias consecutivas (`AUSENCIAS_SIMPATIZANTE=2`) | **2** (oficial) |
| Consolidación a Creyente | 3 asistencias acumuladas + altar provisional (primera consolidación) | Flujo por pasos (SIM→CRE al asistir; NC/NC_CDP→RE_CDP; RE_CDP→CRE siguiente) en reporte | **3 acumuladas** (PDF) como base; altar **no obligatorio ahora** (Decisión 3) |
| Estados CdP | “Nuevo convertido en Casa de Paz”, “Reconciliado en Casa de Paz”, etc. | Siglas **NC_CDP, RE_CDP** en BD/impl. | Mantener **NC_CDP/RE_CDP** |
| Altar | Provisional, pendiente consulta institucional | Existe lógica en BD (`fn_aplicar_estado_altar`, llamado desde Afirmación ALTAR). Ver sección 7. | Provisional/pendiente; **no candado obligatorio** ahora para consolidar a Creyente |
| Post-Creyente + misma reunión | Reglas detalladas + excepción misma reunión | Parcial en código; no totalmente documentado aquí | Mantener reglas PDF incl. excepción misma reunión (objetivo) |

## 7) Altar en la práctica (estado actual del sistema)
- **Migraciones relevantes:** `supabase/migrations/20261205170000_ssva_estados_cdp_altar.sql` y `20261205171000_afirmacion_altar_aplica_estado.sql` (2026-12-05).
- **Función principal:** `public.fn_aplicar_estado_altar(p_persona_id, p_iglesia_id, p_contexto text, p_fecha date)`, con `p_contexto` esperado como `'AFIRMACION'` o `'CDP'` (según comentarios/uso en migración). Aplica reglas de transición de estado según ese contexto e historial (incluye consideración de NC/NC_CDP y diferencias entre AFIRMACION y CDP). En la migración se indica que **AFIRMACION manda sobre CdP** en esa lógica.
- **Dónde se llama hoy (confirmado):** desde `public.fn_afirmacion_registrar_proceso(...)` al registrar un proceso de Afirmación con código **ALTAR** se ejecuta `PERFORM fn_aplicar_estado_altar(p_persona_id, v_iglesia_id, 'AFIRMACION', p_fecha);` (ver migración `20261205171000_afirmacion_altar_aplica_estado.sql`).
- **Contexto CDP:** la función contempla `p_contexto = 'CDP'` en su diseño. La invocación concreta desde flujos de reporte/CdP debe verificarse en el código de reporte si existe; este doc lo deja señalado.
- **Decisión vigente (2025-12-15):** altar **provisional/pendiente de consulta institucional** para requisito de primera consolidación a Creyente. **No obligatorio ahora**: la regla acordada es **3 asistencias acumuladas** en CdP principal (P2.1–P2.6) para primera consolidación, sin exigir altar como candado hasta nueva decisión. Los efectos automáticos actuales del altar deben leerse junto con estas decisiones.

## 8) Reglas de protección / no retroactividad (importante)
- Los cambios de lógica SSVA que se definan aquí (especialmente Decisión 2 y ajustes al flujo post-reporte/post-altar) **no deben aplicarse para reasignar o “normalizar”** a personas que el sistema **ya tiene como Creyente** (estado vigente CRE, con antecedente de Creyente). Su historial y estado actual se respetan salvo reglas explícitas del PDF ya aceptadas (ej. pérdida por **2 ausencias consecutivas** → Simpatizante según Decisión 1, o reconciliación que lleva a Reconciliado con recuperación según excepción de misma reunión en Decisión 5).
- Cualquier proceso **automático** debe dispararse de forma clara: tras **guardar/enviar reporte de CdP** (recalculo por asistencia/ausencias) y tras **registrar paso por altar** en los flujos definidos (Afirmación ALTAR hoy; si se usa contexto CDP, definirlo), pero **siempre** excluyendo o tratando con cuidado a quienes ya son Creyente según estas reglas.
- Objetivo: evitar que una migración o nueva regla “reclasifique” masivamente a creyentes existentes; los cambios aplican hacia adelante (nuevas evaluaciones) y a casos que correspondan según el modelo acordado.

---
*Este archivo es el punto de partida para “pulear” la documentación: al cerrar cada pendiente, actualizar este doc y luego `domain_knowledge` / harness / migraciones.*
## 9) Decisiones tomadas (sesión 2026-12-19) — reglas vigentes implementadas
Implementado en `supabase/migrations/20261219120000_ssva_tiempos_abandono.sql`.

| # | Tema | Decisión vigente |
|---|------|------------------|
| 1 | Primera consolidación a Creyente (CdP) | **3 asistencias acumuladas** en su Casa de Paz principal (`VISITAS_PARA_CRE`, default **3**), **no** consecutivas, contadas desde que la persona tuvo por primera vez un estado `NC`/`NC_CDP`/`RE`/`RE_CDP`. Requisito obligatorio: tener en el historial al menos un `NC` o `RE` de iglesia (altar/reconciliación); `NC_CDP`/`RE_CDP` solos no alcanzan para ser Creyente (se exige el estado de iglesia). |
| 2 | Protección de quien ya fue Creyente | Si la persona ya tuvo `CRE` alguna vez y vuelve a asistir desde `SIM`/`RE`/`RE_CDP`, recupera `CRE` con esa asistencia (salvo retorno desde `ABANDONO`, que pasa primero a `RE_CDP`). |
| 3 | Faltas consecutivas → Simpatizante | **3 reuniones consecutivas** sin asistir (reportes válidos de su CdP) → `SIM` (`AUSENCIAS_SIMPATIZANTE`, default **3**). |
| 4 | Nuevo estado `ABANDONO` | Estado activo en el catálogo (`sigla = ABANDONO`, nombre "Abandono", orden 9). Aplica a cualquier estado cuando la persona lleva **2 meses (60 días)** o más sin asistir a ninguna Casa de Paz (`DIAS_PARA_ABANDONO`, default **60**, configurable en Panel del Supervisor, rango 7–730 días). Se evalúa automáticamente al guardar un reporte de su CdP principal; no requiere cron. |
| 5 | Retorno desde `ABANDONO` | Al asistir de nuevo pasa a `RE_CDP` en esa reunión; desde ahí sigue el camino normal hacia `CRE` (3 asistencias acumuladas o recuperación por antecedente `CRE` en la siguiente asistencia). |
| 6 | Criterio de asistencia / fechas | Las asistencias válidas son las de reportes no eliminados en su CdP principal, con fecha de reunión entre su primer estado `NC`/`RE` y la fecha del reporte evaluado. Los cambios se aplican hacia adelante al guardar reportes; no hay recálculo retroactivo de estados ya procesados (salvo la **normalización única del 2026-12-19** descrita en §10). |
| 7 | `RE` manual | Se mantiene como hasta ahora (KAN-435): el sistema no asigna `RE` automáticamente por tiempo; solo `RE_CDP` por las reglas de CdP/altar/retorno. |

## 10) Barrido global, backfill de personas sin estado y alta obligatoria (2026-12-19)

Implementado en `supabase/migrations/20261219130000_ssva_backfill_global_metricas.sql` y aplicado en producción el 2026-12-19.

- **Alta obligatoria de estado:** trigger `trg_persona_estado_inicial` (`AFTER INSERT` en `persona`) llama a `fn_persona_estado_inicial()` y crea el estado `SIM` si la persona no tiene estado vigente. Toda persona nueva (por cualquier vía/RPC) parte en `SIM`. En `fn_guardar_membresia_nuevos`, una persona nueva no-visita sigue partiendo en `NC` (se actualiza el estado inicial recién creado por el trigger).
- **Backfill de las 616 personas activas sin estado vigente:**
  - 12 con proceso `ALTAR` vigente → `NC` con la fecha del primer altar (excepción definida para altar).
  - 5 con última asistencia a su iglesia de 60 días o más → `ABANDONO`.
  - 599 restantes → `SIM`.
- **Barrido global por métricas aplicado a todas las personas activas (3.874):**
  - Cualquier estado con última asistencia ≥ 60 días → `ABANDONO` (353 en total, incluye las 5 del backfill).
  - 3 ausencias consecutivas en los últimos reportes del CdP principal → `SIM` (17 `NC` + 8 `CRE`).
  - Asistencia al último reporte del CdP principal con antecedente `CRE` y 3 acumuladas → `CRE` (1 `RE`).
  - Resultado final por estado vigente: `SIM` 2.887, `CRE` 454, `ABANDONO` 353, `NC` 159, `NC_CDP` 18, `RE_CDP` 2, `RE` 1; **0 personas sin estado**.
  - Cada transición usa `fn_transicionar_estado` (cierra el estado vigente y agrega uno nuevo con motivo `Backfill SSVA` / `Barrido SSVA`), conservando el historial.
- **Métricas para purga/depuración:** RPC `fn_ssva_auditoria_personas(p_iglesia_id uuid DEFAULT NULL)` (autorizada a Super Admin u operativo/pastor de la iglesia; función interna `_fn_ssva_auditoria_personas` no expuesta) devuelve por persona: estado actual y propuesto, días sin asistir, asistencias totales y acumuladas, ausencias consecutivas recientes, antecedentes `CRE`/`NC-RE`, altar, membresía y cuenta. Después del barrido, todas quedan con `estado_propuesto = estado_actual`; sirve para revisar antes de purgar.
- **Cambio visible registrado en `/avances`:** entrada `CORRECCION` en Membresía, alcance `GLOBAL`.
