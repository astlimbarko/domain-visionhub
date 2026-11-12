# Paquete local: control de reportes por semana

## Separación de ramas y estado

Todo este trabajo está en `codex/historial-redes-casas-paz`, creada desde master
antes de editar frontend. Se incorporaron los cinco commits nuevos de Matías
hasta 43bdb2e mediante fast-forward en esta rama, recuperando después los cambios
locales guardados. Su validación de asistentes sin edad resuelta permanece.
Master no recibió commits propios y no se tocó ningún worktree experimental.

Fuera de alcance: `codex/frontend-adminlte-mui`, `codex/frontend-adminlte-mui-real`,
`codex/frontend-v2-tailadmin` y `new_frontend`. No usarlos como origen ni destino
del despliegue. No se hizo push, merge a master ni deploy.

Gonzalo fue informado de que esta etapa incluye frontend, además de propuestas
de Supabase. Los reemplazos de líderes ya realizados son independientes y no
requieren este deploy; Mariana sigue realmente en Kairos.

## Regla de negocio confirmada

Una casa registra como máximo un reporte de celebración por semana lunes–domingo.
La Megafiesta sustituye a la reunión: no habilita otro reporte en la misma semana.
Cada casa conserva su asistencia propia; tema, disertador y ofrenda se gestionan
como ya lo hace el flujo de Megafiesta, no por cada casa. La marca no realizada
también ocupa la semana y debe sustituirse mediante su flujo explícito.

Se pueden cargar varias semanas atrasadas en un mismo día. Se controla
`fecha_reunion`; no se usa `fecha_creacion` para esa unicidad ni se reescriben fechas.

## Archivos del frontend oficial

- `frontend/src/utils/reporte-semanal.ts`: criterio compartido y mensajes.
- `frontend/src/services/reporte.service.ts`: consulta semanal de varias filas,
  comprobación fresca antes de crear/editar, corrección de no realizada y validación
  de la semana de una marca que se va a sustituir.
- `frontend/src/hooks/useReporte.ts`: consulta sin cache infinita y revalidación.
- `frontend/src/pages/Reportes.tsx`: advertencia, referencias a antecedentes,
  protección de borradores y mensajes del backend para los tres modos de envío.
- `frontend/src/components/reporte/HistorialReportesCalendario.tsx`: mensaje de
  conflicto semanal al corregir una reunión no realizada.

No se cambiaron dependencias del frontend, su diseño experimental ni configuración
de hosting. Se debe generar y subir únicamente el `dist` del frontend oficial,
según `harness/DEPLOY.md`, después de la aprobación y pruebas que faltan.

## Base de datos: módulo independiente

`sql/04_control_semanal.propuesta.sql` NO está aplicado. Al aprobarse debe convertirse
en migración versionada y ejecutarse atómicamente. Bloquea brevemente escrituras
sobre reportes durante la inicialización; ensayar duración antes del despliegue.

La tabla privada de ocupación tiene PK por casa/lunes. Se inicializa con las semanas
existentes aunque tengan dos reportes, sin borrar, corregir o elegir un ganador.
Un trigger reserva la semana antes de insertar/mover/restaurar; la PK serializa
escritores y evita depender solamente de un SELECT de comprobación. Otro trigger
libera una semana solo cuando ya no quedan reportes vigentes en ella.

Las ediciones dentro de una semana con colisiones antiguas no añaden nuevos
reportes y siguen permitidas; el índice diario actual se conserva. Agregar otro
reporte, restaurarlo o moverlo a esa semana se rechaza. Se conserva el historial
y auditoría existentes de reportes. La tabla privada no se expone a clientes.

El rollback del módulo semanal está preparado y no elimina reportes. Estos dos
archivos no implican aplicar `01`–`03` ni trasladar a Mariana. La preparación del
historial de red sigue como entrega separada, con sus propios límites.

## Verificación realizada

- Build completo TypeScript/Vite aprobado antes y después de incorporar a Matías.
- 55 pruebas aisladas aprobadas: 26 de historial, 14 de base semanal y 15 de criterio
  del frontend (incluyen Megafiesta, no realizada, edición, borradores/IDs excluidos,
  fechas de carga, cambios de mes/año y zonas horarias).
- Rollback del control y ausencia de modificaciones a registros previos probados.
- Snapshot recuperable conservado: stash e3f4462936954e182c3e2f73c8ce8c225c0ea629,
  más manifiesto y parche en scratchpad/pre-pull-historial-2026-11-11/.
- Los tests SQL usan PostgreSQL 18.6/PGlite; Auth/RLS completos están sustituidos
  por dependencias sintéticas donde corresponde. No equivalen a prueba de producción.

## Pendiente antes de pedir aprobación de deploy

1. Ensayo con PostgreSQL 17, esquema/triggers/RLS reales y dos conexiones simultáneas.
2. Verificación visual del formulario y del calendario con cuentas y datos de prueba,
   usando servidor local aislado de producción; los tests de modelo no cubren toda la UI.
3. El flujo heredado de sustituir no realizada hace una baja y luego una creación en
   llamadas separadas. Se añadió comprobación previa de semana y origen para no retirar
   otra marca ni ignorar un conflicto, pero no se certifica atomicidad de toda esa
   conversión si falla la red después de la baja. Revisar una RPC transaccional para
   esa operación antes de afirmar integridad de extremo a extremo.
4. Revisar los diez casos históricos sin cambiar ni inferir fechas automáticamente;
   la instalación propuesta los conserva y bloquea nuevos reportes en esas semanas.

## Orden propuesto cuando esté aprobado

Respaldos y snapshots actualizados → migración semanal solamente → pruebas de
rechazo/edición y compatibilidad del cliente anterior en entorno aislado → build y
deploy del frontend oficial → prueba de lectura/escritura controlada y seguimiento.
No subir archivos de ninguna rama experimental y no aplicar propuestas de historial
ni trasladar casas como efecto secundario de este despliegue.
