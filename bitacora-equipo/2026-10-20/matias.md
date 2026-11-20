# Matías — 2026-10-20

- [x] Autopsia del caso de Mariana Urquidi (Kairos): seguía sin poder enviar su reporte de CdP tras el fix del 18/10 (ese fix sí funcionó para Herland y Mayuf)
- [x] Confirmado en producción (consulta directa + reproducción en transacción con ROLLBACK, sin tocar datos reales): su CdP tiene a "Leonardo Lozada" duplicado -- dos fichas de persona activas como miembro, ninguna con fecha de nacimiento, mismo nombre. Cada vez que marca presente a "Leonardo" el backend no sabe cuál ficha resolvió y rechaza el reporte entero con `ASISTENCIA_EDAD_INDEFINIDA` -- no es el bug del 18/10 (ese sigue funcionando bien), es un dato duplicado
- [x] Mismo patrón encontrado de paso en "Roger Ábrego/Abrego" duplicado en la misma CdP (no bloqueaba nada porque sí tiene fecha de nacimiento, pero es la misma clase de problema)
- [x] Aplicado en producción (autorizado por el owner): se dio de baja la membresía de la ficha duplicada de Leonardo (creada 07/10) y la de Roger (creada 03/10 20:34), dejando una sola ficha activa de cada uno -- cambio reversible (solo `fecha_fin`, nada borrado)
- [ ] Falta: confirmar en vivo con Mariana que ya puede enviar el reporte
- [ ] Falta: limpiar los ~20 registros de persona duplicados (Wendy Antezana, Wilger Mamani, Iver González, Jordy Lozada, Betsy Cabrera) que quedaron como residuo de sus reintentos fallidos -- no bloquean nada pero son basura de datos
- [ ] Falta: ticket de Jira
