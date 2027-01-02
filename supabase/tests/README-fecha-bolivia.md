# Pruebas de fecha Bolivia

Estas pruebas se ejecutan en PostgreSQL 17.6 vacío y aislado, nunca sobre el proyecto remoto. El fixture contiene una copia de la RPC inspeccionada antes del cambio, tablas mínimas y stubs de permisos/campaña/SSVA; no contiene datos de personas reales. No equivale a un ensayo completo de RLS o del motor SSVA de producción.

Desde la raíz del repositorio, con Docker disponible:

```powershell
docker run -d --rm --name visionhub-fecha-bolivia-test --network none --tmpfs /var/lib/postgresql/data -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17.6
docker exec visionhub-fecha-bolivia-test pg_isready -U postgres
# Esperar a que pg_isready indique accepting connections antes de continuar.
docker cp supabase/tests/fixtures/afirmacion_fecha_baseline.sql visionhub-fecha-bolivia-test:/tmp/baseline.sql
docker cp supabase/migrations/20270101020053_afirmacion_v1_validacion_fecha_bolivia.sql visionhub-fecha-bolivia-test:/tmp/migration.sql
docker cp supabase/tests/afirmacion_fecha_bolivia.sql visionhub-fecha-bolivia-test:/tmp/tests.sql
docker exec visionhub-fecha-bolivia-test psql -U postgres -v ON_ERROR_STOP=1 -f /tmp/baseline.sql -f /tmp/migration.sql -f /tmp/migration.sql -f /tmp/tests.sql
docker stop visionhub-fecha-bolivia-test
```

La doble aplicación verifica idempotencia. La matriz ejecuta 900 llamadas de la RPC (9 instantes, 4 zonas de sesión, 5 procesos, 5 fechas candidatas), sustituyendo el reloj únicamente en la copia de prueba. Cada caso revierte sus escrituras ficticias. También verifica el único cambio esperado de cuerpo, OID/ACL/owner/search_path/SECURITY DEFINER, auditoría y errores de persona/permisos/campaña. Fiesta y Membresía deben conservar su regla original de día de sesión.

La evidencia JSON contiene la comparación real antes/después: los 599 registros existentes de persona_proceso_afirmacion conservaron la misma huella completa. La comprobación remota de 12 casos evaluó la condición instalada sin insertar registros.
