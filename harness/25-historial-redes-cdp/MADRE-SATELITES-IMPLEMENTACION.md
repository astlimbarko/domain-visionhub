# KAN-516 — ampliación para trasladar Ana María a Daniel

**Actualización final 19/11/2026:** traslado ejecutado y comprobado; ticket
[KAN-517](https://visionhubsc.atlassian.net/browse/KAN-517) en DONE/Finalizada.
Ana María ya está en Daniel/Montero desde 09/11, con 40 integrantes y su historia
intacta. Evidencia: avance-ana-maria-2026-11-19.md. Lo que figura como estado
previo más abajo es antecedente de la preparación. No repetir la mudanza.

## Alcance confirmado con Gonzalo

Objetivo inmediato: misma Casa de Paz de Ana María, Apostólica/Santa Cruz →
Daniel/Montero, desde lunes 09/11/2026. Conservar personas, membresías, cargos,
reportes, asistencias y sus fechas. No publicar V1 ni tocar V2. Implementar y
probar los cambios necesarios en esta rama antes de ejecutar la mudanza.

La madre administra sus satélites. Personas pueden participar o recibir cargos
en madre/satélites y entre satélites hermanos, con autorización de quien administra
el destino. Esa afinidad de personas no equivale a conceder administración global
a un líder o al pastor local de un satélite. Una HIJA autónoma corta el grupo,
aunque tenga iglesia_padre_id. Nunca fusionar los registros de las iglesias.

## Estadísticas: requisito de diseño, no una pantalla nueva en esta entrega

Gonzalo aclaró que personas creadas por Evangelismo pueden existir sin Casa de Paz.
Al integrarse se reutiliza la misma ficha. Personas registradas y miembros de CdP
son conteos diferentes de registros existentes; no se suman ni se duplican personas.

- Personas registradas: fichas actuales por iglesia de registro; pueden incluir
  contactos/evangelizados, no llamarlas automáticamente población congregacional.
- Población CdP: personas con membresía principal vigente al corte, contadas una
  sola vez por persona_id. La sede/red se obtiene de la relación fechada de su casa.
- Un cargo en otra sede o asistencia como visita no cambia membresía principal.
- Consolidado madre/satélites: DISTINCT persona_id, no sumar ciegamente sedes/redes.
- Al mudar la casa, su población pasa a la sede/red destino desde el corte; el total
  del grupo no aumenta. persona.iglesia_id no se cambia masivamente.
- No inventar historial de afiliación de persona o de tipo/padre de iglesia: esos
  campos hoy reflejan estado actual. La futura graduación exige historia y revisión
  de accesos cruzados antes de separar la sede.

La primera propuesta local de RPC estadística se retiró antes de aplicar nada,
tras aclarar Gonzalo que estas métricas son criterios para diseñar la mudanza.
El archivo 10 conserva únicamente helpers de grupo/permisos necesarios.

## Hallazgos de código/producción en esta revisión

- fn_son_madre_satelite_vigente reconoce par directo, no hermanos. Su alcance se
  usa también en autorizaciones de roles: NO reemplazarlo globalmente sin separar
  afinidad de personas de autoridad sobre sedes.
- fn_buscar_personas_reporte busca la iglesia relacionada con LIMIT 1. No sirve
  para todas las sedes; requiere búsqueda por conjunto autorizado, sin duplicar fichas.
- fn_validar_asistencia, fn_validar_cdp_cargo y fn_validar_casa_de_paz_membresia
  ya aceptan pares directos. Su validación de afinidad debe poder usar el grupo.
- fn_mis_iglesias no expande grupos; no da a un miembro acceso automático a todas
  las sedes. Los permisos centrales deben añadirse de forma explícita y probada.
- fn_listar_cdp y fn_mis_roles_dashboard usan casa_de_paz.iglesia_id como sede actual.
- Constructor filtra casa/red y también cargos por iglesia_id. Si solo se cambia
  la casa, el cargo histórico que conserva iglesia origen puede desaparecer del
  dibujo. Leer cargos por sus casas autorizadas, no reescribirlos para dibujarlos.
- Miembros/reportes/asistencias tienen iglesia_id propio. SELECT de reportes se
  autoriza por ID de casa; escritura también valida iglesia accesible y permiso.
  Revisar contexto de reportes nuevos/antiguos y no copiar la sede activa de UI
  como si fuera siempre la sede histórica de la celebración.
- La casa de Ana María mantiene 40 miembros/12 reportes. Hay un reporte ordinario
  del 13/11 bajo Santa Cruz y 3 ingresos de la casa desde 09/11. El movimiento
  retroactivo debe contemplarlos: no cambiarlos a ciegas ni perderlos de informes.
- Liderazgo actual de su casa: Ana María líder/anfitrión y otra persona sublíder,
  ambos con cuenta. Roles actuales de Ana María: LIDER_CDP Santa Cruz y LIDER_RED
  Montero. Hará falta acceso LIDER_CDP Montero para ella y SUBLIDER_CDP para quien
  corresponda, sin crear cuentas, membresías ni borrar roles ajenos.

## Diseño de la mudanza entre sedes

1. Identificar grupo administrativo siguiendo solo tramos SATELITE activos;
   detenerse en primera iglesia no SATELITE. Rechazar huérfanos/ciclos/inactivos.
2. Lista de destinos en Supabase: mismo grupo y permisos reales sobre origen y
   destino. V1 solo consume ese resultado, mostrando red y sede.
3. Vista previa: mismos parámetros actuales; añadir origen/destino por sede,
   población conservada, fechas, conteos y OTP requerido. Sin escrituras.
4. Confirmación: bloquear casa/redes, revalidar grupo/permisos/estado/historia,
   cerrar período origen y abrir destino. En cruce de sede, actualizar únicamente
   la sede actual de la casa, conservando su ID y las filas históricas relacionadas.
   Si iglesia_membresia_id requiere tratamiento especial, detener con error claro;
   no borrar ese dato automáticamente. Ana María lo tiene NULL.
5. Auditoría: conservar origen/destino/grupo y campos existentes. Extensión aditiva,
   compatible con Mariana. No atribuir una iglesia antigua usando solo sede actual.
6. Mantener cargos/membresías originales y asegurar acceso en sede destino para
   líderes/sublíderes con cuenta, sin reinscripciones. Controlar reintento y el caso
   de un administrador que traslada su propia casa; no introducir autoasignación
   arbitraria ni deshabilitar triggers.
7. Consultas por sede/red usan relación fechada para casas trasladadas. Para filas
   no trasladadas conservar comportamiento previo. Ingresos conservan sus filas y
   comprobantes originales; separar atribución de gestión por fecha de corregir
   libros contables. No mover importes ni reescribir registros como efecto oculto.
8. Constructor y selector/multirrol reconocen sede actual y cargos conservados.
   Historial individual permanece por ID de casa, completo desde su origen.

## Validación necesaria antes de instalar/ejecutar

- Grupo: madre↔satélite, hermanos, límites de hijas autónomas, ciclo/huérfano/
  inactivos y autoridad central/local. No dar derechos de madre a un pastor local.
- RPC: permiso origen/destino, fecha lunes no futura, origen cambió, doble envío,
  OTP y rollback integral si fallan auditoría o roles. Mariana debe seguir igual.
- Cruce: única casa, mismos IDs de miembros/cargos/reportes/asistencias, únicos
  globales sin aumento, historia Santa Cruz antes/Montero después del 09/11.
- Operación posterior: líder y sublíder acceden y reportan; reportes antiguos siguen
  consultables y nuevos usan contexto correcto. Datos de contacto/URL conservados.
- Reglas de asistencia/cargos por grupo: elegir ficha existente, no asignar otra
  membresía principal por visita o segundo cargo; ajenos/autónomas bloqueados.
- Informes y constructor antes/después, con funciones/políticas reales en
  PostgreSQL 17.6 aislado, más build/lint V1 y prueba visual con usuario real.
- Renovar respaldo/snapshot antes de modificar producción o ejecutar la mudanza.

## Estado actual de esta ampliación

- [x] Revisión de código y funciones actuales en solo lectura, registrada en KAN-516.
- [x] SQL 10 de grupo/permisos preparado localmente; seis pruebas sintéticas pasaron.
- [x] Ampliación RPC, auditoría y destinos ensayada e instalada, sin ejecutar mudanza.
- [x] Acceso derivado de líder/sublíder de la casa y contexto de nuevas celebraciones validados.
- [x] Constructor lee cargos por casa actual; indicadores existentes y Megafiesta usan sede fechada.
- [x] Ensayo PostgreSQL 17.6 con políticas y triggers reales en tablas escritas (esquema parcial).
- [x] Reversión antes del cruce ensayada; se bloquea si ya hubo una mudanza entre sedes.
- [x] Paquete instalado como 20261120002204_cdp_traslado_madre_satelites; 11 tablas con huellas idénticas antes/después y campos originales de auditoría conservados.
- [x] Vista previa, confirmación autorizada con sesión real y verificación posterior de Ana María. Auditoría 204a0f60-03a0-40fe-a10b-babd1cf7f991; KAN-517 DONE.

## Estado comprobado después de instalar, 19/11/2026 Bolivia

Estado previo a confirmar: Ana María SC/Apostólica, 40 integrantes, 12 reportes (11 anteriores al
09/11 y uno desde el corte). Mariana continúa SC/Apostólica: 19 integrantes y
11 reportes. No se reejecutó Mariana ni se trasladó automáticamente Ana María.
No se publicaron cambios V1 y V2 permanece intacta. Servidor V1 local reiniciado
en http://127.0.0.1:5179 (HTTP 200). Revisión visual/autenticación a cargo de Gonzalo:
la herramienta de navegador no está operativa; no simular claims en producción.

Suite completa: 101/101, build y lint V1 aprobados. Ensayo real adicional comprobó
carga posterior por sublíder común y lectura de reporte previo al traslado. La
copia de ensayo no tiene todas las restricciones de producción ni secretos OTP;
OTP obligatorio se verifica separadamente en pruebas sintéticas. La instalación
real conserva configuración OTP. Precondiciones de nueve funciones impiden
sobrescribir cambios concurrentes; referencia de originales en SQL 18. Reversión
SQL 19 es manual y solo anterior al primer cruce; nunca usarla después de Ana María.

Revisión posterior de compatibilidad: el constructor también muestra casas
archivadas durante DIAS_RETENCION_CDP. SQL 17 y migración adicional
20261120002705_cdp_constructor_conservar_retencion conservan sus responsables
durante ese mismo plazo, excluyendo las vencidas. Pruebas cruzadas ampliadas a
21/21 aprobadas. Huellas de las once tablas nuevamente idénticas tras este ajuste.

Los asesores de seguridad señalan ejecución autenticada de funciones definer
([aviso 0029](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable)).
Revisión: estas RPC requieren sesión y permiso explícito, no están concedidas a
anon; helpers privados tampoco a authenticated. Se comprobó ACL real después
de instalar. El permiso de ejecución autenticada es intencional para V1.

## Límites y seguimiento del alcance general

Este paquete habilita la mudanza y operación de esta casa; no declara terminada
toda la expansión administrativa de la aplicación. Siguen separados para completar:
buscador del constructor para cargos entre hermanos (usa fn_buscar_personas,
no la búsqueda de asistencia actualizada), helper privado de asignación de red
que aún exige misma iglesia, y selector/contextos de administración central de
todas las sedes. No ampliar fn_mis_iglesias ni permisos de cargos globalmente sin
pruebas. No se implementaron estadísticas nuevas ni historial de graduación de
satélite a hija. Registrar estas diferencias al continuar KAN-516.
