# Paso: validar el historial semanal antes del traslado

Fecha: 11/11/2026. Preparación local, no desplegada, en
`codex/historial-redes-casas-paz`. Frontend sin nuevas modificaciones en este paso.

## Auditoría real, exclusivamente SELECT

Mariana sigue en Kairos. Su asociación actual comienza el 21/08 y no tiene cierre.
Con corte propuesto el 09/11, todas sus celebraciones registradas son anteriores:

| Mes de celebración | Reportes | Realizadas | No realizadas | Asistencias |
|---|---:|---:|---:|---:|
| Agosto 2026 | 1 | 1 | 0 | 1 |
| Septiembre 2026 | 4 | 4 | 0 | 18 |
| Octubre 2026 | 4 | 3 | 1 | 30 |
| Noviembre 2026 | 1 | 1 | 0 | 7 |
| Total | 10 | 9 | 1 | 56 |

El último reporte es 05/11, semana 02–08/11, con 7 asistentes: Kairos.
La marca no realizada es del 29/10: no tiene asistentes y no debe tratarse como
una reunión realizada con cero asistencia para calcular promedios.
Hay 19 personas únicas con membresía principal vigente tanto al 08/11 como al
09/11. Trasladar la relación de la casa no requiere volver a inscribirlas.
El detalle sin datos personales de miembros está en `auditoria-mariana-semanal.json`.

## Pendientes cerrados localmente

1. `sql/06_historial_semanal.propuesta.sql`: endpoint de lectura por semanas
   completas. Permite al líder actual de una red ver sus agregados históricos
   aunque la casa ya haya salido. No le concede gestión de esa casa ni consulta
   de otra red. Devuelve fechas reales y estados explícitos; no escribe datos.
2. Primera semana: una relación que comienza dentro de una semana permite ver
   el reporte de esa misma semana. Esto cubre la diferencia 20/08–21/08 de Olga
   en la consulta semanal sin modificar el reporte ni la adscripción almacenada.
   No autoriza imputar semanas anteriores. No se usa a Olga como bloqueo de Mariana.
3. Ambigüedad: si dos redes se superponen dentro de una semana, se marca
   CONFLICTO_RED, sin exponer reportes a ambas redes ni sumar duplicados. Si hay
   dos reportes, se devuelven para revisión con CONFLICTO_REPORTES y asistencia
   agregada NULL. No se elige un ganador ni se cambia una fecha automáticamente.
4. `sql/05_validacion_megafiesta.propuesta.sql`: el trigger existente usa la red
   vigente en la fecha de celebración y conserva sus controles de tipo de evento,
   fecha exacta y red. Se guardó la definición previa para reversión. Se probó
   INSERT real contra ese trigger adaptado, no solamente la creación del evento.

La consulta semanal expande el rango a semanas completas y no genera semanas
posteriores a la actual en Bolivia. Una semana actual vacía es PENDIENTE; una
pasada sin registro es SIN_REPORTE. No se infiere que no hubo reunión.
Para sumas mensuales se mantienen las fechas reales de celebración: no sumar
ventanas semanales expandidas de dos meses porque la semana del límite aparece
en ambas. La nueva lectura semanal y las sumas mensuales tienen contratos distintos.

## Verificación y alcance

La suite de historial pasó de 26 a 37 pruebas. Se ejecutaron también las pruebas
semanales de base y del modelo frontend para comprobar regresiones del paquete.
Entorno: PostgreSQL 18.6/PGlite en memoria, datos sintéticos y dependencias de Auth
simuladas. Sigue pendiente el ensayo en PostgreSQL 17 con RLS real, concurrencia
de conexiones y revisión visual de los consumidores. No certificar aún producción.

Los módulos 05/06 pertenecen a la entrega de historial y dependen de la base
temporal del módulo 01; no incluirlos en el despliegue independiente del control
semanal 04. Tampoco ejecutar el traslado como parte de instalar funciones.

## Siguiente paso

Ensayar el paquete con esquema y políticas reales en un entorno aislado equivalente
a producción, y revisar qué consumidores deben usar el endpoint semanal. Cualquier
conexión nueva al frontend se avisará antes de editar y tendrá su propio deploy.
Permanecen aparte la definición de tasas/metas de evangelismo y la conversión
transaccional de no realizada; no se declara resuelto todo el sistema por estas pruebas.
