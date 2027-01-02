# Matías — 2026-12-19

- [x] Cerradas con el owner las reglas de tiempos del SSVA (harness 05): 3 asistencias acumuladas + antecedente NC o RE de iglesia (no basta NC_CDP/RE_CDP solo) → CRE, 3 faltas consecutivas → SIM, nuevo estado `ABANDONO` a los 60 días sin asistencia y retorno de `ABANDONO` → `RE_CDP`.
- [x] Actualizado `harness/05-estados-ssva/` (análisis §9, requirements, design y tasks).
- [x] Creada migración `supabase/migrations/20261219120000_ssva_tiempos_abandono.sql`: estado `ABANDONO`, criterios `VISITAS_PARA_CRE`=3, `AUSENCIAS_SIMPATIZANTE`=3, `DIAS_PARA_ABANDONO`=60 (7–730) y reescrito `fn_recalcular_estados_cdp_reporte`.
- [x] Registrada la funcionalidad en `/avances` dentro de la migración.
- [x] Frontend: color/nombre de `ABANDONO`, `NC_CDP` y `RE_CDP` en pastillas de estado; `ABANDONO`/`NC_CDP`/`RE_CDP` muestran teléfono de seguimiento.
- [x] Migración validada localmente en Postgres 16 sobre réplica del esquema: aplica sin errores, crea `ABANDONO`, criterios y función.
- [x] Aplicada la migración en Supabase producción (proyecto `mkgdeunylrmuogrfmdnq`): estado `ABANDONO` activo, criterios `VISITAS_PARA_CRE`=3 / `AUSENCIAS_SIMPATIZANTE`=3 / `DIAS_PARA_ABANDONO`=60, entrada en `/avances` y `fn_recalcular_estados_cdp_reporte` reemplazada (verificado por consulta; sin overrides por iglesia que pisen los defaults).
- [ ] Falta: verificar en vivo los escenarios (3 asistencias, 3 faltas, 60 días, retorno) y actualizar Jira (sin acceso desde la sesión).
- [ ] Detectado: la nueva `fn_recalcular_estados_cdp_reporte` ya no trae el ciclo de Asistentes Nuevos (visitas sin membresía); confirmar con owner si se restaura.
- [x] Armado paquete CleanDB en `harness/02-persona-parentela/cleandb-2026-12-19/`: `README-entrega-cleandb.md`, anexo de esquema/RLS (92 tablas) y anexo de 71 funciones clave.
- [x] Documentados modelo de datos, roles/RLS, flujos y validaciones, estados SSVA, correo/cuenta y 5 casos anonimizados con métricas reales de producción.
- [x] Creada y aplicada migración `20261219130000_ssva_backfill_global_metricas.sql`: trigger de alta con estado inicial `SIM`, backfill de las 616 personas sin estado y barrido global por métricas.
- [x] Backfill: 12 con altar → `NC` (fecha del altar), 5 con 60+ días sin asistir → `ABANDONO`, 599 → `SIM`; barrido global dejó 0 personas sin estado (`SIM` 2887, `CRE` 454, `ABANDONO` 353, `NC` 159, `NC_CDP` 18, `RE_CDP` 2, `RE` 1).
- [x] RPC `fn_ssva_auditoria_personas` para revisar métricas y estado propuesto por persona (base para purga); función interna no expuesta a `authenticated`.
- [x] Registrado el cambio visible en `/avances` (`CORRECCION`, área Membresía, alcance `GLOBAL`) y documentado en `harness/05-estados-ssva/analisis-guia-integral-2026-12-15.md` §10.
- [x] Generado reporte Excel `reportes/personas-abandono-montero-4anillo-2026-12-19.xlsx` con las 315 personas en `ABANDONO` de Montero (112) y 4 Anillo (203), sin excluir a nadie; columnas de bautismo (`Bautizado` y `Bautizado en nuestra iglesia`: 31 bautizadas, 3 no, 281 sin dato), filtros automáticos en todos los encabezados, panel congelado y hojas Resumen/Montero/4 Anillo/Consolidado. Archivo local ignorado por git (contiene datos personales).
- [ ] Falta: actualizar Jira (sin acceso desde la sesión) y validar con owner el uso de la auditoría para la purga.
