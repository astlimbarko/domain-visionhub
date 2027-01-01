# Constructor de CdP: miembros de sede actual

Fecha: 2027-01-01. Rama: fix/cdp-daniel-francisco-viviana.

## Caso verificado

En producción, con la sesión admin de Gonzalo, constructor de Centro de Vida Montero > nueva CdP de la red Daniel, buscar Francisco Cabrera devuelve No se encontraron personas. Su ficha existe, tiene formulario de membresía completo y pertenencia principal vigente a la CdP de Ana María. Viviana tiene ficha y pertenencia vigente a la misma CdP, pero formulario de membresía incompleto. No se encontró una nueva CdP encabezada por Francisco ni cargos actuales de ambos. No hay correo ni cuenta asociada con los emails suministrados al iniciar la investigación.

Las dos fichas conservan iglesia de origen 4 Anillo, mientras la Casa de Paz vigente es de Montero. Las sedes pertenecen al mismo grupo administrativo. No cambiar ni duplicar las personas para sortear el defecto.

## Causa y corrección propuesta

fn_buscar_personas, con búsqueda global desactivada en este constructor, restringe por persona.iglesia_id. fn_estructura_crear_cdp también exige coincidencia estricta del origen al validar el líder. Se amplía solo la elegibilidad a miembros principales vigentes de una Casa de Paz activa, no eliminada y perteneciente a la sede seleccionada, siempre dentro del mismo grupo administrativo.

No habilita búsqueda global nueva ni personas de iglesias/grupos ajenos, membresías cerradas, secundarias/eliminadas o CdP inactivas/eliminadas. Mantiene controles de iglesia alcanzable, rol, OTP, visibilidad, firma/OID/ACL/owner/search_path/SECURITY DEFINER y demás cuerpo de las RPC. La migración no actualiza datos ni correos ni membresías: solo esas dos condiciones.

## Pruebas

PostgreSQL 17.6 efímero, sin red/puertos y con datos ficticios: se reprodujo el fallo original y luego se probó búsqueda y creación con líder de origen distinto pero miembro actual válido; también líder nativo y creación sin líder. Pasaron nueve exclusiones, ausencia de alta parcial ante rechazo, búsqueda global opt-in existente, permisos/iglesia/login/OTP, aplicación doble idempotente y preservación de identidad/membresía y metadatos de seguridad.

Los fixtures usan stubs de autorización y OTP: no reemplazan una prueba integral de RLS ni de autenticación real. La prueba de frontend previa al cambio usa la sesión admin real; no se crean datos ficticios en producción.

Reproducción desde raíz de esta rama, con un contenedor vacío llamado visionhub-cdp-daniel-test:

```powershell
docker run -d --rm --name visionhub-cdp-daniel-test --network none --tmpfs /var/lib/postgresql/data -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17.6
docker exec visionhub-cdp-daniel-test pg_isready -U postgres
# Continuar solo cuando acepte conexiones.
docker cp supabase/tests/fixtures/constructor_cdp_sede_baseline.sql visionhub-cdp-daniel-test:/tmp/baseline.sql
docker cp supabase/migrations/20270101210618_constructor_cdp_miembros_sede_actual.sql visionhub-cdp-daniel-test:/tmp/migration.sql
docker cp supabase/tests/constructor_cdp_sede.sql visionhub-cdp-daniel-test:/tmp/tests.sql
docker exec visionhub-cdp-daniel-test psql -U postgres -v ON_ERROR_STOP=1 -f /tmp/baseline.sql -f /tmp/migration.sql -f /tmp/migration.sql -f /tmp/tests.sql
docker stop visionhub-cdp-daniel-test
```

## Estado productivo

La revisión automática rechazó aplicar la migración porque exige autorización explícita para modificar inmediatamente las dos funciones SECURITY DEFINER en producción. Gonzalo fue consultado; hasta que responda, no se aplica por otra vía. Alta de CdP, cargos y correos pendientes de completar en frontend. No se envían invitaciones sin autorización específica.

Jira no se registró: se mantiene la indicación previa de Gonzalo de omitirlo tras rechazos de acceso. No hay merge ni deploy en esta tarea.
