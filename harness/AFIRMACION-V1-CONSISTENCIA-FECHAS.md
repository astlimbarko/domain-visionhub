# Consistencia de fechas — Afirmación V1

Fecha: 2026-12-31. Rama: fix/afirmacion-v1-fechas-bolivia, basada en master 85326f2.

## Resultado

Corrección de frontend preparada en el PR #153 y validación de Supabase aplicada para Altar, Bautismo y RSIL. El frontend era el origen del día adelantado: convertía el instante a UTC antes de extraer YYYY-MM-DD y enviaba ese valor como p_fecha. Proyecto verificado previamente: Centro de Vida, mkgdeunylrmuogrfmdnq.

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
| Validación Supabase | Día Bolivia para ALTAR/BAUTISMO/RSIL; vacías/futuras se rechazan |
| Fiesta / V2 | Fuera del alcance; Fiesta conserva su validación previa |

## Pruebas

Ejecutar desde frontend con Node 24: `node tests/fecha-bolivia-zonas.mjs`.

13 pruebas repetidas en UTC, America/La_Paz, Asia/Tokyo y America/Los_Angeles: 52 ejecuciones aprobadas. Casos: antes de las 20:00, desde las 20:00, ejemplo de Daniel, antes/después de medianoche Bolivia, fin de mes/año, febrero bisiesto, rangos, filtrado de asistencia nocturna, fecha manual y no mutación de fixtures históricos. Una expectativa inicial de formato horario de 24 horas se ajustó al formato de 12 horas de es-BO; la conversión horaria era correcta.

Lint completo: sin errores, con advertencias del proyecto (Fast Refresh y reglas React, entre otras). git diff --check: aprobado.

Build de producción: `npm run build` aprobado (TypeScript + Vite). Se sincronizaron las dependencias ya declaradas para resolver xlsx ausente localmente, sin modificar package.json ni package-lock.json. Vite advierte sobre __dirname en su configuración y chunks mayores a 500 kB; no impiden la compilación.

No se ejecutaron pruebas de UI autenticada, descargas reales PDF/XLSX ni escrituras de prueba en Supabase.

## Límites de consistencia

El frontend corregido propone/envía el día Bolivia y alinea sus filtros. La validación de la RPC real fn_afirmacion_registrar_proceso ya compara contra (now() AT TIME ZONE 'America/La_Paz')::date solamente para ALTAR, BAUTISMO y RSIL. Fiesta y los demás procesos conservan CURRENT_DATE. Firma, OID, owner, ACL, SECURITY DEFINER y search_path se preservaron; las funciones de auditoría, historial, marcar bautizado y aplicar estado Altar quedaron idénticas.

**Estado de entrega:** la migración 20270101020053_afirmacion_v1_validacion_fecha_bolivia ya está aplicada en Supabase. El frontend sigue en PR #153 abierto, pendiente de merge/deploy coordinado por Matías. Hasta desplegarlo, un frontend anterior puede seguir proponiendo la fecha UTC del día siguiente después de las 20:00; la base corregida la rechazará. No se debe presentar el frontend como desplegado.

No se implementó restricción de duplicados diarios, no se alteraron reglas SSVA y no se corrigieron históricos. No se cuantificaron históricos afectados. Registros históricos mal fechados seguirán mostrando su fecha almacenada.

Se aplicó únicamente la migración autorizada de la función; no hubo cambios de datos ni despliegue del frontend. La entrega queda en rama y PR abierto hacia master, sin merge: el workflow del repositorio despliega al actualizar master. Matías coordinará el deploy. Jira se dejó de lado a pedido de Gonzalo después de dos rechazos 403.

## Región de infraestructura

La región ca-central-1 (Canadá) no es la causa del cambio de día: el frontend calcula la fecha antes de enviar p_fecha. No se requiere migrar la infraestructura ni cambiar la zona global de la base. La auditoría puede seguir en UTC, mientras el día civil de participación se determina explícitamente con America/La_Paz.


## Validación de Supabase e integridad

Pruebas aisladas en PostgreSQL 17.6 sin red ni puertos publicados: **900 casos de la RPC aprobados**, con fixtures ficticios y stubs explícitos. Se probaron límites 20:00/medianoche, mes/año, febrero bisiesto, nulos, pasado, presente y futuro en cuatro zonas de sesión. Fiesta/Membresía mantienen su regla anterior. Comprobaciones adicionales: idempotencia de migración, firma/permisos/configuración, fecha manual, auditoría y llamada SSVA de Altar. No constituye una prueba de RLS ni del motor SSVA completo de producción.

En producción se comprobó que la definición instalada coincide exactamente con la anterior salvo la condición prevista. **599 registros existentes**, al corte 2027-01-01T02:00:40.301296Z (2026-12-31 22:00:40 Bolivia), conservaron conteo y huella de todas sus columnas: ce796baf1e25e91d7c44baad5755e91c. No se insertaron registros de prueba en producción. **12/12 comprobaciones de la condición activa** aprobaron mediante lectura, cuando UTC era 2027-01-01 y Bolivia 2026-12-31. La zona global sigue UTC.

Advisors de seguridad, rendimiento y salud mantienen las mismas categorías y cantidades antes/después. Hay avisos preexistentes, incluyendo ejecución de SECURITY DEFINER, sin cambios de permisos en esta tarea. Referencia: [Database Linter de Supabase](https://supabase.com/docs/guides/database/database-linter). No se declara que el proyecto esté libre de avisos.

Reproducción y alcance de pruebas: supabase/tests/README-fecha-bolivia.md. Evidencia: supabase/tests/afirmacion_fecha_bolivia_evidencia.json. Migración versionada con el mismo número registrado en Supabase: supabase/migrations/20270101020053_afirmacion_v1_validacion_fecha_bolivia.sql.

La reversión, si hiciera falta, debe restaurar únicamente la condición anterior de la RPC con CREATE OR REPLACE tras revisar su versión vigente. No requiere ni debe revertir filas de asistencia. No se ejecutó reversión.
