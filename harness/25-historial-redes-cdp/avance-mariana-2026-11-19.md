# Mariana — avance del 19/11/2026

## Estado

**Cierre verificado: Mariana ya pertenece a Apostólica desde el 09/11/2026.**
Gonzalo confirmó la vista previa y ejecutó la acción en V1 local, autenticado como
administrador. La base registró el movimiento el 19/11/2026 20:20:54 UTC
(16:20:54 Bolivia). Este cierre sustituye los estados pendientes que se conservan
más abajo como historia del trabajo.

- Auditoría única: `07630686-a93e-442f-aca5-0b3943afd79a`; actor real
  `cdbce62e-475c-44fb-a085-7db8d37634e4`.
- Relación Kairos `933b62f9-e58a-4791-99c4-eff883045d6c`: inicio 21/08,
  fin exclusivo 09/11/2026. Relación Apostólica
  `559a945f-9c34-4cfb-a6b0-eb38981c9512`: inicio 09/11/2026, sin fin.
- Comparación íntegra JSON contra snapshot anterior: casa, 22 filas históricas
  de membresía, cargos, 54 filas totales de reportes (incluye eliminados) y 69
  asistencias exactamente iguales. Se conservan 19 integrantes y 11 reportes vigentes.
- Huellas globales de casas/membresías/reportes/asistencias idénticas. Reconstruir
  únicamente la relación anterior y excluir la nueva recupera exactamente la
  huella global previa de relaciones: no se cambiaron las de otras casas.
- Reparto comprobado: Kairos 10 reportes, 56 asistencias, 1 no realizada;
  Apostólica 1 reporte, 13 asistencias. Cada reporte tiene un período único.
  El 05/11 sigue en Kairos; el 12/11 está en Apostólica.
- Snapshot posterior local guardado en scratchpad/traslado-mariana-2026-11-19/
  snapshot-posterior.json. No se versiona información personal de snapshots.
- La vista del constructor fue comprobada por Gonzalo: Mariana aparece en
  Apostólica. La nueva V1 sigue sin publicar; coordinar deploy para que la pantalla
  histórica pública use las nuevas consultas. No afirmar QA visual de todos los
  módulos ni una restauración de respaldo que no se realizó.
- Próximo traslado del mapa (Ana María entre iglesias) sigue siendo otra operación;
  el RPC actual mantiene su restricción de misma iglesia. No se ejecutó otro cambio.

Actualización posterior del mismo día: instaladas también las versiones
`20261119201134_historial_cdp_consumidores_compat` y
`20261119201153_historial_cdp_previa_y_reintento`. Se conservan las entradas
anteriores como registro del avance; sus pendientes 03/05 fueron sustituidos
por la adaptación acotada 08, no por el paquete general.

La comparación previa detectó que el join temporal general excluiría reportes
anteriores a las primeras asignaciones de otras casas (incluidos datos de Génesis).
Se evitó instalarlo: el módulo 08 conserva el cálculo vigente para casas sin traslado
auditado y activa cálculo por fechas para las trasladadas. Se ensayó con funciones
y columnas reales, PostgreSQL 17.6 y perfiles sintéticos; los dashboards de una
iglesia no trasladada resultaron exactamente iguales para febrero/agosto/noviembre.
El ensayo trasladado de Mariana conserva promedio 7 en origen y 13 en destino.

Verificación en producción después de instalar 08/09: las cinco huellas globales
de datos permanecen idénticas; cero traslados y Mariana sigue Kairos. La comparación
por red/mes de todas las reuniones y asistencias devuelve cero grupos diferentes
respecto del cálculo anterior mientras no se ejecuta una mudanza.

Se añadió vista previa de servidor sin escritura, con permisos, lunes, redes y
conteos; tanto esta como el traslado bloquean reportes sin período comprobable
antes de modificar relaciones. La historia de Mariana pasó ese control en producción.
Un reintento de un movimiento ya aplicado no consume otro OTP; probado también
en PostgreSQL 17.6 con el helper de permisos real y OTP requerido en configuración.
Se guardaron definiciones previas para reversión; las migraciones abortan si las
huellas de las funciones reemplazadas difieren de las revisadas.

V1 incorpora `TrasladarCasaDialog` en el panel de una casa activa del constructor,
para Super Admin/Pastor/Supervisor, con destino, lunes, motivo, vista previa,
confirmación y OTP según servidor. No publica ni modifica V2. Servidor V1 local
iniciado en http://127.0.0.1:5179, conectado al proyecto mkgdeunylrmuogrfmdnq.
Gonzalo debe iniciar sesión allí para revisión visual y confirmación autenticada;
no se extrajeron credenciales ni se simularon claims en producción.

Guía viva creada por pedido de Gonzalo: OPERACION-TRASLADOS.md, con contrato de
API para V1 y frontend futuro, flujo de pocos clics, controles, estados instalados
y distinción entre casa completa, división y traslado entre iglesias.

Resultado final de esta continuación: 75/75 pruebas aprobadas (46 temporales,
14 semanales de base, 15 de criterio frontend), lint de archivos modificados sin
advertencias y V1 local HTTP 200. Falta prueba visual y confirmación con sesión
real; el navegador automatizado continúa indisponible. No se ejecutó la mudanza.

Traslado solicitado y autorizado por Gonzalo, pendiente de ejecución en producción.
Se instalaron dos migraciones de infraestructura/lectura; no se trasladó ninguna
casa ni se modificaron datos de miembros/reportes. Se preparó un ajuste de V1,
autorizado por Gonzalo, sin publicar. V2 y sus ramas no fueron modificadas.

## Continuación: instalación y verificación

- Rama confirmada: `codex/historial-redes-casas-paz`. Fetch y pull de origin/master
  completados, sin conflictos: Already up to date. No apareció un PR nuevo de
  avisos en el remoto configurado. No mezclar ramas V2 para suplirlo.
- Ensayo local adicional en PostgreSQL 17.6: 90 tablas representadas con sus
  columnas/tipos reales, 19 enums, auth.uid real, 20 funciones reales de permisos
  y dependencias, 15 políticas reales sobre cinco tablas. Se añadieron helpers
  reales de nombre/etiqueta/OTP. Datos de Mariana copiados; usuarios sintéticos
  locales. No es un clon completo: no se copiaron todas las restricciones,
  índices, triggers o políticas de las 90 tablas, ni sesiones/tokens reales.
- Bajo SET ROLE authenticated: líder de casa conserva 11 reportes y permiso de
  reportar; origen conserva resumen anterior y no gestiona casa ni ve semana
  destino; destino obtiene 13 asistencias; usuario ajeno no obtiene datos.
- Dos conexiones independientes sobre una casa sintética: ambas solicitudes
  devuelven la misma auditoría/destino, una con ya_aplicado=false y otra true.
- Nueva RPC `fn_control_reportes_red_historico` entrega metadatos mínimos de
  casas del período, semanas autorizadas y reportes/permiso de edición; la
  autorización procede de la RPC semanal. No amplía políticas generales.
- Front V1: ControlReportesVista consulta la nueva RPC por red/rango; semanas de
  otra red son neutras, no realizada y conflictos no suman faltantes/asistencia,
  edición exige permiso real, fallos se muestran sin fingir un historial vacío.
  Asistencia mensual se suma por fecha real dentro del mes. No se modificó V2.
- Producción: instaladas `20261119194514_historial_cdp_red_base` y
  `20261119194534_historial_cdp_red_lecturas` con apply_migration. Base = módulo 01;
  lecturas = módulos 02, 06 y 07. Preflight: 68 períodos, 0 solapamientos.
- Huellas MD5 globales idénticas antes/después: casas
  c9d13f95b01bd8d7291273d4fc283cf9; relaciones 231a235b95bb420dce1e2ce36251b705;
  membresías cac117ffd9aa685e0649721e5e23beeb; reportes
  a922eb0944c35d4abad257bf05ea1631; asistencias 301b670d5b512a48933248f827bc6cde.
  Cero filas de traslado; Mariana sigue en Kairos.
- ACL verificados en producción: anon no ejecuta las cuatro RPC nuevas;
  authenticated puede invocarlas con sus controles internos; auditoría con RLS
  y sin permiso de INSERT de cliente. auth.uid del conector SQL es NULL.

## Condiciones para el movimiento final

Validación de cierre de este avance: 69 pruebas aprobadas (40 temporales + 14
semanales de base + 15 de criterio frontend); build V1 correcto y lint de los dos
archivos del ajuste histórico sin advertencias. Logs en scratchpad del ensayo.
Se consultó el asesor de seguridad después del DDL; ninguna observación devuelta
mencionó casa_de_paz_traslado. Eso no equivale a afirmar que el proyecto entero
carece de observaciones preexistentes ni certifica todas las RPC.

1. No se instalaron todavía módulos 03/05: consumidores existentes y trigger de
   Mega deben aplicarse en una entrega validada y compatible; el control semanal
   04 es independiente y no se debe instalar como condición accidental.
2. V1 necesita publicación coordinada del ajuste de Control de Reportes para
   representar las casas históricas en pantalla. Gonzalo autorizó preparar sin
   publicar. No dar por autorizado deploy por instalar funciones de base.
3. La RPC exige usuario real autenticado y permisos/OTP. No invocar mediante
   claims inventados en el conector. La herramienta de navegador y @oai/sky
   fallaron al inicializar el kernel (ruta inexistente); no se pudo recuperar
   la sesión real ni realizar verificación visual. Necesita un canal autenticado
   operativo para el movimiento, no un segundo consentimiento de negocio.
4. Actualizar snapshot inmediatamente antes; ejecutar la RPC, comprobar auditoría
   y períodos y comparar datos protegidos; revisar constructor y consultas reales.

## Etapas completadas

1. Gonzalo confirmó en Database / Backups el respaldo del 19/11/2026
   08:36:05 UTC (04:36:05 Bolivia). No se probó restauración.
2. Consulta actual: casa Mariana activa, misma iglesia de origen y destino,
   relación vigente Kairos desde 21/08/2026; 19 membresías vigentes y 11 reportes
   no eliminados, sin semanas duplicadas. Kairos y Apostólica están activas.
3. Captura lógica local en scratchpad/traslado-mariana-2026-11-19/
   snapshot-previo.raw.json: casa, relaciones, membresías, cargos, reportes y
   asistencias, incluyendo filas eliminadas. Captura contiene 22 membresías,
   54 reportes totales y 69 asistencias; no confundir totales con filas vigentes.
   No se versionan datos personales del snapshot.
4. Suite existente repetida: 66 pruebas aprobadas, 0 fallos.
5. Disponible Docker local tras comprobación autorizada de acceso. Se descargó
   postgres:17.6 y se ejecutó un contenedor dedicado sin red ni puertos publicados.
   Ningún contenedor existente o frontend experimental fue modificado.
6. Ensayo adicional en PostgreSQL 17.6 con copia de registros de Mariana sobre
   fixture reducida: conservación exacta de casa/membresías/reportes/asistencias,
   corte correcto, repetición idempotente y rollback correcto. Los cargos constan
   en el snapshot pero no se cargaron en este ensayo reducido. No afirmar que
   equivale a validar el esquema completo, Auth real o todas las políticas.

## Resultado esperado, no aplicado

| Red por fecha | Reportes | Asistencias | No realizadas |
| --- | ---: | ---: | ---: |
| Kairos, antes del 09/11 | 10 | 56 | 1 |
| Apostólica, desde el 09/11 | 1 | 13 | 0 |

El reporte del 12/11 explica la diferencia respecto del análisis del 11/11.
Conservar todas las fechas y IDs; no escribir ni copiar reportes para reclasificarlos.

## Pendientes antes de ejecutar

- Completar ensayo con esquema, funciones y permisos reales. El ensayo nuevo
  corrige la diferencia de versión de motor, pero sigue usando Auth simulado.
- Resolver la lectura del antiguo líder: las políticas reales de casa/reporte/
  asistencia llaman fn_puede_ver_cdp, que concede al líder de red acceso por
  relación vigente. fn_cdp_sin_reporte es invoker, por lo que esa política puede
  ocultar Mariana al antiguo líder. La RPC histórica propuesta tiene otro contrato;
  no está conectada al consumidor actual. No ampliar acceso general a toda la casa
  para resolverlo y no afirmar que conservar filas basta para conservar la consulta.
- Revisar y comprobar consumidores de producción antes de reemplazar funciones
  globales. La preparación actual aún documenta tasas/metas y otros consumidores
  que no tienen cobertura temporal completa. Mantener alcance del primer traslado
  explícito, sin prometer integridad funcional de todos los módulos por 66 pruebas.
- Verificar ejecución con identidad autenticada real y controles de estructura;
  no inventar claims ni omitir OTP para ejecutar con el conector SQL.
- Instalar únicamente cambios validados; trasladar en transacción; comparar con
  snapshot actualizado y verificar constructor, consultas y permisos después.

No se requiere repetir el consentimiento de traslado ya otorgado. Si fuera
necesario editar frontend o publicar, comunicarlo antes: no está incluido en esta
ejecución de preparación en Supabase.
