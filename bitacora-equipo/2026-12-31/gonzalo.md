# Gonzalo — 2026-12-31

- [x] Revisé git status: rama codex/historial-redes-casas-paz, sin modificaciones versionadas; conservé .claude/settings.local.json sin seguimiento.
- [x] Ejecuté fetch origin y pull --ff-only de la rama actual (ya actualizada). Actualicé master local por fast-forward de 43bdb2e a 85326f2, sin integrar master en la rama de historial.
- [x] Actualicé codex/front-2 por pull --ff-only en .preview-worktrees/adminlte-mui-real, de a56dde7 a 4d69030; el worktree estaba limpio.
- [ ] Identificar la rama específica del gestor de limpieza de datos mencionado por Gonzalo: no encontrada entre las ramas remotas ni por mensajes de commit; Front 2 contiene cambios de CdP y Líder de Red, no acredita ese gestor.
- [ ] Sincronizar este trabajo con Jira: búsqueda rechazada con HTTP 403, app no instalada en la instancia. No se creó ni actualizó ticket.
- [ ] Esperar el prompt de Daniel; confirmar identidad del proyecto Supabase antes de analizar sus sospechas. No se consultó ni modificó Supabase en esta etapa.

- [x] Reintenté Jira a pedido de Gonzalo: mismo HTTP 403, app no instalada en la instancia; se deja de lado por indicación expresa, sin atribuirlo a vencimiento de pago.
- [x] Identifiqué el proyecto conectado de Supabase: Centro de Vida, ref mkgdeunylrmuogrfmdnq, conexión Supabase, estado ACTIVE_HEALTHY. Coincide exactamente con frontend/.env, supabase/.temp/project-ref y harness/CI-CD-MANUAL.txt. Solo consulté metadatos del proyecto; no ejecuté SQL ni modifiqué datos.
- [ ] Esperar la observación de Daniel para analizarla en el proyecto confirmado. Gonzalo indicó esperar la rama del gestor de Matías.

- [x] Analicé la observación de Daniel sobre fechas nocturnas en el proyecto confirmado mkgdeunylrmuogrfmdnq. Consultas SQL de solo lectura: TimeZone UTC; persona_proceso_afirmacion.fecha es date, auditoría timestamptz; RPC fn_afirmacion_registrar_proceso recibe p_fecha del cliente y valida contra CURRENT_DATE. Reproducción SQL: 2026-12-20 20:30-04 corresponde a fecha UTC 2026-12-21 y fecha Bolivia 2026-12-20.
- [x] Revisé origin/master 85326f2: Altar (incluido registro automático), Bautismo, RSIL y ResumenProcesoAfirmacion calculan hoy con toISOString().slice(0,10). FiltroFechaRegistro usa fecha local del dispositivo sobre el campo fecha; exportarRegistroProceso conserva fecha recibida y muestra hora según dispositivo sin timeZone explícita. Hay inconsistencia verificable entre registro UTC y filtros locales.
- [x] Revisé RPC, índices y triggers reales de persona_proceso_afirmacion: no hay restricción única por persona/proceso/día, ni comprobación de duplicado diario en esa RPC; triggers existentes son auditoría y bloqueo de DELETE. La protección propuesta debe validar concurrencia en la base, no solo en frontend. Altar también llama fn_aplicar_estado_altar con p_fecha: revisar impacto SSVA.
- [ ] No se cuantificaron históricos afectados ni se verificó el bundle desplegado; el código revisado corresponde al remoto master. No se identificó implementación de Fiesta de Bienvenida en las rutas frontend examinadas de la rama remota homónima; pedir/publicar trabajo pendiente antes de afirmar su comportamiento. No se cambiaron código funcional, configuración ni datos.
- [ ] Propuesta pendiente de implementación: unificar día Bolivia explícito en formularios, filtros, resúmenes y presentación; alinear validación backend; definir alcance persona/proceso/iglesia/campaña de duplicados y proteger concurrencia; probar límites 20:00, medianoche, mes/año, fecha manual y dispositivo fuera de Bolivia. Mantener auditoría UTC e históricos sin modificación automática. Jira omitido por indicación de Gonzalo tras segundo rechazo 403.

- [x] Creé la rama fix/afirmacion-v1-fechas-bolivia desde master 85326f2; conservé la rama de historial separada y los archivos locales sin seguimiento.
- [x] Corregí localmente fecha propuesta/límite, registro automático de Altar, filtros, resumen y presentación/exportación horaria en Altar/Bautismo/RSIL V1 con America/La_Paz. Componentes compartidos optan por Bolivia solo desde estas tres pantallas; Membresía conserva su comportamiento y Fiesta queda pendiente de Daniel.
- [x] Ejecuté 13 pruebas de fecha/hora/rangos/filtrado en cuatro zonas de equipo (UTC, Bolivia, Tokio, Los Ángeles): 52 ejecuciones aprobadas. Incluyen 20:00, medianoche Bolivia, mes/año, bisiesto, fecha manual y no mutación de fixtures históricos.
- [x] Lint completado sin errores; reporta advertencias Fast Refresh de componentes existentes. git diff --check aprobado.
- [x] Build: primer intento bloqueado por dependencia xlsx declarada en master pero ausente de node_modules. Resuelto después con dependencias locales sincronizadas y build aprobado, sin cambios de package/lockfile.
- [x] Aclaré a Gonzalo que el cálculo erróneo nace en frontend y Supabase recibe p_fecha. La validación backend con CURRENT_DATE UTC queda pendiente de alineación; este trabajo no cambia Supabase, históricos, duplicados ni despliega.

- [x] Reporte entregable creado en harness/AFIRMACION-V1-CONSISTENCIA-FECHAS.md con alcance, 52 ejecuciones aprobadas, advertencias, límites frontend/backend y ausencia de pruebas UI autenticada.
- [x] Build desbloqueado tras autorización renovada; antes la revisión automática rechazó instalar la dependencia declarada xlsx porque interpretó la pregunta de Gonzalo sobre Supabase como restricción de continuar frontend. No se buscó otra vía. Gonzalo confirmó continuar; compilación completada posteriormente, sin deploy.

- [x] Gonzalo confirmó continuar con frontend, hacer pruebas, push y PR hacia master. Docker no es necesario para esta corrección. Pedido adicional: preparar mensaje breve para Daniel al cerrar.
- [x] Reejecuté las 52 pruebas de fechas en cuatro zonas: aprobadas. Dependencias locales y build en curso tras autorización renovada; no se cambian package.json/lockfile.
- [x] Verifiqué .github/workflows/deploy.yml: push a master con cambios frontend dispara deploy. Se entregará PR abierto sin merge para que Matías coordine el despliegue.

- [x] Sincronicé dependencias locales declaradas tras la autorización renovada. Build de producción TypeScript + Vite aprobado; lint sin errores y pruebas 13 x 4 zonas aprobadas. Package.json y lockfile sin cambios. Reporte de consistencia actualizado con advertencias de Vite y límites de validación.
- [x] Aclaré que la región Canadá no causa el problema; el cálculo del frontend y CURRENT_DATE UTC del backend son puntos distintos. No se requiere migrar infraestructura.

- [x] Commit 88bddc6 subido a origin/fix/afirmacion-v1-fechas-bolivia. PR #153 abierto hacia master: https://github.com/astlimbarko/domain-visionhub/pull/153. Sin merge ni deploy; Matías coordinará el despliegue. Reporte de consistencia incluido en el PR.

- [x] Completado: Gonzalo autorizó corregir en Supabase la validación de fechas de Altar/Bautismo/RSIL, sin históricos ni Fiesta. Proyecto reconfirmado Centro de Vida, mkgdeunylrmuogrfmdnq, ACTIVE_HEALTHY. Se inspeccionó la RPC vigente y sus permisos; el cambio se limitará a la condición de fecha y conservará CURRENT_DATE para los otros procesos.

- [x] Probé la migración de Supabase en PostgreSQL 17.6 aislado (Docker sin red ni puertos, tmpfs, datos ficticios): 900 casos de RPC aprobados en cuatro zonas y nueve instantes; Fiesta/Membresía conservan CURRENT_DATE. También probé idempotencia, OID/ACL/configuración, persona inexistente, permisos, campaña, fecha/auditoría y llamada SSVA con fixtures.
- [x] Apliqué la migración afirmacion_v1_validacion_fecha_bolivia en Centro de Vida (mkgdeunylrmuogrfmdnq), versión remota 20270101020053. Solo cambió la condición de validación para ALTAR/BAUTISMO/RSIL; no actualiza filas ni zona global.
- [x] Verificación real posterior: cuerpo exactamente igual al anterior salvo la condición prevista; OID/ACL/owner/search_path/SECURITY DEFINER y funciones relacionadas intactos. Los 599 registros de persona_proceso_afirmacion existentes al corte 2027-01-01T02:00:40.301296Z conservan conteo y huella completos. 12/12 casos de la condición activa aprobados por consulta sin escrituras (UTC=2027-01-01, Bolivia=2026-12-31). Sin inserciones de prueba en producción.

- [x] Advisors antes/después: mismas categorías/cantidades de seguridad/rendimiento, salud sin avisos. Se preservan avisos preexistentes sin ampliar alcance. Evidencia de integridad y guía de pruebas incluidas en supabase/tests; reporte actualizado para distinguir Supabase aplicado de frontend todavía pendiente de deploy.

- [x] Commit adcadb2 subido al PR #153, actualizado para incluir frontend y Supabase. Migración SQL, 900 pruebas, evidencia de integridad y reporte incluidos. PR abierto sin merge ni deploy frontend. Se informó que un frontend viejo puede recibir rechazo de fecha UTC nocturna hasta que Matías despliegue el front corregido. Contenedor efímero de pruebas retirado.
