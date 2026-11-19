# Traslados de Casa de Paz con historial de red

Seguimiento principal: [KAN-516](https://visionhubsc.atlassian.net/browse/KAN-516)
— reorganización de líderes y mudanzas de Casas de Paz; incluye soporte V1 sin
publicar. Front 2 conserva su seguimiento separado en KAN-511 y sus tareas.

**Cierre del 19/11/2026:** Mariana trasladada a Apostólica desde el 09/11/2026;
verificados auditoría única, conservación exacta de datos y reparto histórico.
El frontend V1 actualizado sigue sin publicar. Los estados anteriores de
preparación se conservan como antecedentes; ver el cierre en el informe de avance.

Guía operativa y requisitos para repetir traslados con pocos clics:
[`OPERACION-TRASLADOS.md`](OPERACION-TRASLADOS.md). Mantenerla actualizada junto
con el código, pruebas y estado de despliegue; distinguir casa completa de división.

## Estado y autorización

Preparación local autorizada por Gonzalo el 11/11/2026. Rama:
`codex/historial-redes-casas-paz`. **Actualización 19/11: se instalaron la base
temporal (01) y las lecturas nuevas (02, 06 y 07) en Supabase. Mariana ya fue trasladada y verificada.**
Versiones aplicadas: `20261119194514` y `20261119194534`. Las huellas de las cinco
tablas de datos fueron idénticas antes y después. También se instalaron la adaptación
acotada de consumidores/trigger (08) y la vista previa con reintento seguro (09):
versiones `20261119201134` y `20261119201153`. El módulo 03 general no se aplica;
su reemplazo acotado conserva el comportamiento de casas sin traslado auditado.
El control semanal 04 sigue separado y sin aplicar.
Ver `avance-mariana-2026-11-19.md` para los ensayos con políticas reales, los límites
y el ajuste V1 autorizado sin publicar. En la primera preparación no se modificó el frontend;
la ampliación del control semanal sí incluye cambios locales del frontend oficial,
avisados a Gonzalo y todavía sin desplegar. Ver `deploy-control-semanal.md`.
Los reemplazos de líderes anteriores son operaciones distintas, ya completadas.

Mariana: misma casa, mismos integrantes, origen Kairos hasta 08/11 inclusive;
destino Apostólica desde 09/11/2026. Las reuniones del 5 y 6 pertenecen a Kairos;
las del 12 y 13 a Apostólica. Los intervalos SQL son `[inicio, fin)`:
cerrar el origen con `fecha_fin=2026-11-09` significa que el 9 ya no pertenece al origen.

## Contenido concreto

- `sql/00_preflight_solo_lectura.sql`: calidad de antecedentes, iglesias y membresías.
- `sql/01_base_temporal.propuesta.sql`: exclusión de períodos superpuestos,
  resolución de red por fecha, población al corte, auditoría de traslados y RPC
  atómica con permisos, OTP, lunes efectivo, control de iglesia e idempotencia.
- `sql/02_reportes.propuesta.sql`: resumen por rango y auditoría de reuniones sin
  período. El líder actual de una red consulta sus agregados históricos sin recibir
  acceso de gestión a las casas que ya salieron.
- `sql/03_consumidores.propuesta.sql`: modificaciones propuestas para dashboards
  de red/supervisor, ingresos, evangelismo, reuniones sin reporte y megafiesta.
  Se conservan firmas y formatos de respuesta existentes.
- `sql/05_validacion_megafiesta.propuesta.sql` y `sql/06_historial_semanal.propuesta.sql`:
  validación temporal del trigger de Megafiesta y lectura semanal histórica acotada.
  Ver `paso-validacion-historial.md`; no se conectó el nuevo endpoint al frontend aún.
- `sql/rollback_funciones_actuales.sql`: definiciones leídas de producción antes
  de preparar los cambios. No ejecutar indiscriminadamente: algunas funciones de
  esa copia son solo antecedentes y no se modifican en la propuesta.
- `sql/04_control_semanal.propuesta.sql`: entrega independiente para prevenir nuevas
  colisiones semanales sin eliminar reportes antiguos; Megafiesta sustituye la reunión.
- `sql/07_control_reportes_historico.propuesta.sql`: consulta acotada que alimenta
  el ajuste V1 de Control de Reportes, por pertenencia histórica de cada semana.
- `sql/08_consumidores_compat.propuesta.sql`: adaptación instalada y acotada a
  casas con traslado auditado; sustituye al despliegue indiscriminado de 03/05.
- `sql/09_previsualizacion_traslado.propuesta.sql`: vista previa instalada y control
  compartido de historia incompleta. La RPC de traslado revalida antes de escribir.
- `tests/`: 75 pruebas: 46 de historial, 14 de base semanal y 15 de criterio frontend.

Las dos migraciones instaladas están versionadas en `supabase/migrations`, con los
mismos identificadores del historial remoto. Los demás archivos SQL son propuestas;
no ejecutarlos indiscriminadamente ni incluirlos en despliegues automáticos.

## Qué se conserva

El traslado escribe únicamente el cierre del período de red, la nueva relación
de red y una fila de auditoría. No recrea la casa ni las personas. No modifica
membresías, cargos, reportes ni asistencias. La auditoría conserva actor real,
fecha de ejecución y fecha efectiva; repetir la misma solicitud no duplica nada.

La consulta individual por casa continúa sin filtro de red. La agrupación por red
usa la fecha de reunión; los reportes cargados tarde conservan la red de esa fecha.
Los ingresos usan su fecha de ingreso y evangelismo su fecha de actividad.
La reunión marcada no realizada aparece contada como tal y no se convierte en
una reunión con asistencia cero al calcular el promedio.

## Métricas y fechas

`poblacion_corte`: personas distintas con membresía principal y asociación de red
vigentes el día elegido. `poblacion_unica_periodo`: personas distintas cuya
membresía y relación de red se superponen dentro del período. La suma de únicas
de redes no equivale a únicas de iglesia cuando alguien cambia de red.

Un rango hasta diciembre no crea asistencias futuras ni certifica población futura.
Sin corte explícito, la población se calcula hasta el menor entre fin del rango
y hoy en Bolivia; pedir un corte futuro se rechaza. Las membresías anteriores
se calculan con sus fechas registradas, sin copiar el censo actual hacia agosto.

## Verificación realizada

Pruebas SQL ejecutadas con PGlite 0.5.16, PostgreSQL 18.6 en memoria. Incluyen cortes
del domingo/lunes, población por fechas, deduplicación, sumas de noviembre,
consulta individual intacta, reporte atrasado, idempotencia, autorización,
OTP, exclusión de períodos, detección de antecedentes sin red y rollback total
si falla la auditoría. También ejecutan los consumidores propuestos de dashboards,
ingresos, evangelismo y megafiesta con dependencias mínimas sintéticas.

Los helpers de identidad/permisos de la fixture son sustitutos para probar ramas;
el helper de estructura/OTP se copió de producción. Esto **no demuestra** la
integración con Auth/RLS completo, el rendimiento ni la concurrencia de conexiones
independientes de Supabase. Producción usa PostgreSQL 17.6: falta probar el paquete
en un entorno aislado equivalente, con esquema y políticas reales.

Repetir con Node:

```powershell
npm ci --prefix harness/25-historial-redes-cdp --ignore-scripts
npm test --prefix harness/25-historial-redes-cdp
```

Alternativa sin instalar dentro de harness: definir `PGLITE_RUNTIME` con la ruta
del paquete ya instalado y ejecutar el archivo de pruebas con `node --test`.
El runner crea siempre una base en memoria y no acepta conexiones de red.
Referencia del motor: https://pglite.dev/docs/api

## Resultado real simulado sin escrituras

Consulta SELECT del 11/11/2026: Mariana tiene 19 miembros vigentes y 10 reportes,
9 reuniones realizadas y 1 no realizada (29/10). Hay 56 asistencias acumuladas.
Con el corte del 9, los 10 reportes existentes y esas 56 asistencias siguen en
Kairos. Apostólica todavía no tiene reportes de esta casa posteriores al corte.
Esto es una simulación; su asociación real sigue abierta en Kairos.

## Límites que impiden aplicar y trasladar ya

1. Antecedentes: Olga permanece en Apostólica y no bloquea el traslado de Mariana.
   La consulta semanal propuesta ya cubre la reunión 20/08 y asociación 21/08
   dentro de la semana 17–23, sin cambiar fechas. Las auditorías por fecha exacta
   tienen otro contrato y no autorizan corregir registros por inferencia. La revisión
   previa encontró además 38 casos en otras iglesias; reemplazar funciones globales
   exige revisar ese alcance sin extender automáticamente la lectura hacia semanas anteriores.
2. Consumidores adicionales: `fn_tasa_evangelismo_red` usa casas actuales y metas
   al día actual. Su denominador para un período con traslado necesita una decisión
   de negocio (meta al corte o distribuida durante el período). La meta propia vive
   actualmente en la casa, sin historial suficiente para reconstruir valores antiguos.
   Esa función está copiada como antecedente y **no está adaptada ni probada aquí**.
   También deben revisarse listados históricos de testimonios/Afirmación antes de
   afirmar que todos los módulos del sistema soportan traslados.
3. Lectura semanal: `fn_cdp_sin_reporte` conserva SECURITY INVOKER; sus políticas
   actuales pueden ocultar a un antiguo líder de red una casa ya trasladada. La nueva
   RPC histórica devuelve agregados con alcance comprobado; no se amplían permisos
   generales de la casa. El nuevo endpoint semanal ya está preparado y probado
   localmente; aún falta ensayar RLS real y conectarlo al consumidor correspondiente.
4. Activación y etiquetas: los dashboards conservan ciertos indicadores de activo y
   etiquetas actuales. El esquema no aporta un historial completo de activación o
   todos los nombres/direcciones anteriores. Este paquete historiza pertenencia y
   membresías; no inventa esos otros antecedentes.
5. Exclusión: crear la restricción requiere validar los datos y tomar un bloqueo
   sobre una tabla de producción. Ensayar tiempo/bloqueos antes de programar despliegue.
   Se detecta el esquema real de btree_gist: ya está instalado en public, no se mueve.

## Orden de entrega y aprobación

1. Revisar este paquete y los límites anteriores; no ejecutar SQL de propuesta.
2. Resolver antecedentes y el alcance de consumidores necesarios para el primer
   traslado. Completar el endpoint semanal y acordar tratamiento de tasas antes de
   declarar listo todo el sistema.
3. Crear migraciones con la CLI y ensayarlas en PostgreSQL 17 aislado con esquema,
   RLS y funciones reales. Probar dos conexiones concurrentes y reversión.
4. Renovar respaldo y snapshots; aprobar el despliegue de funciones/controles.
5. Verificar consultas antes del traslado con resultados base iguales.
6. Con aprobación separada, ejecutar el traslado de Mariana efectivo 09/11/2026.
7. Comparar conteos/huellas y reportes por casa/red, verificar constructor y permisos.

Para revertir funciones usar únicamente las definiciones afectadas y comprobadas.
La reversión del traslado debe restaurar sus dos relaciones exactas en una
transacción, después de comprobar que no hubo traslados posteriores; conservar
la auditoría de la corrección. No borrar tablas de auditoría con movimientos reales
ni restaurar toda la base para una corrección puntual.
