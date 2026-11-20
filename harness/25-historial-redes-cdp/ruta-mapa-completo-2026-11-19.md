# Ruta del mapa completo — revisión del 19/11/2026

**Estado más reciente:** Mariana y Ana María aplicadas y verificadas. Ana María
ya está en Daniel/Montero desde 09/11/2026; conserva 40 miembros y sus reportes.
Ticket específico KAN-517 DONE; auditoría 204a0f60-03a0-40fe-a10b-babd1cf7f991.
Ver avance-ana-maria-2026-11-19.md. KAN-516 permanece en curso por resto del mapa.

Actualización de cierre: Mariana fue trasladada por Gonzalo en V1 local y verificada
en la base: Apostólica desde el 09/11/2026, misma casa/miembros/reportes/asistencias,
una sola auditoría. Los estados "pendiente" del análisis inicial más abajo se
conservan como antecedente; Ana María entre iglesias y los demás cambios siguen
pendientes. Ver avance-mariana-2026-11-19.md.

## Aclaración posterior de Gonzalo

Francisco Cabrera Rojas tendrá una casa nueva en Daniel y se trasladará con su
esposa Mery Pérez. No reemplaza una casa existente. Consulta de solo lectura:
Francisco no tiene correo registrado ni cuenta. Se encontró Rosmery Perez
(`ebbca9f7-ae78-48c7-8489-87421efc7fc5`), también sin correo ni cuenta; ambos tienen
membresía principal en la casa de Ana María desde el 18/09. Confirmar que Rosmery
es la Mery indicada antes de ejecutar su traslado. La asignación de cargo puede
existir sin cuenta: el helper de roles retorna sin crear rol si no hay usuario.
El acceso personal requiere una cuenta aparte con correo real. La creación actual
de casa usa fecha del día y exige líder de la misma iglesia; no ejecutarla sin
resolver corte 09/11 y pertenencia a Montero. No se creó casa, cargo, usuario ni membresía.

Las preguntas de María José, Carolina/Camila, Marly y ambas casas de Yolanda
se retoman al final, por pedido de Gonzalo, mientras consulta a los líderes.

Responsable: Gonzalo. Fecha efectiva de los cambios solicitados: 09/11/2026.
Documento de preparación; no autoriza ni ejecuta nuevas escrituras en producción.
La revisión de producción fue de solo lectura. No se modificó frontend.

## Comparación del mapa y la base actual

| Red | Situación comprobada | Acción pendiente |
| --- | --- | --- |
| Apostólica | Blanca ya es líder de red. Mariana recibida y Ana María trasladada a Daniel: 7 casas, incluida Marly. | Aclarar Marly, ausente del mapa. No modificar Lenin. |
| Kairos | Viviana continúa como líder. Mariana ya pasó a Apostólica; quedan 5 casas. María José figura dentro de la casa de Gerson, sin casa propia. | Definir si María José abre una casa y quiénes pasan con ella; confirmar identidad por registros duplicados. |
| Yeshua | Carolina ya es líder de red. Hay 6 casas; no se encontró una casa propia de Carolina ni una casa vigente de Elna. | Aclarar la tarjeta Carolina/Camila: casa nueva o sustitución. Camila candidata pertenece actualmente a Sara. |
| Olam | Yanine y las 6 casas principales coinciden con el mapa. | Los nombres acompañantes no autorizan por sí solos nuevos cargos: confirmar David, Alfredo y cuál Roberto, y si son líderes o sublíderes. |
| Vino Nuevo | Yolanda sigue como líder. Hay 7 casas: dos encabezadas por Yolanda; el mapa muestra una sola tarjeta de ella. | Aclarar ambas casas. No fusionarlas ni eliminar una por inferencia. Confirmar función de Yolanda junto a Zenón. |
| Fares | Lineme y sus 5 casas coinciden en estructura. | Sin traslado identificado; conservar los registros existentes. |
| Daniel | Ana María líder de red y su casa ya recibida desde 09/11; Marcia conserva su casa. Actualmente 5 casas. | Crear nueva casa de Francisco Cabrera según aclaración, sin confundirlo con Franco Medrano; confirmar identidad de Mery. Francisco continúa miembro de la misma casa de Ana María, ahora en Daniel, sin cuenta. |
| Shekinah | Carmen Rosa y sus 4 casas coinciden en estructura. | Sin traslado identificado; conservar registros existentes. |

Base consultada: 45 casas activas en ambas iglesias. El mapa tiene 46 tarjetas;
esa diferencia no permite decidir qué crear o eliminar, dadas las aclaraciones anteriores.
No se detectaron otras casas no eliminadas inactivas o sin relación vigente en estas iglesias.

## Operaciones confirmadas

- Liderazgo Apostólica: Ana María → Blanca, aplicado anteriormente desde el 09/11.
- Liderazgo Daniel: Marcia → Ana María, aplicado anteriormente desde el 09/11.
- Mariana: casa `d6d69d2c-7b4d-4095-bf18-e202be90ff4c`, Kairos → Apostólica; aplicado y verificado desde el 09/11/2026.
- Ana María: casa `c8a2eb28-eed6-4acb-8e9b-e472055f377e`, Apostólica/Santa Cruz → Daniel/Montero; aplicada y verificada desde 09/11/2026, KAN-517 DONE.
- Mariana conserva 19 membresías vigentes y tiene 11 reportes en la revisión actual.
- Ana María conserva 40 membresías vigentes y tiene 12 reportes en la revisión actual.

Los conteos son una referencia de esta consulta, no un bloqueo a nuevos registros.
Antes de ejecutar se tomará otra lectura, incluyendo asistencia y fechas de cada reporte.

## Orden de ejecución propuesto

1. Cerrar las aclaraciones del mapa y registrar por ID cada persona, casa, cargo,
   origen y destino. Separar trasladar una casa completa de abrir una nueva casa
   y trasladar solamente algunos miembros. No recrear personas ni deduplicar por nombre.
2. Comprobar respaldo reciente de producción. El respaldo visto el 11/11 no
   demuestra disponibilidad al 19/11. Guardar además una captura lógica de las
   filas involucradas y preparar reversión de cada operación. Una captura de filas
   no reemplaza un respaldo completo. No restaurar producción para probarlo.
3. Terminar y probar la base temporal mínima en un entorno aislado equivalente a
   producción: relación casa/red por fechas, períodos sin superposición, permisos,
   operación atómica y auditoría. Revisar consumidores existentes para conservar sus
   respuestas al frontend actual. El paquete local no está instalado en producción.
   Las 66 pruebas previas con PostgreSQL 18.6 en memoria no sustituyen la validación
   con PostgreSQL 17, esquema real, Auth y políticas de acceso reales.
4. Ejecutar primero Mariana como operación independiente, después de revisar el
   resultado esperado. Cerrar Kairos con fin exclusivo 09/11 y abrir Apostólica
   desde 09/11. Conservar el ID de casa, personas, membresías y reportes.
   Verificar antes de continuar: cantidades y conjuntos de IDs intactos, red actual
   Apostólica, historia anterior Kairos y posterior Apostólica. Noviembre se divide
   por fecha de celebración, no por fecha de carga.
5. Preparar y ejecutar aparte Ana María. La función propuesta para Mariana exige
   misma iglesia: NO sirve todavía para este traslado. Revisar iglesia de casa,
   relaciones de red, membresías, cargos, permisos y consultas de ambas iglesias.
   No cambiar masivamente la iglesia de personas o reportes históricos. Definir
   explícitamente cómo se representa el cambio de iglesia sin perder acceso ni
   historia anterior. Probar tanto lectura histórica como creación de nuevos reportes.
6. Con identidades y listas aprobadas, procesar casas nuevas/reemplazos de líderes
   de una en una. Para una división, conservar personas, cerrar membresía anterior
   y abrir la nueva desde el corte, sin dos membresías principales simultáneas.
   La nueva casa empieza su propia historia; no hereda artificialmente reportes
   de la casa de origen. Asignar cuentas/cargos solo cuando corresponda.
7. Conciliación final de las ocho redes: mapa aprobado contra base, población única,
   cargos y permisos, casas y reportes por fecha, auditoría y reversión documentada.
   Anotar cualquier diferencia que el usuario decida conservar.

## Reglas de historia y compatibilidad

- Semana lunes a domingo; se usa fecha de celebración, no fecha de envío.
- Hasta el domingo 08/11 Mariana pertenece a Kairos; desde el lunes 09/11 a Apostólica.
- Reportes cargados hoy para una fecha antigua conservan la pertenencia de esa fecha.
- El historial individual se consulta por ID de casa y permanece continuo.
- Ya hay más reportes que en la primera revisión: inspeccionar los posteriores al
  corte antes de mover; no modificar sus fechas ni copiar filas para cambiar de red.
- Las consultas por red y por iglesia deben resolver la pertenencia de la fecha.
  Cambiar únicamente la relación vigente sería insuficiente para informes históricos.
- Mantener interfaces de funciones existentes compatibles con el frontend publicado.
  Si resulta indispensable modificar la interfaz, avisar y coordinar deploy aparte.
- El control de reportes duplicados y otras mejoras preparadas quedan separados;
  no ampliar este trabajo con correcciones ajenas a los traslados.
- No tocar master ni las ramas experimentales. No publicar frontend en esta ruta.

## Aclaraciones pendientes de Gonzalo

1. Franco del mapa: ¿Francisco Cabrera Rojas o Franco Medrano? ¿Casa nueva o
   reemplazo? Si es nueva, lista exacta de integrantes y quién conserva la casa original.
2. María José y Carolina/Camila: ¿casas nuevas o reemplazos? Identidad y listas
   exactas de integrantes; función de cada acompañante en las tarjetas.
3. ¿Se mantiene Marly en Apostólica y se conservan ambas casas de Yolanda?
4. Confirmar cargos e identidades de los nombres acompañantes cuando se solicite
   modificar sus cargos; no inferir coliderazgo por el dibujo.

Los puntos sin aclarar no impiden continuar preparando los dos traslados confirmados,
pero sí impiden ejecutar esos cambios ambiguos del mapa.
