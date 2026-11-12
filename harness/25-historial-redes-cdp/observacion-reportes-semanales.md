# Verificación de reportes semanales — 11/11/2026

Solo consultas de lectura. La semana va de lunes a domingo y se obtiene de
fecha_reunion, nunca de fecha_creacion. Cargar varios reportes el mismo día
es válido si describen celebraciones de semanas distintas.

Olga no tiene dos reportes vigentes en una misma semana en los datos revisados.
Su celebración 20/08/2026 fue cargada el 10/09/2026 a las 12:12 de Bolivia.
La celebración 31/08/2026 fue cargada el 17/09/2026 a las 09:27.
La diferencia entre celebración 20/08 y asociación de red desde 21/08 no demuestra
que la fecha de celebración esté equivocada; ambas fechas son de la semana 17–23/08.
Olga continúa en Apostólica. No corregir su reporte ni bloquear el traslado de
Mariana por este antecedente; definir la lectura semanal del primer período sin
reescribir fechas reales ni imputar semanas anteriores sin respaldo.

El índice único vigente es uq_reporte_cdp_fecha(casa_de_paz_id,fecha_reunion),
solo para registros no eliminados. Los triggers inspeccionados no implementan
unicidad semanal. existeReporteParaFecha y la alerta de Reportes.tsx comparan
la fecha exacta. No se encontró la protección semanal que el owner esperaba.

En las dos iglesias hay 10 combinaciones casa/semana con dos reportes vigentes,
distribuidas en 8 casas. Una combinación incluye Megafiesta y otra una reunión
no realizada. Gonzalo confirmó después que Megafiesta sustituye la reunión,
por lo que esos casos también requieren revisión. Ninguna es de Olga ni Mariana.
No se puede decidir cuál fecha es correcta por inferencia ni anular reportes automáticamente.

Preparación local añadida: advertencia y validación según semana de celebración,
incluyendo edición, borradores y cargas concurrentes; excluir el propio registro
al editar y tratar conflictos realizada/no realizada/Megafiesta con la misma regla.
Una alerta debe ofrecer revisar el reporte existente o corregir la fecha real;
nunca sugerir cambiarlo a otra semana solo para eludir el control.
Mantener los reportes históricos intactos y mostrar conflictos para revisión.
El nuevo control no debe instalarse como índice único sin resolver primero las
colisiones existentes y las reglas de Megafiesta. Nada de ello está desplegado.

Hallazgo adicional: fn_validar_reporte_megafiesta consultaba la red vigente.
El módulo 05 propone la adaptación por fecha junto con fn_megafiesta_obtener_o_crear;
la prueba aislada ampliada ya ejecuta inserciones contra ese trigger adaptado.
Nada de ello está aplicado a Supabase y falta el ensayo con el esquema completo.
