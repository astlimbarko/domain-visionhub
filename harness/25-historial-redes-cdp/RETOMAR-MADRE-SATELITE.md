# Punto de pausa — 19/11/2026

> ESTADO MÁS RECIENTE: Ana María ya fue trasladada a Daniel/Montero desde
> 09/11/2026. Confirmación autorizada en V1 local y datos protegidos verificados.
> KAN-517 DONE/Finalizada. Ver avance-ana-maria-2026-11-19.md. KAN-516 sigue abierto
> por restantes cambios. No repetir Mariana/Ana María ni ejecutar reversión SQL 19.
> V1 sin publicar; V2 y master intactas. Los checkpoints pendientes abajo son historia.

> ACTUALIZACIÓN tras retomar por autorización expresa de Gonzalo: paquete madre/
> satélites instalado como 20261120002204, sin trasladar aún Ana María. Once tablas
> protegidas idénticas antes/después. V1 local 5179 HTTP 200, sin publicar; V2 intacta.
> Ver MADRE-SATELITES-IMPLEMENTACION.md para estado actual, pruebas, límites y pasos.
> Pendiente vista previa con sesión real de Gonzalo y luego verificación de mudanza.
> El texto de pausa de abajo es antecedente histórico y no una pausa vigente.

Registro Jira confirmado el 19/11/2026:
[KAN-516](https://visionhubsc.atlassian.net/browse/KAN-516). Estado En curso por
avance parcial, con PAUSA operativa explícita; no cerrar por haber completado
solo Mariana. Mantener Jira y bitácora al día al retomar. No mezclar con Front 2.

Antecedentes Jira leídos al registrar (no implementados nuevamente en esta sesión):
KAN-32 trata movilidad de personas; KAN-251 documenta cargos madre/satélite y su
aislamiento; KAN-331 trata consultas/permisos por sede; KAN-437 contiene una
investigación previa finalizada con pruebas y decisiones históricas. Se enlazaron
como relacionados, sin cambiar sus estados/asignaciones. Leer sus comentarios
antes de proponer la ampliación y contrastar con producción actual: ya hubo
implementaciones madre/satélite en septiembre. No repetirlas ni atribuirlas a esta
sesión. KAN-515 registra la regla permanente de seguimiento del equipo.

**Pausado por pedido explícito de Gonzalo. No continuar cambios hasta que indique retomar.**
La pausa ocurrió al analizar el próximo traslado, Ana María: Apostólica → Daniel.
No se modificó la base ni el frontend para ese caso; solo se consultaron registros,
documentación y funciones. No ejecutar el traslado actual: todavía exige misma iglesia.

## Regla de negocio aclarada por Gonzalo

Montero es SATÉLITE de Santa Cruz, no una iglesia autónoma. Es una extensión
en otra zona/ciudad y la iglesia madre la administra al 100 %. Una iglesia HIJA
autónoma es otro caso y no debe obtener automáticamente esa administración
compartida. La interfaz debe poder ofrecer redes de los satélites autorizados;
no limitarse a comparar igualdad de iglesia_id, ni abrir acceso a todas las iglesias.

Supabase debe encapsular reglas, permisos, historia, previsualización y confirmación
para que V1 y el frontend futuro puedan reutilizarlos con pocos clics. Hacer los
cambios necesarios en V1 sobre la rama actual, sin modificar V2 ni publicar todavía.

## Datos y reglas comprobados antes de pausar

- Santa Cruz: Centro de Vida 4 Anillo, ID
  `e90aa1e7-25b1-48a4-a584-919966728fd9`; tipo HIJA, padre NULL, activa.
  Ese tipo no impide que sea madre de un satélite; no cambiarlo por inferencia.
- Montero: ID `a6eba075-2d26-4ef7-bd65-d3d7d4603af0`; tipo SATELITE,
  padre Santa Cruz, activa. La relación padre/satélite está registrada.
- Casa de Ana María: `c8a2eb28-eed6-4acb-8e9b-e472055f377e`;
  iglesia Santa Cruz, iglesia_membresia_id NULL, activa, todavía Apostólica.
- Apostólica: `59835d7f-4785-4ce6-b193-2b807b457320`, Santa Cruz.
- Daniel: `2d9ce4ce-6afc-44c6-ba63-861e821b5825`, Montero.
- Ana María conserva 40 membresías vigentes registradas bajo Santa Cruz y
  12 reportes no eliminados bajo Santa Cruz, desde 28/08 hasta 13/11/2026.
  Reconsultar cantidades antes de cualquier ejecución; pueden cambiar con uso normal.
- Existe `fn_es_operativo_en_o_par_satelite`: reconoce administración del pastor/
  operativo de la madre sobre un satélite directo.
- **Hallazgo importante al terminar la lectura:** el trigger actual
  `fn_validar_cdp_cargo` YA acepta diferencia de iglesia si
  `fn_son_madre_satelite_vigente(iglesia_persona, iglesia_cargo)` devuelve true.
  No reemplazarlo con la versión estricta antigua documentada en julio.
  Falta leer y verificar ese helper al retomar; no se lo consultó durante la pausa.
- `fn_mis_iglesias` consultada contiene superadmin, pastor/supervisor explícito,
  iglesia de persona y roles explícitos; no extiende por sí misma todo el conjunto
  de satélites. Revisar combinación con políticas y helpers existentes, sin
  modificar globalmente esta función a ciegas.
- El selector actual de traslado recibe `data.redes` de la iglesia activa del
  constructor. La nueva vista previa y confirmación también validan igualdad
  de iglesia. Deben ajustarse juntos, manteniendo autorización del servidor.
- `iglesia_membresia_id` tiene otro propósito histórico: casa administrada por
  una iglesia cuya membresía se cuenta en otra; no usarla como solución automática
  del traslado de red. La documentación antigua no describe completamente la regla
  madre/satélite que hoy tiene producción.

## Próximos pasos al retomar

1. Leer este checkpoint, OPERACION-TRASLADOS.md y bitácora del día.
2. Confirmar rama y cambios de compañeros antes de editar; no cambiar a master/V2.
3. Leer `fn_son_madre_satelite_vigente` y las reglas actuales de relaciones casa/red,
   membresías, cargos, reportes, permisos y consultas por iglesia. Guardar definiciones
   actuales y usar guardas de huellas si se reemplazan; no sobrescribir cambios ajenos.
4. Definir qué campos de iglesia deben conservarse/cambiar en un traslado dentro
   del grupo madre/satélite y cómo se informa historia por red, iglesia y grupo.
   No cambiar masivamente persona.iglesia_id ni reescribir reportes antiguos.
   No confundir autorización administrativa compartida con perder identificación
   geográfica/origen histórico de cada sede.
5. Preparar la ampliación de la RPC y vista previa, más una consulta autorizada
   de redes destino en el grupo, para que el frontend no reproduzca estas reglas.
   Mantener bloqueo de iglesias autónomas no vinculadas y pruebas de permisos.
6. Ensayar en PostgreSQL 17.6 aislado: madre→satélite, satélite→madre y otros
   casos que realmente se soporten; roles autorizados/no autorizados, fechas,
   reportes antiguos/nuevos, conservación íntegra, concurrencia, idempotencia y
   reversión ante fallos. No dar por probados hermanos/satélites anidados sin diseño.
7. Adaptar V1 en esta misma rama, sin tocar V2 ni desplegar sin autorización.
8. Renovar respaldo/snapshot cuando corresponda, instalar cambios validados y
   recién ejecutar Ana María con sesión real y fecha efectiva 09/11/2026.
   Verificar todo antes de seguir con Francisco u otro cambio.

## Estado logrado que no debe repetirse ni deshacerse

- Rama `codex/historial-redes-casas-paz`, separada de master y V2.
- Mariana YA trasladada y verificada: Kairos hasta 08/11/2026; Apostólica desde
  09/11/2026. Casa `d6d69d2c-7b4d-4095-bf18-e202be90ff4c`.
- Auditoría única `07630686-a93e-442f-aca5-0b3943afd79a`, ejecutada por Gonzalo
  con sesión real el 19/11/2026 a las 16:20:54 Bolivia. Conservó exactamente casa,
  miembros, cargos, reportes y asistencias: 19 integrantes y 11 reportes vigentes.
  Kairos 10 reportes/56 asistencias; Apostólica 1/13. Otras relaciones intactas.
- Liderazgos ya aplicados: Blanca en Apostólica y Ana María en Daniel.
  Marcia conserva su casa; Lenin no se modifica como líder de red.
- Supabase tiene cuatro migraciones instaladas y versionadas:
  `20261119194514` base; `20261119194534` lecturas;
  `20261119201134` consumidores compatibles; `20261119201153` previa/reintento.
  El control semanal 04 sigue separado y sin instalar. No aplicar 03 general:
  08 es la adaptación compatible que no cambia casas sin traslado auditado.
- V1 incorpora Control de Reportes temporal y diálogo de traslado en constructor,
  preparados sin publicar. 75 pruebas pasaron, build y lint correctos.
- V1 local quedó iniciado en http://127.0.0.1:5179 (sesión de proceso 37618).
  Si se apagó/reinició la computadora, habrá que iniciarlo nuevamente; no asumir
  que una sesión de navegador anterior sigue autenticada. No guardar contraseñas.
- Herramientas de navegador/@oai/sky fallaron por kernel/ruta. No inventar claims
  para ejecutar con el conector SQL (auth.uid es NULL); el usuario ejecutó desde V1.
- Docker local `visionhub-mariana-pg17-20261119` quedó detenido; se puede reutilizar
  para ensayos aislados. No tocar contenedores/ramas del frontend experimental.
- Último checkpoint anterior a esta pausa: commit `4fec8b7`; cambios locales
  guardados en la rama, sin push ni publicación. Snapshots privados están en
  scratchpad/traslado-mariana-2026-11-19/ y no se versionan.

## Resto del mapa que sigue pendiente

- Francisco Cabrera tendrá casa NUEVA en Daniel, con su esposa Mery; no es
  reemplazo de casa. Francisco ya existe, sin correo/cuenta; el correo se añade
  después. Candidata Rosmery Pérez también pertenece a Ana María, sin cuenta:
  confirmar identidad de Mery antes de moverla. No duplicar personas.
- María José y Carolina/Camila: Gonzalo está consultando si son casas nuevas o
  reemplazos; retomarlo al final, no inferir listas de miembros.
- Marly en Apostólica y dos casas de Yolanda en Vino Nuevo: aclaraciones al final.
- Nombres acompañantes del mapa no autorizan nuevos cargos por sí solos.
- Publicación de V1 se hará más tarde, cuando Gonzalo la autorice. No hacer deploy
  ni otros traslados durante la pausa.
