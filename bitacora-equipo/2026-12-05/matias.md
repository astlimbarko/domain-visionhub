# Matías — 2026-12-05

- [x] Nueva rama `feat/afirmacion-filtro-fecha-registro` desde `master`.
- [x] Filtro por fecha en las pestañas Registro de Altar, RSIL, Bautismo y Membresía (Nuevos): atajos Hoy/Ayer/Últimos 7 días/Este mes, rango personalizado y "Todas las fechas" por defecto.
- [x] El filtro afecta la lista, los contadores, el resumen del pie y la exportación PDF/XLS; se combina con búsqueda, colaborador y evento activo. Sin cambios de backend/Supabase.
- [x] Agregada la migración de `/avances` (sin aplicar) del filtro de fecha.
- [x] Verificado con `tsc`, `oxlint` (0 errores) y `vite build`.
- [x] Mergeada a `master` con autorización expresa para poder subir el cambio.
- [x] Nueva rama `feat/afirmacion-campanas`: la sección "Eventos" de Afirmación pasa a "Campañas".
- [x] Creada tabla propia `campana_afirmacion` y migración de las filas de Afirmación; `evento` queda solo para el calendario (se sacan del calendario las campañas que se filtraban ahí).
- [x] RPC de Afirmación actualizadas para leer/escribir `campana_afirmacion` (misma firma, sin tocar el frontend del servicio).
- [x] Renombradas las etiquetas visibles: menú "Campañas", pantalla, modales y selector "Campaña:" en las 4 puertas.
- [x] Agregada la migración de `/avances` (sin aplicar) para el cambio de nombre.
- [x] Colaboradores temporales asignados a campañas: al generar el código se puede elegir la campaña y el colaborador queda fijo en ella (no puede cambiarla).
- [x] El backend fuerza la campaña fija al registrar (Altar/Bautismo/RSIL/Membresía) y al listar el historial del colaborador.
- [x] El detalle de la campaña muestra el "Equipo asignado" (códigos canjeados) además de quién cargó registros.
- [x] Agregada la migración de `/avances` (sin aplicar) para colaboradores en campañas.
- [x] Corregida descarga de Excel en Afirmación (XLSX real) para evitar archivo dañado en Excel.
- [ ] Falta: aplicar migraciones, probar en vivo con datos reales y sincronizar el ticket de Jira (sin acceso desde la sesión).
