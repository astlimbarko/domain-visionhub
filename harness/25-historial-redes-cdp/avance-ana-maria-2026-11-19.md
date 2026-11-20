# Ana María trasladada y verificada — 19/11/2026 Bolivia

Ticket específico: [KAN-517](https://visionhubsc.atlassian.net/browse/KAN-517).
Operación general: [KAN-516](https://visionhubsc.atlassian.net/browse/KAN-516),
que sigue en curso por los restantes cambios del mapa y capacidades administrativas.

## Ejecución real

- Misma casa: c8a2eb28-eed6-4acb-8e9b-e472055f377e.
- Origen: Apostólica, Centro de Vida Santa Cruz (4 Anillo).
- Destino: Daniel, Centro de Vida Montero (satélite de Santa Cruz).
- Fecha efectiva: lunes 09/11/2026; origen hasta 08/11 inclusive.
- Motivo: Reorganización de redes.
- Gonzalo autorizó explícitamente la confirmación final; se pulsó en V1 local
  con su sesión real de superadministrador. No se usaron claims simulados.
- Auditoría única: 204a0f60-03a0-40fe-a10b-babd1cf7f991.
- Registro: 19/11/2026 20:55:10 Bolivia (20/11 00:55:10 UTC).
- Período origen: 43b0067e-82f3-45fd-a39f-0d62bcd64286,
  21/08–09/11 exclusivo; destino 3f064d59-de38-4729-9d22-b6b97285db09,
  desde 09/11 sin fecha fin.

## Verificación posterior comprobada

- Casa: solo difieren iglesia_id y fecha_actualizacion; conserva el mismo ID.
- 40 membresías principales al 08/11 y también al 09/11; 40 vigentes actualmente.
- Ocho tablas globales idénticas por conteo y huella completa antes/después:
  persona, casa_de_paz_membresia, casa_de_paz_cargo, casa_de_paz_reporte,
  casa_de_paz_asistencia, red, red_cargo y finanzas_ingreso.
- Otras casas intactas: huella reconstruida sustituyendo exclusivamente sede y
  fecha de actualización de Ana María por sus valores operativos anteriores.
- Otras adscripciones intactas: se excluyó la nueva y se restituyeron solo los
  metadatos previos del período origen al calcular la huella.
- Dos roles derivados añadidos en Montero: LIDER_CDP para Ana María y SUBLIDER_CDP
  para Ángela. Todos los roles anteriores conservados, comprobado excluyendo esos
  dos IDs de la huella posterior. No se crearon usuarios ni se cambiaron personas.
- Historial activo por fecha: Apostólica 11 reportes/223 asistencias (28/08–06/11);
  Daniel 1 reporte/23 asistencias (13/11). El 06/11 sigue Santa Cruz/Apostólica y
  el 13/11 corresponde a Montero/Daniel. Las filas originales no se reescribieron.
- Snapshot previo local incluye 40 membresías, todos los 28 reportes (12 activos),
  246 asistencias y 20 ingresos. Está en scratchpad ignorado, sin versionar datos
  personales. Huellas globales prueban que esos datos siguen intactos.
- Constructor V1 local observado: Apostólica pasó de 8 a 7 casas; Daniel tiene
  5 e incluye la casa de Ana María y su sublíder Ángela.

## Investigación del aviso previo

Antes de esta confirmación no existía una auditoría ni cambio de red para Ana
María. No se reprodujo un error de la función en esta ejecución: la confirmación
real terminó correctamente. No atribuir una causa no comprobada al intento
anterior ni afirmar que se reparó código por ese aviso.

Durante la inspección, el llenado automatizado del campo fecha dejó inicialmente
la fecha predeterminada 16/11 al revisar. Se volvió sin confirmar y se eligió 09/11
con el calendario nativo; la vista previa correcta se comprobó antes de confirmar.
No se aplicó el corte 16/11. Primera lectura posterior extensa sufrió cierre de
transporte; las consultas puntuales de verificación sí respondieron.

La revisión automática rechazó una comparación que reenviaba filas completas
como literales. No se ejecutó. Se completó la misma verificación con huellas y
únicamente metadatos operativos necesarios, sin reenviar nombres/contactos.

## Continuación

El traslado está terminado. NO repetirlo ni ejecutar la reversión SQL 19: ya hay
un cruce entre sedes registrado. Cualquier reversión requeriría análisis propio
de la historia vigente. V1 sigue sin publicar; V2 y master intactas. No hubo nuevas
migraciones, pruebas de código ni deploy para esta confirmación; se reutilizó el
paquete previamente ensayado. Resto del mapa y ampliaciones generales pendientes
según MADRE-SATELITES-IMPLEMENTACION.md y ruta-mapa-completo-2026-11-19.md.
