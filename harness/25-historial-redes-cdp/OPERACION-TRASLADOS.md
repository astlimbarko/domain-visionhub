# Traslado de una Casa de Paz — guía viva

Ticket de seguimiento: [KAN-516](https://visionhubsc.atlassian.net/browse/KAN-516).
Registrar allí cambios de líderes/casas, resultados y pendientes reales. Distinguir
base aplicada, soporte V1 sin publicar y Front 2 sin cambios en esta operación.

**Pausa solicitada el 19/11/2026.** Punto de continuación y nueva regla de
administración madre/satélite: [RETOMAR-MADRE-SATELITE.md](RETOMAR-MADRE-SATELITE.md).
La ampliación a Montero no está implementada. No ejecutar más cambios hasta retomar.

Responsable de esta revisión: Gonzalo. Última actualización: 19/11/2026.
Actualizar esta guía cada vez que cambien la operación, sus controles o las pruebas.
No dar una función por disponible en pantalla solo porque exista en Supabase.

## Objetivo permanente

Trasladar una casa completa debe ser una operación habitual, en pocos clics.
La primera preparación de esquema, permisos y consultas no debe repetirse como
trabajo manual en cada traslado. No duplicar casas, personas ni reportes.

## Qué significa trasladar

La casa conserva su ID, líder e integrantes. Cada membresía sigue apuntando a la
misma casa: no se cierra ni se abre por cambiar de red. Sus reportes y asistencias
conservan IDs, fechas y contenido. Solo cambia la relación casa/red por períodos.

Ejemplo Mariana: Kairos hasta el domingo 08/11/2026; Apostólica desde el lunes
09/11/2026. Una reunión del 05/11 pertenece a Kairos aunque se cargue después.
Una del 12/11 pertenece a Apostólica. Consultar la casa muestra ambos períodos.
Consultar una red muestra solamente el período que le corresponde.

**Crear una casa nueva con algunos miembros es otra operación.** Francisco y
Mery salen de una casa para formar otra: allí sí se gestionan membresías fechadas.
No reutilizar el traslado de casa completa para una división/multiplicación.

## Flujo requerido en el frontend futuro

1. En la casa, elegir **Trasladar a otra red**.
2. Elegir red destino e indicar semana efectiva. Mostrar el lunes exacto que
   aplicará y explicar que la semana va de lunes a domingo por fecha de celebración.
3. Revisar un resumen antes de confirmar: casa/líder, iglesia y red de origen y
   destino, fecha efectiva, cantidad de integrantes y reportes que se conservan.
   Avisar si ya existen reportes posteriores al corte y cómo se distribuirán.
4. Confirmar una vez; solicitar OTP cuando la configuración lo exija. Mostrar
   resultado, red actual y enlace al historial del traslado.

El botón requiere el permiso real del servidor. No confiar en controles visuales.
Impedir doble envío mientras procesa. Reintentar una solicitud idéntica debe
devolver el mismo resultado, sin crear otro movimiento. Errores deben explicar
qué resolver; no mostrar éxito ante fallos o respuestas ambiguas.

El historial de la casa debe mostrar la cronología de redes. Los informes por red
deben aceptar fecha/rango; no construir meses antiguos con las casas actuales.
Semanas de otra red son neutras: no representan ausencia ni falta de reporte.
No ofrecer edición de reportes antiguos solo porque se puedan consultar.

Esta sección es un requisito para el futuro frontend. No autoriza ni contiene
modificaciones de la versión 2; el ajuste actual pertenece únicamente a V1.

## Contrato del servidor

### Integración del nuevo frontend

La lógica debe vivir en Supabase y tener contratos reutilizables por V1 y el
frontend futuro. No construir el traslado con varias escrituras desde el navegador.
No consultar tablas sin fecha para reconstruir historia en JavaScript.

| Operación/API | Disponibilidad | Uso |
| --- | --- | --- |
| `fn_trasladar_cdp_red(casa, origen, destino, fecha, motivo, otp)` | Instalada, misma iglesia | Única confirmación atómica, autorizada e idempotente |
| `fn_control_reportes_red_historico(red, desde, hasta)` | Instalada | Casas/semanas/reportes autorizados de ese período |
| `fn_historial_semanal_red(red, desde, hasta)` | Instalada | Estados semanales y conflictos explícitos |
| `fn_resumen_red_historico(red, desde, hasta, corte)` | Instalada | Asistencia y población por fechas |
| `fn_previsualizar_traslado_cdp(casa,destino,fecha)` | Instalada | Origen vigente, destino permitido, lunes, conteos y controles de historia calculados en servidor |

Parámetros exactos de la confirmación: `p_cdp_id`, `p_red_origen_id`,
`p_red_destino_id`, `p_fecha_efectiva`, `p_motivo`, `p_otp` opcional.
Respuesta actual: `traslado_id`, `relacion_destino_id`, `ya_aplicado`.
Conservar esas firmas y campos. Cualquier evolución incompatible requiere
versionar el contrato y coordinar consumidores; agregar datos opcionales no debe
obligar al frontend a cambiar una operación ya soportada.

Parámetros exactos de vista previa: `p_cdp_id`, `p_red_destino_id`, `p_fecha_efectiva`.
Vista previa y confirmación comparten la validación de historia incompleta; ambas
comprueban permisos, fechas y pertenencias. La confirmación vuelve a comprobar
todo bajo bloqueo. La evolución de la vista previa debe usar los mismos validadores,
declarar sus capacidades (por ejemplo, misma iglesia) y devolver advertencias
estructuradas. Confirmar revalida el estado bajo bloqueo: una vista previa no
reserva la casa ni sustituye controles de concurrencia. Error de red o doble clic
se resuelven reintentando la misma solicitud; no crear otra casa como alternativa.

Los errores actuales tienen códigos/mensajes identificables como
`NO_AUTENTICADO`, `TRASLADO_SIN_PERMISO`, `OTP_ESTRUCTURA_INVALIDO`,
`TRASLADO_REDES_DEBEN_SER_DE_LA_MISMA_IGLESIA`, `TRASLADO_ESTADO_CAMBIO` y
`TRASLADO_FECHA_DEBE_SER_LUNES_NO_FUTURO`. El frontend debe traducirlos a
indicaciones claras; no afirmar que el traslado se completó ante un error.

La API histórica devuelve conflictos sin elegir automáticamente un reporte.
El nuevo frontend debe respetar esos estados y no sumarlos como datos certificados.
Los permisos de lectura histórica son independientes de los de edición/traslado.

- Validar actor autenticado, permisos y OTP.
- Validar casa activa, origen vigente y destino existente/activo/diferente.
- Resolver fecha efectiva como lunes; el RPC actual acepta lunes no futuros.
  Programar mudanzas futuras necesitaría diseño y autorización independientes.
- Bloquear solicitudes concurrentes sobre la misma casa y revalidar origen.
- Cerrar origen con fin exclusivo; abrir destino con esa misma fecha.
- Impedir períodos superpuestos y confirmar que hay una sola red vigente.
- Registrar auditoría, actor real, fecha de ejecución, fecha efectiva y motivo.
- Ejecutar cierre, apertura y auditoría en una sola transacción.
- Ante cualquier error, revertir la operación completa, sin cambios parciales.
- Conservar exactamente casa, membresías, cargos, reportes y asistencias.

Los reportes se asignan por fecha de celebración, nunca por fecha de carga.
Megafiesta sustituye la reunión semanal: su red también debe corresponder a la
fecha del evento. No cambiar fechas ni borrar duplicados como parte del traslado.

## Pruebas automáticas que deben quedar permanentes

- Corte domingo/lunes y reportes cargados tarde.
- Historial individual continuo y sumas por red reconciliadas con el total.
- Población por fecha y personas únicas sin duplicación.
- Conservación de conjuntos de IDs y contenido de tablas protegidas.
- Idempotencia, dos solicitudes simultáneas y reversión si falla auditoría.
- Permisos: casa, red origen/destino, administrador, usuario ajeno y anónimo.
- Consulta antigua permitida sin conceder gestión actual a la red de origen.
- Casas no trasladadas y otras iglesias conservan sus resultados anteriores.
- Pantalla, informes y descarga usan pertenencia histórica; errores visibles.

## Estado real al 19/11/2026

| Componente | Estado |
| --- | --- |
| Base temporal, auditoría y RPC de traslado dentro de una iglesia | Instalados |
| Resumen histórico y consulta semanal/Control de Reportes | Instalados |
| Ajuste V1 de Control de Reportes | Preparado y compilado, sin publicar |
| Adaptación de consumidores existentes con compatibilidad | Instalada: solo casas con traslado auditado cambian a cálculo temporal |
| Traslado efectivo de Mariana | Aplicado y verificado: Apostólica desde 09/11/2026 |
| Acción de traslado con pocos clics en interfaz | Preparada en constructor V1: vista previa y confirmación; sin publicar |
| Traslado entre iglesias (Ana María a Montero) | No soportado por el RPC actual; preparación separada |

No quitar la restricción de misma iglesia para resolver el caso Ana María sin
revisar iglesia de casa, permisos, relaciones y reportes históricos de ambas.

## Procedimiento mientras no exista la acción en pantalla

1. Confirmar identidad de casa/origen/destino, lunes efectivo y motivo aprobado.
2. Verificar respaldo disponible y capturar estado actual de los registros.
3. Comprobar que la versión instalada de consultas/interfaz es compatible.
4. Obtener un canal autenticado real y ejecutar `fn_trasladar_cdp_red` con sus
   controles. Nunca simular claims de usuario en producción ni desactivar OTP.
5. Consultar auditoría/períodos y comparar todos los datos protegidos.
6. Verificar casa, redes y permisos antes/después del corte; comprobar interfaz.
7. Registrar resultado y pendientes en la bitácora y en esta guía si cambió algo.

La reversión de un movimiento requiere comprobar que no hubo otro posterior y
preparar una corrección auditada específica. No restaurar toda producción para
deshacer una mudanza puntual ni borrar el registro de auditoría.

## Referencias

Primera ejecución real completada: Gonzalo confirmó el 19/11/2026 en V1 local.
Se verificó auditoría única, períodos, igualdad exacta de los datos protegidos y
reparto 10 reportes/56 asistencias en Kairos y 1/13 en Apostólica. No hubo que
reinscribir personas. Ver cierre de avance para los identificadores de auditoría.

- `avance-mariana-2026-11-19.md`: instalación, ensayos y límites actuales.
- `ruta-mapa-completo-2026-11-19.md`: cambios del mapa y aclaraciones pendientes.
- `sql/01_base_temporal.propuesta.sql`: contrato de la operación instalada.
- `sql/08_consumidores_compat.propuesta.sql`: adaptación acotada en preparación.
- `tests/temporal.test.mjs`: pruebas de conservación, fechas y permisos.
