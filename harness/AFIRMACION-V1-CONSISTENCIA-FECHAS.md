# Consistencia de fechas — Afirmación V1

Fecha: 2026-12-31. Rama: fix/afirmacion-v1-fechas-bolivia, basada en master 85326f2.

## Resultado

Corrección local preparada para Altar, Bautismo y RSIL. El frontend era el origen del día adelantado: convertía el instante a UTC antes de extraer YYYY-MM-DD y enviaba ese valor como p_fecha. Proyecto verificado previamente: Centro de Vida, mkgdeunylrmuogrfmdnq.

| Punto | Resultado local |
| --- | --- |
| Fecha sugerida y máxima del formulario | Día explícito America/La_Paz en los tres procesos |
| Alta automática de Altar | Envía día Bolivia |
| Fecha manual | Se conserva la fecha seleccionada |
| Filtros Hoy/Ayer/Últimos 7/Este mes | Rangos del calendario Bolivia |
| Resumen Registradas hoy | Compara contra día Bolivia |
| Hora visible en tablas y exportaciones | Presentación America/La_Paz; instante UTC intacto |
| Nombre y fecha de generación del archivo | Día Bolivia |
| Históricos | No se actualizan ni se reinterpretan sus campos fecha |
| Componentes compartidos | Opción diaBolivia activada solo por las tres pantallas; Membresía conserva comportamiento anterior |
| Fiesta / V2 | Fuera del alcance |

## Pruebas

Ejecutar desde frontend con Node 24: `node tests/fecha-bolivia-zonas.mjs`.

13 pruebas repetidas en UTC, America/La_Paz, Asia/Tokyo y America/Los_Angeles: 52 ejecuciones aprobadas. Casos: antes de las 20:00, desde las 20:00, ejemplo de Daniel, antes/después de medianoche Bolivia, fin de mes/año, febrero bisiesto, rangos, filtrado de asistencia nocturna, fecha manual y no mutación de fixtures históricos. Una expectativa inicial de formato horario de 24 horas se ajustó al formato de 12 horas de es-BO; la conversión horaria era correcta.

Lint completo: sin errores, con advertencias del proyecto (Fast Refresh y reglas React, entre otras). git diff --check: aprobado.

Build de producción: `npm run build` aprobado (TypeScript + Vite). Se sincronizaron las dependencias ya declaradas para resolver xlsx ausente localmente, sin modificar package.json ni package-lock.json. Vite advierte sobre __dirname en su configuración y chunks mayores a 500 kB; no impiden la compilación.

No se ejecutaron pruebas de UI autenticada, descargas reales PDF/XLSX ni escrituras de prueba en Supabase.

## Límites de consistencia

El frontend corregido propone/envía el día Bolivia y alinea sus filtros. La RPC real aún valida p_fecha contra CURRENT_DATE en UTC: durante 20:00–23:59 de Bolivia continúa admitiendo el día UTC siguiente si otro cliente lo envía. Por ello no se declara consistencia integral frontend/backend. Alinear esa validación requiere una corrección separada de Supabase; no cambiar el horario global.

No se implementó restricción de duplicados diarios, no se alteraron reglas SSVA y no se corrigieron históricos. No se cuantificaron históricos afectados. Registros históricos mal fechados seguirán mostrando su fecha almacenada.

No hubo cambios de base ni despliegues. La entrega se prepara como rama y PR abierto hacia master, sin merge: el workflow del repositorio despliega al actualizar master. Matías coordinará el deploy. Jira se dejó de lado a pedido de Gonzalo después de dos rechazos 403.

## Región de infraestructura

La región ca-central-1 (Canadá) no es la causa del cambio de día: el frontend calcula la fecha antes de enviar p_fecha. No se requiere migrar la infraestructura ni cambiar la zona global de la base. La auditoría puede seguir en UTC, mientras el día civil de participación se determina explícitamente con America/La_Paz.
