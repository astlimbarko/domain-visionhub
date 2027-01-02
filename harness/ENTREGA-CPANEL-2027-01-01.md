# Preparacion de cPanel — Gonzalo, 2027-01-01

Base publicada comprobada: origin/master e86be4570335dd0aa9555d89f93e0836e4c105a9. Incluye los merges de los PR #153/#154 y las integraciones posteriores de Matias (Depuracion, SSVA/membresia, movil y login). Referencia remota comprobada nuevamente al terminar el build, sin cambios adicionales.

Se revisaron los checkouts locales. El principal conserva documentos/configuracion sin guardar, los worktrees antiguos tienen configuracion local y el worktree KAN-479 tiene un ZIP de un despliegue anterior. Estos archivos no se incluyen ni se modifican. No se afirma nada sobre trabajo no publicado de otras maquinas.

El build se preparo en el worktree aislado cpanel-2027-01-01, rama build/cpanel-2027-01-01. Ajustes necesarios:

- Lockfile: npm ci rechazo entradas @emnapi faltantes/inconsistentes; npm install regularizo las entradas y anotaciones transitivas, sin cambiar package.json. npm ci --dry-run luego termino correctamente.
- Version: se busca el ultimo merge de PR alcanzable, aunque despues existan merges de ramas sin numero de PR. Evita 1.0.dev; la version generada es 1.0.154, sin numero fijado a mano.
- Se incluyen los cuatro archivos de migracion/pruebas del respaldo general de correo que fueron subidos despues del merge de #154. La migracion 20270102020235 ya estaba aplicada: no se aplica otra vez ni modifica el frontend del paquete.

Validacion: TypeScript/Vite aprobado, 20 pruebas de correo/fechas aprobadas, 276 archivos (9.273.409 bytes), referencias de assets del HTML resueltas, .htaccess presente, dominio app.somoscdv.com y proyecto Supabase Centro de Vida verificados, seccion Depuracion incluida. HTTP 200 en preview para /, /login, ruta profunda del constructor y bundle principal. El preview valida el paquete estatico; no sustituye comprobar Apache/rutas y login despues de subirlo a cPanel. Advertencias de tamano de chunks existentes; no error de compilacion.

Se entrega solo contenido de dist, sin .env, codigo fuente ni node_modules. Los archivos env permanecen ignorados por git. No se subio a cPanel ni se modifico el servidor. El registro de Matias menciona automatizacion de deploy: no se comprobo ni se da por desplegado este paquete.
